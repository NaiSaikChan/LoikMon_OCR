import CoreGraphics
import Foundation
import ImageIO
import MonCore
import PDFKit

/// Draws pages of PDF files and pictures, for the model and for the screen.
///
/// Drawing one page can take a moment, so an instance draws one after the other. The screen has instances of its own and
/// does not wait for the model.
actor PageRenderer: PageSource {
    /// How large a page is drawn for the screen.
    enum Size: Hashable, Sendable {
        case width(Int)
        /// The longer side.
        case side(Int)
    }

    /// The file that was used last stays open: a book is read page by page.
    private var opened: (url: URL, document: PDFDocument)?

    // MARK: PageSource

    func inspect(_ url: URL) throws -> (kind: SourceFile.Kind, pageCount: Int) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw ImportProblem.damaged }
        let head = (try? handle.read(upToCount: 1024)) ?? Data()
        try? handle.close()
        if head.range(of: Data("%PDF-".utf8)) != nil {
            guard let document = PDFDocument(url: url) else { throw ImportProblem.damaged }
            if document.isLocked { throw ImportProblem.password }
            guard document.pageCount > 0 else { throw ImportProblem.damaged }
            return (.pdf, document.pageCount)
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetType(source) != nil else { throw ImportProblem.type }
        guard CGImageSourceGetCount(source) > 0, Self.upright(source, side: 400) != nil else { throw ImportProblem.damaged }
        return (.image, 1)
    }

    func picture(_ what: PagePicture) throws -> RGBImage {
        let sheet = try sheet(what)
        // Drawn letters can be made as large as needed, but a photo does not get better than it is.
        let scale = what.kind == .pdf ? (ReadingSize.pixels / sheet.pixels).squareRoot() : ReadingSize.scale(pixels: sheet.pixels)
        guard let context = Self.colorContext(sheet, scale: scale, body: what.body) else { throw ImportProblem.damaged }
        let image = Self.pixels(of: context).turned(what.turn)
        guard let box = what.box else { return image }
        let x = { (v: Int) in Int((Double(v * image.width) / 1000).rounded()) }, y = { (v: Int) in Int((Double(v * image.height) / 1000).rounded()) }
        return image.cropped(x0: x(box.x0), y0: y(box.y0), x1: max(x(box.x0) + 1, x(box.x1)), y1: max(y(box.y0) + 1, y(box.y1)))
    }

    func smallPictures(of url: URL, pages: [Int]) throws -> [Int: GrayImage] {
        var out: [Int: GrayImage] = [:]
        for page in pages {
            try Task.checkCancellation()
            let sheet = try sheet(PagePicture(url: url, kind: .pdf, page: page))
            out[page] = Self.gray(sheet, height: ReadingSize.small)
        }
        return out
    }

    func lettersInside(_ url: URL, page: Int, body: PageBody) -> Int {
        autoreleasepool {
            guard let page = (try? document(url))?.page(at: page - 1) else { return 0 }
            var text = page.string
            if body != .whole, page.rotation == 0 {
                let bounds = page.bounds(for: .cropBox)
                let inside = CGRect(
                    x: bounds.minX, y: bounds.maxY - body.bottom * bounds.height, width: bounds.width, height: (body.bottom - body.top) * bounds.height)
                text = page.selection(for: inside)?.string
            }
            return text?.unicodeScalars.count { !$0.properties.isWhitespace } ?? 0
        }
    }

    // MARK: For the screen

    func image(of what: PagePicture, size: Size) throws -> CGImage {
        try Task.checkCancellation()
        let sheet = try sheet(what)
        let isSide = what.turn % 180 != 0
        let scale = switch size {
        case .width(let width): Double(width) / (isSide ? sheet.size.height : sheet.size.width)
        case .side(let side): Double(side) / max(sheet.size.width, sheet.size.height)
        }
        // A picture is not drawn larger than it is.
        let limited = what.kind == .image ? min(1, scale) : scale
        guard let context = Self.colorContext(sheet, scale: limited, body: what.body), let image = context.makeImage(),
            let turned = Self.turned(image, what.turn)
        else { throw ImportProblem.damaged }
        return turned
    }

    /// A JPEG picture for the cover of a book, at most 1600 × 2560 pixels: the most that shops and readers ask for.
    func cover(_ what: PagePicture) throws -> (jpeg: Data, width: Int, height: Int) {
        let sheet = try sheet(what)
        let isSide = what.turn % 180 != 0
        let width = isSide ? sheet.size.height : sheet.size.width, height = isSide ? sheet.size.width : sheet.size.height
        let fits = min(1600 / width, 2560 / height)
        guard let context = Self.colorContext(sheet, scale: what.kind == .image ? min(1, fits) : fits, body: .whole), let image = context.makeImage(),
            let turned = Self.turned(image, what.turn)
        else { throw ImportProblem.damaged }
        return (try Self.jpeg(turned), turned.width, turned.height)
    }

    /// The pictures on a page as they are, for a file: 300 dots per inch from a PDF, and all pixels of a photo.
    func pictures(_ boxes: [PageBox], of what: PagePicture) throws -> [PageBox: ExportPicture] {
        try Task.checkCancellation()
        let sheet = try sheet(what), longest = 4200 / max(sheet.size.width, sheet.size.height)
        guard let context = Self.colorContext(sheet, scale: min(longest, what.kind == .pdf ? 300 / 72 : 1), body: what.body), let image = context.makeImage(),
            let turned = Self.turned(image, what.turn)
        else { throw ImportProblem.damaged }
        var out: [PageBox: ExportPicture] = [:]
        for box in boxes {
            guard let part = Self.part(box, of: turned) else { continue }
            out[box] = ExportPicture(jpeg: try Self.jpeg(part), width: part.width, height: part.height, share: Double(box.width) / 1000)
        }
        return out
    }

    /// The box is in thousandths of the picture.
    static func part(_ box: PageBox, of image: CGImage) -> CGImage? {
        let x = Double(image.width) / 1000, y = Double(image.height) / 1000
        return image.cropping(to: CGRect(x: Double(box.x0) * x, y: Double(box.y0) * y, width: Double(box.width) * x, height: Double(box.height) * y).integral)
    }

    private static func jpeg(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { throw ImportProblem.damaged }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw ImportProblem.damaged }
        return data as Data
    }

    // MARK: Drawing

    /// A page before it is drawn. The size is in points for a PDF and in pixels for a picture.
    private struct Sheet {
        let size: CGSize
        let draw: (CGContext) -> Void
        var pixels: Double { size.width * size.height }
    }

    private func document(_ url: URL) throws -> PDFDocument {
        if let opened, opened.url == url { return opened.document }
        guard let document = PDFDocument(url: url) else { throw ImportProblem.damaged }
        opened = (url, document)
        return document
    }

    private func sheet(_ what: PagePicture) throws -> Sheet {
        if what.kind == .image {
            guard let source = CGImageSourceCreateWithURL(what.url as CFURL, nil), let image = Self.upright(source, side: nil) else { throw ImportProblem.damaged }
            let size = CGSize(width: image.width, height: image.height)
            return Sheet(size: size) { $0.draw(image, in: CGRect(origin: .zero, size: size)) }
        }
        guard let page = try document(what.url).page(at: what.page - 1) else { throw ImportProblem.damaged }
        let bounds = page.bounds(for: .cropBox), isSide = page.rotation % 180 != 0
        let size = isSide ? CGSize(width: bounds.height, height: bounds.width) : bounds.size
        guard size.width > 1, size.height > 1 else { throw ImportProblem.damaged }
        return Sheet(size: size) { page.draw(with: .cropBox, to: $0) }
    }

    /// The picture the way up that its camera noted. `side`: only a small one.
    private static func upright(_ source: CGImageSource, side: Int?) -> CGImage? {
        guard let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any], let width = about[kCGImagePropertyPixelWidth] as? Int,
            let height = about[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(side ?? .max, max(width, height)), kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Draws a part of the page on white paper.
    private static func colorContext(_ sheet: Sheet, scale: Double, body: PageBody) -> CGContext? {
        let width = max(1, Int((sheet.size.width * scale).rounded())), height = max(1, Int((sheet.size.height * scale).rounded()))
        let top = Int((body.top * Double(height)).rounded()), bottom = max(top + 1, Int((body.bottom * Double(height)).rounded()))
        let context = CGContext(
            data: nil, width: width, height: bottom - top, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        context.map { draw(sheet, on: $0, width: width, height: height, below: height - bottom) }
        return context
    }

    private static func gray(_ sheet: Sheet, height: Int) -> GrayImage? {
        let width = max(1, Int((sheet.size.width * Double(height) / sheet.size.height).rounded()))
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
                bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        draw(sheet, on: context, width: width, height: height, below: 0)
        guard let data = context.data else { return nil }
        return GrayImage(width: width, height: height, pixels: Array(UnsafeRawBufferPointer(start: data, count: width * height)))
    }

    private static func draw(_ sheet: Sheet, on context: CGContext, width: Int, height: Int, below: Int) {
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        context.translateBy(x: 0, y: -Double(below))
        context.scaleBy(x: Double(width) / sheet.size.width, y: Double(height) / sheet.size.height)
        autoreleasepool { sheet.draw(context) }
    }

    private static func pixels(of context: CGContext) -> RGBImage {
        let count = context.width * context.height
        let pixels = [UInt8](unsafeUninitializedCapacity: count * 3) { out, used in
            let data = context.data!.assumingMemoryBound(to: UInt8.self)
            for i in 0..<count {
                out[i * 3] = data[i * 4]
                out[i * 3 + 1] = data[i * 4 + 1]
                out[i * 3 + 2] = data[i * 4 + 2]
            }
            used = count * 3
        }
        return RGBImage(width: context.width, height: context.height, pixels: pixels)
    }

    /// Turned clockwise by a multiple of 90 degrees.
    private static func turned(_ image: CGImage, _ degrees: Int) -> CGImage? {
        let turn = (degrees % 360 + 360) % 360
        guard turn != 0 else { return image }
        let isSide = turn % 180 != 0, width = isSide ? image.height : image.width, height = isSide ? image.width : image.height
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.translateBy(x: Double(width) / 2, y: Double(height) / 2)
        context.rotate(by: -Double(turn) * .pi / 180)
        context.draw(image, in: CGRect(x: -Double(image.width) / 2, y: -Double(image.height) / 2, width: Double(image.width), height: Double(image.height)))
        return context.makeImage()
    }
}

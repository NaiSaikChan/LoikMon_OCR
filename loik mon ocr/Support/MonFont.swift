import AppKit
import CoreText
import MonCore

/// A font for the text of books: one of the app, or one that is installed on the Mac.
nonisolated struct MonFont: Equatable, Sendable {
    /// Letters in one style. A font without bold or italic letters gets them drawn: a line around the letters, or slanted.
    struct Face {
        let font: CTFont
        let isStroked: Bool
        let isSlanted: Bool
    }

    let family: String
    var bundled: BundledFont? { BundledFont.allCases.first { $0.family == family } }

    /// The regular letters of the family.
    private var regular: CTFontDescriptor {
        if let bundled, let own = Self.descriptor(of: bundled.regular) { return own }  // not an older one on this Mac
        let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: 12)
        return font.map { $0.fontDescriptor as CTFontDescriptor } ?? CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
    }

    private static func descriptor(of url: URL) -> CTFontDescriptor? {
        (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
    }

    func face(size: Double, bold: Bool = false, italic: Bool = false) -> Face {
        // Letters that the font lacks come from the fonts of the app.
        let spare = BundledFont.allCases.filter { $0.family != family }.compactMap { Self.descriptor(of: $0.regular) }
        let withSpare = { (font: CTFontDescriptor) in
            CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(font, [kCTFontCascadeListAttribute: spare] as CFDictionary), size, nil)
        }
        var font = CTFontCreateWithFontDescriptor(regular, size, nil)
        var has: CTFontSymbolicTraits = []
        if bold, let url = bundled?.bold, let own = Self.descriptor(of: url) {
            font = CTFontCreateWithFontDescriptor(own, size, nil)
            has = .traitBold
        }
        let wanted: CTFontSymbolicTraits = [bold ? .traitBold : [], italic ? .traitItalic : []]
        for traits in [wanted, wanted.intersection(.traitBold), wanted.intersection(.traitItalic)] where bundled == nil && !traits.isEmpty && has.isEmpty {
            guard let styled = CTFontCreateCopyWithSymbolicTraits(font, size, nil, traits, [.traitBold, .traitItalic]),
                CTFontGetSymbolicTraits(styled).isSuperset(of: traits)
            else { continue }
            (font, has) = (styled, traits)
        }
        return Face(
            font: withSpare(CTFontCopyFontDescriptor(font)), isStroked: bold && !has.contains(.traitBold), isSlanted: italic && !has.contains(.traitItalic))
    }

    /// Whether it has the letters that only Mon needs, and the sign that stacks letters.
    var hasMon: Bool {
        if bundled != nil { return true }
        let letters = CTFontCopyCharacterSet(CTFontCreateWithFontDescriptor(regular, 12, nil)) as CharacterSet
        return "ၚၛၜၝၞၟၠကခ္်".unicodeScalars.allSatisfy(letters.contains)
    }

    /// The font for a file. Another font than ours goes in only when its maker allows that, and when it is a file of its own.
    var forExport: ExportFont {
        if let bundled { return ExportFont(bundled) }
        let font = CTFontCreateWithFontDescriptor(regular, 12, nil)
        var file = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
        if file?.pathExtension.lowercased() != "ttf" || !Self.allowsEmbedding(font) { file = nil }
        return ExportFont(family: family, file: file, hasMon: hasMon)
    }

    /// The embedding permission in the font (OS/2 table, fsType): 0 is free, and bit 3 allows it in files that can be edited.
    private static func allowsEmbedding(_ font: CTFont) -> Bool {
        guard let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count > 9 else { return false }
        let rights = Int(table[8]) << 8 | Int(table[9])
        return (rights & 0xF == 0 || rights & 0x8 != 0) && rights & 0x200 == 0
    }
}

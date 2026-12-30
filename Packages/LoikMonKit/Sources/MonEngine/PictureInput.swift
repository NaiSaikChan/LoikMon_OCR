import Foundation
import MLX
import MLXLMCommon
import MonCore

/// Turns a picture into the patches that the model looks at.
enum PictureInput {
    static let patch = 16, merge = 2
    private static let factor = 32, fewest = 65_536, most = 16_777_216  // pixels

    /// The nearest size in steps of 32 pixels that the model accepts.
    static func size(width: Int, height: Int) -> (width: Int, height: Int) {
        let w = Double(width), h = Double(height), f = Double(factor)
        var wide = max(f, (w / f).rounded(.toNearestOrEven) * f), high = max(f, (h / f).rounded(.toNearestOrEven) * f)
        if wide * high > Double(most) {
            let shrink = (w * h / Double(most)).squareRoot()
            (wide, high) = (max(f, (w / shrink / f).rounded(.down) * f), max(f, (h / shrink / f).rounded(.down) * f))
        } else if wide * high < Double(fewest) {
            let grow = (Double(fewest) / (w * h)).squareRoot()
            (wide, high) = ((w * grow / f).rounded(.up) * f, (h * grow / f).rounded(.up) * f)
        }
        return (Int(wide), Int(high))
    }

    /// The patches, and how many there are down and across.
    static func patches(of picture: RGBImage) -> (pixels: MLXArray, frame: THW) {
        let size = size(width: picture.width, height: picture.height)
        let image = Resampler.bicubic.resized(picture, width: size.width, height: size.height)
        let rows = size.height / patch, columns = size.width / patch
        // 0...255 becomes -1...1
        let values = MLXArray(image.pixels, [size.height, size.width, 3]).asType(.float32) / 127.5 - 1
        // The model expects two frames of a film: a picture is shown twice.
        let film = stacked([values, values]).transposed(0, 3, 1, 2)
        let blocks = film.reshaped(1, 2, 3, rows / merge, merge, patch, columns / merge, merge, patch)
        return (blocks.transposed(0, 3, 6, 4, 7, 2, 1, 5, 8).reshaped(rows * columns, 3 * 2 * patch * patch), THW(1, rows, columns))
    }
}

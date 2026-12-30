// Reads pictures from the command line, to compare the app with the Python version.
//
//   loikmon-read convert PUBLISHED_MODEL NEW_FOLDER
//   loikmon-read read|layout|raw MODEL PICTURE.rgb...      a picture is raw RGB in a file named NAME.WIDTHxHEIGHT.rgb
//
// Several pictures are read at once, as in the app.
import Foundation
import MonCore
import MonEngine

func picture(_ path: String) throws -> RGBImage {
    let size = URL(filePath: path).deletingPathExtension().pathExtension.split(separator: "x").compactMap { Int($0) }
    guard size.count == 2 else { throw CocoaError(.fileReadCorruptFile) }
    return RGBImage(width: size[0], height: size[1], pixels: [UInt8](try Data(contentsOf: URL(filePath: path))))
}

let words = Array(CommandLine.arguments.dropFirst())
guard words.count >= 3 else {
    print("loikmon-read convert PUBLISHED_MODEL NEW_FOLDER\nloikmon-read read|layout|raw MODEL PICTURE.WIDTHxHEIGHT.rgb...")
    exit(2)
}
let folder = URL(filePath: words[1]), clock = ContinuousClock()
if words[0] == "convert" {
    let time = try clock.measure { try ModelFiles.convert(from: folder, to: URL(filePath: words[2])) }
    print("Converted in \(time)")
} else {
    let reader = MLXPageReader(spare: 1 << 30) { folder }
    let opening = try await clock.measure { try await reader.open() }
    let pictures = try words.dropFirst(2).map(picture)
    var replies: [ModelReply] = []
    let time = try await clock.measure { replies = try await reader.read(pictures, words[0] == "layout" ? .layout : .text) }
    for (path, reply) in zip(words.dropFirst(2), replies) {
        print("── \(path): \(reply.tokens) tokens, \(reply.ending)")
        print(words[0] == "read" ? ModelAnswer.text(from: reply.text) : reply.text)
    }
    let peak = await reader.peakMemory() / 1_048_576
    FileHandle.standardError.write(Data("opened in \(opening), read in \(time), at most \(peak) MB\n".utf8))
}

import Foundation

/// Writes a ZIP file, the container of Word and EPUB files. The parts are stored as they are: a book is small besides
/// its font, and every program can read it.
struct ZipArchive {
    private struct Entry { let name: Data, checksum: UInt32, size: UInt32, offset: UInt32 }
    private var entries: [Entry] = []
    private var bytes = Data()

    private static let table: [UInt32] = (0..<256).map { n in
        (0..<8).reduce(UInt32(n)) { value, _ in value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1 }
    }

    static func checksum(_ data: Data) -> UInt32 {
        ~data.reduce(~0 as UInt32) { table[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) }
    }

    private static func little(_ values: [(UInt32, Int)]) -> Data {
        var data = Data()
        for (value, count) in values { for i in 0..<count { data.append(UInt8(truncatingIfNeeded: value >> (8 * UInt32(i)))) } }
        return data
    }

    // UTF-8 names, not compressed, 1 January 2020: the same book always gives the same bytes.
    private static func common(_ entry: Entry) -> [(UInt32, Int)] {
        [(20, 2), (0x0800, 2), (0, 2), (0, 2), (0x5021, 2), (entry.checksum, 4), (entry.size, 4), (entry.size, 4), (UInt32(entry.name.count), 2), (0, 2)]
    }

    mutating func add(_ name: String, _ data: Data) {
        let entry = Entry(name: Data(name.utf8), checksum: Self.checksum(data), size: UInt32(data.count), offset: UInt32(bytes.count))
        bytes += Self.little([(0x0403_4B50, 4)] + Self.common(entry)) + entry.name + data
        entries.append(entry)
    }

    mutating func add(_ name: String, _ text: String) { add(name, Data(text.utf8)) }

    /// The whole file.
    func finished() -> Data {
        var list = Data()
        for entry in entries {
            list += Self.little([(0x0201_4B50, 4), (20, 2)] + Self.common(entry) + [(0, 2), (0, 2), (0, 2), (0, 4), (entry.offset, 4)]) + entry.name
        }
        let count = UInt32(entries.count)
        return bytes + list + Self.little([(0x0605_4B50, 4), (0, 2), (0, 2), (count, 2), (count, 2), (UInt32(list.count), 4), (UInt32(bytes.count), 4), (0, 2)])
    }
}

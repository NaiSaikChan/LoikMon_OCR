import Foundation

/// How many pages to read at once. Starts small, and follows what this Mac really manages.
struct Pace: Sendable {
    private static let faster = 1.05, slower = 0.85
    /// Growth of swap during one batch that means the memory is full.
    private static let swap = 1_000_000_000

    private(set) var size: Int
    private(set) var most: Int
    private var rates: [Int: Double] = [:]

    init(memory: Int) {
        let gigabytes = Double(memory) / 1_073_741_824
        (size, most) = switch gigabytes {
        case ..<12: (1, 2)
        case ..<20: (2, 4)
        case ..<48: (4, 8)
        default: (8, 16)
        }
    }

    /// Goes down, and does not come back: the memory was full or it became slower.
    mutating func shrink() {
        size = max(1, size / 2)
        most = size
    }

    mutating func note(pages: Int, tokens: Int, seconds: Double, swap: Int) {
        guard pages >= size, tokens > 0 else { return }  // the last few pages say nothing about the speed
        let rate = Double(tokens) / max(seconds, 1e-6), smaller = rates[size / 2]
        rates[size] = rate
        if swap > Self.swap || smaller.map({ rate < Self.slower * $0 }) ?? false {
            shrink()
        } else if size < most, smaller.map({ rate >= Self.faster * $0 }) ?? true {
            size = min(most, size * 2)
        }
    }
}

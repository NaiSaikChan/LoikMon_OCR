/// Finds answers that go round in circles, which happens on bad paper.
enum LoopCheck {
    static let window = 400, first = 450, every = 50
    private static let longest = 130

    static func isDue(_ step: Int) -> Bool { step > first && step % every == 0 }

    /// Whether the last tokens are the same piece, at most 130 tokens long, over and over.
    static func repeats(_ tokens: some RandomAccessCollection<Int>) -> Bool {
        let tail = Array(tokens.suffix(window))
        guard tail.count >= window else { return false }
        return (1...longest).contains { period in
            zip(tail, tail.dropFirst(period)).allSatisfy { $0 == $1 }
        }
    }
}

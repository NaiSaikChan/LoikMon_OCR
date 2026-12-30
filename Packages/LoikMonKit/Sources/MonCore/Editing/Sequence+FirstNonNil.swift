extension Sequence {
    /// The first result that is not nil.
    func firstNonNil<T>(_ transform: (Element) -> T?) -> T? {
        for element in self { if let found = transform(element) { return found } }
        return nil
    }
}

import SwiftUI

extension Binding where Value == Bool {
    /// True as long as there is a value. Setting false removes it.
    init<T: Sendable>(isPresent value: Binding<T?>) {
        self.init { value.wrappedValue != nil } set: { if !$0 { value.wrappedValue = nil } }
    }
}

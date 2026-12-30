import AppKit
import SwiftUI

/// The icon of the app, as macOS shows it.
struct AppIcon: View {
    let size: Double

    var body: some View {
        Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

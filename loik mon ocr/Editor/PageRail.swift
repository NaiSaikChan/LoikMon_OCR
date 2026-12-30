import MonCore
import SwiftUI

/// The pages of the document in a column, with a mark that tells what is to be done.
struct PageRail: View {
    let navigator: PageNavigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(navigator.document.keys, id: \.self) { key in
                        PageRailItem(document: navigator.document, key: key, isOpen: key == navigator.key) { navigator.go(to: key) }
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 10)
            }
            .onChange(of: navigator.key) { _, key in
                withAnimation(reduceMotion ? nil : .smooth) { scroll.scrollTo(key) }
            }
            .onAppear { scroll.scrollTo(navigator.key, anchor: .center) }
        }
        .frame(width: 108)
        .background(.ground)
    }
}

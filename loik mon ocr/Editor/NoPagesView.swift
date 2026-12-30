import MonCore
import SwiftUI

struct NoPagesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        ContentUnavailableView {
            Label(words[.rangeNone], systemImage: "doc.text.magnifyingglass")
        } actions: {
            Button(words[.stepPages], systemImage: "square.grid.2x2") { model.step = .pages }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

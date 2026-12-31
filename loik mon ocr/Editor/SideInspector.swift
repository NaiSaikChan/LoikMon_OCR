import MonCore
import SwiftUI

/// The panel to the right of the text: finding and replacing, or the chapters.
struct SideInspector: ViewModifier {
    let document: BookDocument
    let navigator: PageNavigator?
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        @Bindable var model = model
        content.inspector(isPresented: $model.isPanelOpen) {
            Group {
                switch model.panel {
                case .chapters: ChaptersView(document: document, navigator: navigator)
                case .find, nil: FindView(document: document, navigator: navigator)
                }
            }
            .inspectorColumnWidth(min: 260, ideal: 320, max: 460)
        }
    }
}

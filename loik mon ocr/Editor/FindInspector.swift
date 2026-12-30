import MonCore
import SwiftUI

struct FindInspector: ViewModifier {
    let document: BookDocument
    let navigator: PageNavigator?
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        @Bindable var model = model
        content.inspector(isPresented: $model.isFinding) {
            FindView(document: document, navigator: navigator).inspectorColumnWidth(min: 260, ideal: 320, max: 460)
        }
    }
}

import MonCore
import SwiftUI

/// The first page: what the app does, and where files are dropped.
struct StartView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.words) private var words

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(spacing: 30) {
                VStack(spacing: 14) {
                    Text("မန်")
                        .font(.custom(AppFont.family, fixedSize: 46))
                        .foregroundStyle(.white)
                        .frame(width: 92, height: 92)
                        .background(.tint, in: .rect(cornerRadius: 22))
                        .accessibilityHidden(true)
                    Text(words[.hero]).appFont(.largeTitle).bold().multilineTextAlignment(.center)
                    Text(words[.welcomeExplained]).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: 620)

                if model.models.current == nil { ModelCard() }

                VStack(spacing: 12) {
                    Image(systemName: "doc.viewfinder").font(.system(size: 40, weight: .light)).foregroundStyle(.tint).accessibilityHidden(true)
                    AddFilesButton(document: nil, title: .choose).buttonStyle(.borderedProminent).controlSize(.extraLarge)
                    Text(words[.dropFiles]).foregroundStyle(.secondary)
                    Text(words[.kinds]).appFont(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(34)
                .frame(maxWidth: 620)
                .background(.background, in: .rect(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.tint.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [8, 6])) }

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { steps.frame(width: 190) }
                    VStack(spacing: 12) { steps }.frame(maxWidth: 480)
                }
                Label(words[.privacy], systemImage: "lock.fill").appFont(.callout).foregroundStyle(.secondary)
                Picker(words[.language], selection: $model.language) {
                    ForEach(AppLanguage.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 320)
            }
            .padding(36)
            .frame(maxWidth: .infinity)
        }
        .background(.ground)
        .navigationTitle("Loik Mon OCR")
    }

    @ContentBuilder private var steps: some View {
        StepCard(number: 1, image: "plus.rectangle.on.folder", title: .stepAdd, text: .addExplained)
        StepCard(number: 2, image: "square.grid.2x2", title: .stepPages, text: .pagesExplained)
        StepCard(number: 3, image: "text.viewfinder", title: .stepCheck, text: .checkExplained)
        StepCard(number: 4, image: "square.and.arrow.up", title: .stepExport, text: .exportExplained)
    }
}

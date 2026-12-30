import MonCore
import SwiftUI

struct AboutView: View {
    @Environment(\.words) private var words
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    var body: some View {
        Form {
            LabeledContent {
                Text(words[.version, Self.version])
            } label: {
                HStack {
                    AppIcon(size: 48)
                    Text("Loik Mon OCR")
                }
            }
            Label(words[.privacy], systemImage: "lock.fill")
            Section {
                credit("Surya LoikMon OCR", "Surya OCR 2.5, Datalab · OpenRAIL-M", "https://huggingface.co/saikchan/surya-mon-ocr")
                credit("Pyidaungsu, Padauk, mm3anonta", "SIL Open Font License 1.1", "https://openfontlicense.org")
                credit("MLX Swift", "MIT, Apple", "https://github.com/ml-explore/mlx-swift")
                credit("mnw.wikipedia.org", "CC BY-SA 4.0", "https://mnw.wikipedia.org")
            } header: {
                Text(words[.credits]).appFont(.headline)
            }
        }
        .formStyle(.grouped)
    }

    private func credit(_ name: String, _ about: String, _ address: String) -> some View {
        LabeledContent {
            Text(about).foregroundStyle(.secondary)
        } label: {
            if let url = URL(string: address) { Link(name, destination: url) }
        }
    }
}

import MonCore
import SwiftUI

struct FormatCard: View {
    let format: ExportFormat
    let isChosen: Bool
    let choose: (ExportFormat) -> Void
    @Environment(\.words) private var words

    var body: some View {
        Button { choose(format) } label: {
            VStack(spacing: 7) {
                Image(systemName: image).font(.system(size: 26)).foregroundStyle(color).frame(height: 32)
                Text(name).appFont(.headline).fontWeight(.semibold)
                Text(words[hint]).appFont(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(.background, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isChosen ? 2.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var name: String {
        switch format {
        case .word: "Word"
        case .epub: "EPUB"
        case .pdf: "PDF"
        case .text: words[.plainText]
        }
    }

    private var hint: Word {
        switch format {
        case .word: .wordHint
        case .epub: .epubHint
        case .pdf: .pdfHint
        case .text: .textHint
        }
    }

    private var image: String {
        switch format {
        case .word: "doc.richtext"
        case .epub: "book"
        case .pdf: "doc.fill"
        case .text: "text.alignleft"
        }
    }

    private var color: Color {
        switch format {
        case .word: .blue
        case .epub: .green
        case .pdf: .red
        case .text: .gray
        }
    }
}

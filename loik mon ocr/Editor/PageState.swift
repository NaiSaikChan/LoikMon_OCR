import MonCore

/// What the list of pages shows about a page.
enum PageState {
    case waiting, failed, look, read, checked

    init(_ page: Page?) {
        self = switch page {
        case nil: .waiting
        case .some(let page) where page.again != nil: .waiting
        case .some(let page) where page.isChecked: .checked
        case .some(let page) where page.status == .failed: .failed
        case .some(let page) where page.warning != nil: .look
        default: .read
        }
    }

    func explanation(_ words: Words) -> String? {
        switch self {
        case .waiting: words[.notReadYet]
        case .failed: words[.failedMark]
        case .look: words[.needsLook]
        case .read: nil
        case .checked: words[.markDone]
        }
    }
}

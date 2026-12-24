#if os(iOS)
import UIKit
#else
import AppKit
#endif

@MainActor
enum PufferfishHaptics {
    #if os(iOS)
    private static let selection = UISelectionFeedbackGenerator()
    private static let open = UIImpactFeedbackGenerator(style: .light)
    private static let confirm = UIImpactFeedbackGenerator(style: .medium)

    static func play(_ haptic: PufferfishMenuEffect.Haptic) {
        switch haptic {
        case .selection: selection.selectionChanged()
        case .open: open.impactOccurred()
        case .confirm: confirm.impactOccurred()
        }
    }
    #else
    static func play(_ haptic: PufferfishMenuEffect.Haptic) {
        let pattern: NSHapticFeedbackManager.FeedbackPattern = switch haptic {
        case .selection: .alignment
        case .open: .generic
        case .confirm: .levelChange
        }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
    #endif
}

import UIKit

/// Apple's own share sheet, the one every app uses, raised from wherever the user is.
enum ActivityPresenter {
    @MainActor
    static func present(_ items: [Any]) {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        top.present(UIActivityViewController(activityItems: items, applicationActivities: nil), animated: true)
    }
}

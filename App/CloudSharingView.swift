import CloudKit
import SwiftUI
import UIKit

/// What the sharing sheet needs to open on a counter.
struct SharePresentation: Identifiable {
    let id: UUID
    let title: String
    let share: CKShare
    let container: CKContainer
}

/// Apple's own sharing sheet: invite by link, see the guests, remove one, stop sharing.
struct CloudSharingView: UIViewControllerRepresentable {
    let presentation: SharePresentation
    let onSaved: () -> Void
    let onStopped: () -> Void

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: presentation.share, container: presentation.container)
        controller.availablePermissions = [.allowPublic, .allowPrivate, .allowReadWrite]
        controller.delegate = context.coordinator
        controller.modalPresentationStyle = .formSheet
        return controller
    }

    func updateUIViewController(_ controller: UICloudSharingController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(title: presentation.title, onSaved: onSaved, onStopped: onStopped)
    }

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let title: String
        let onSaved: () -> Void
        let onStopped: () -> Void

        init(title: String, onSaved: @escaping () -> Void, onStopped: @escaping () -> Void) {
            self.title = title
            self.onSaved = onSaved
            self.onStopped = onStopped
        }

        func itemTitle(for csc: UICloudSharingController) -> String? { title }

        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {}

        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) { onSaved() }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) { onStopped() }
    }
}

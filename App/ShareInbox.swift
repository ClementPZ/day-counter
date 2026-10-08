import CloudKit
import UIKit

/// Where a share link lands, whether the app was closed or open when it was tapped.
enum ShareInbox {
    static var pending: CKShare.Metadata?
    static let arrived = Notification.Name("ShareInbox.arrived")

    static func receive(_ metadata: CKShare.Metadata) {
        pending = metadata
        NotificationCenter.default.post(name: arrived, object: nil)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// App launched by the link.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata { ShareInbox.receive(metadata) }
    }

    /// App already running.
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        ShareInbox.receive(metadata)
    }
}

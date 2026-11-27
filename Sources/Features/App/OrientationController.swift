import UIKit

final class OrientationManager {
    static let shared = OrientationManager()

    var allowedMask: UIInterfaceOrientationMask = .allButUpsideDown

    private init() {}

    func setFullscreen(_ enabled: Bool) {
        guard UIDevice.current.userInterfaceIdiom == .phone else {
            allowedMask = .all
            return
        }

        allowedMask = enabled ? .landscape : .allButUpsideDown

        DispatchQueue.main.async {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                let target: UIInterfaceOrientationMask = enabled ? .landscapeRight : .portrait
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: target)) { _ in }
            }
        }
    }
}

final class AppOrientationDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationManager.shared.allowedMask
    }
}

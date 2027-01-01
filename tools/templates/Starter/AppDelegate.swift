import Boardy
import Checkout
import CheckoutPlugins
import Receipt
import ReceiptPlugins
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: .home) { id, _, _ in
                HomeBoard(identifier: id)
            })
            .install(launcherPlugin: CheckoutLauncherPlugin())
            .install(launcherPlugin: ReceiptLauncherPlugin())
            .initialize { main in
                let home = main.io(.home)
                let checkout = main.io(.checkout)
                let receipt = main.io(.receipt)
                home.flow.handle {
                    checkout.activation.activate()
                }
                checkout.flow.handle {
                    receipt.activation.activate()
                }
                receipt.flow.handle {
                    home.activation.activate(with: .finished)
                }
            }
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let root = UINavigationController()
        window.rootViewController = root
        self.window = window
        window.makeKeyAndVisible()

        PluginLauncher.shared.launch(in: root) { main in
            main.io(.home).activation.activate(with: .ready)
        }
    }
}

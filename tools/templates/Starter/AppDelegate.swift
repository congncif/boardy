import Boardy
import Checkout
import CheckoutPlugins
import Receipt
import ReceiptPlugins
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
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
        let root = UIViewController()
        root.view.backgroundColor = .systemBackground
        let start = UIButton(type: .system)
        start.setTitle("Start", for: .normal)
        start.translatesAutoresizingMaskIntoConstraints = false
        root.view.addSubview(start)
        NSLayoutConstraint.activate([
            start.centerXAnchor.constraint(equalTo: root.view.centerXAnchor),
            start.centerYAnchor.constraint(equalTo: root.view.centerYAnchor)
        ])
        window.rootViewController = root
        self.window = window
        window.makeKeyAndVisible()

        PluginLauncher.with(options: .default)
            .install(launcherPlugin: CheckoutLauncherPlugin())
            .install(launcherPlugin: ReceiptLauncherPlugin())
            .initialize()
            .launch(in: root) { main in
                main.registerFlowSteps(.checkout ->> .receipt)
                main.io(.receipt).flow.handle { [weak start] in
                    start?.setTitle("Done", for: .normal)
                }
                start.addAction(UIAction { [weak main] _ in
                    main?.io(.checkout).activation.activate()
                }, for: .touchUpInside)
            }
    }
}

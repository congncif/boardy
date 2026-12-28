import Boardy
import Dashboard
import UIKit

extension SceneDelegate {
    func launchPlugins(in window: UIWindow) {
        if DismissalSampleLauncher.launchIfRequested(from: self, replacing: window) {
            return
        }

        PluginLauncher.shared.launch(in: window) { main in
            main.io(.dashboard).activation.activate()
        }
    }
}

enum DismissalSampleLauncher {
    static func launchIfRequested(from sceneDelegate: SceneDelegate, replacing originalWindow: UIWindow) -> Bool {
        guard ProcessInfo.processInfo.arguments.contains("-BoardyDismissalSample") else { return false }
        sceneDelegate.window = install(replacing: originalWindow)
        return true
    }

    static func install(replacing originalWindow: UIWindow) -> UIWindow {
        let window: DismissalSampleWindow
        if let scene = originalWindow.windowScene {
            window = DismissalSampleWindow(windowScene: scene)
        } else {
            window = DismissalSampleWindow(frame: originalWindow.bounds)
        }

        let root = DismissalSampleRootViewController()
        window.snapshotObserver = root.recordSnapshot
        window.rootViewController = root
        originalWindow.isHidden = true
        window.makeKeyAndVisible()
        return window
    }
}

final class DismissalSampleWindow: UIWindow {
    var snapshotObserver: ((Int) -> Void)?
    private(set) var snapshotCount = 0

    override func snapshotView(afterScreenUpdates afterUpdates: Bool) -> UIView? {
        snapshotCount += 1
        snapshotObserver?(snapshotCount)
        return super.snapshotView(afterScreenUpdates: afterUpdates)
    }
}

private final class DismissalSampleRootViewController: UIViewController {
    private let snapshotStatus = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.12, green: 0.16, blue: 0.24, alpha: 1)

        let title = UILabel()
        title.text = "Boardy dismissal sample"
        title.font = .preferredFont(forTextStyle: .title1)
        title.textColor = .white

        let detail = UILabel()
        detail.text = "Root nằm phía sau formSheet. Mỗi màn có màu riêng để quan sát snapshot toàn UIWindow."
        detail.numberOfLines = 0
        detail.textColor = .white.withAlphaComponent(0.85)

        snapshotStatus.text = "Snapshot count 0"
        snapshotStatus.accessibilityIdentifier = "snapshot.count.0"
        snapshotStatus.textColor = .systemYellow

        var config = UIButton.Configuration.filled()
        config.title = "Mở chuỗi A → B → C"
        config.baseBackgroundColor = .systemBlue
        config.baseForegroundColor = .white
        config.background.cornerRadius = 12
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)
        let button = UIButton(configuration: config)
        button.addTarget(self, action: #selector(openChain), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, detail, snapshotStatus, button])
        stack.axis = .vertical
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32)
        ])
    }

    func recordSnapshot(_ count: Int) {
        snapshotStatus.text = "Snapshot count \(count)"
        snapshotStatus.accessibilityIdentifier = "snapshot.count.\(count)"
    }

    @objc private func openChain() {
        let a = DismissalSampleScreen(level: 1, color: .systemGreen)
        let navigation = UINavigationController(rootViewController: a)
        navigation.modalPresentationStyle = UIDevice.current.userInterfaceIdiom == .pad ? .formSheet : .pageSheet
        navigation.preferredContentSize = CGSize(width: 560, height: 620)
        present(navigation, animated: true)
    }
}

private final class DismissalSampleScreen: UIViewController {
    private let level: Int
    private let color: UIColor
    private weak var source: DismissalSampleScreen?
    private var didPresentNext = false
    private var appearanceCount = 0
    private let status = UILabel()

    init(level: Int, color: UIColor, source: DismissalSampleScreen? = nil) {
        self.level = level
        self.color = color
        self.source = source
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = color
        navigationItem.title = "Context \(String(UnicodeScalar(64 + level)!))"

        let title = UILabel()
        title.text = "Context \(String(UnicodeScalar(64 + level)!))"
        title.font = .preferredFont(forTextStyle: .largeTitle)
        title.textColor = .white

        let description = UILabel()
        description.text = "iPad dùng formSheet. Màu nền phía ngoài là context trước đó."
        description.numberOfLines = 0
        description.textColor = .white.withAlphaComponent(0.9)

        status.textColor = .white
        status.numberOfLines = 0

        let keep = makeButton(title: "Giữ A, đóng các context con", action: #selector(keepSource))
        let close = makeButton(title: "Đóng toàn bộ về Root", action: #selector(closeContext))
        keep.accessibilityIdentifier = "dismissal.keep.\(level)"
        close.accessibilityIdentifier = "dismissal.close.\(level)"

        let stack = UIStackView(arrangedSubviews: [title, description, status, keep, close])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appearanceCount += 1
        status.text = "viewDidAppear lần \(appearanceCount)"
        guard level < 3, !didPresentNext else { return }
        didPresentNext = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.presentNext()
        }
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseBackgroundColor = UIColor.black.withAlphaComponent(0.2)
        config.baseForegroundColor = .white
        config.background.cornerRadius = 10
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        let button = UIButton(configuration: config)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func presentNext() {
        let nextLevel = level + 1
        let colors: [UIColor] = [.systemGreen, .systemOrange, .systemPurple]
        let next = DismissalSampleScreen(level: nextLevel, color: colors[nextLevel - 1], source: source ?? self)
        next.modalPresentationStyle = UIDevice.current.userInterfaceIdiom == .pad ? .formSheet : .pageSheet
        next.preferredContentSize = CGSize(width: 520, height: 560)
        present(next, animated: true)
    }

    @objc private func keepSource() {
        let source = source ?? self
        source.dismissChildContexts {
            source.status.text = "Đã giữ Context A và đóng toàn bộ context con"
        }
    }

    @objc private func closeContext() {
        let source = source ?? self
        source.dismissContext {
            source.status.text = "Đã đóng toàn bộ về Root"
        }
    }
}

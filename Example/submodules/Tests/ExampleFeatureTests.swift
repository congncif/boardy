@testable import Authentication
@testable import AuthenticationPlugins
import Boardy
@testable import Dashboard
@testable import DashboardPlugins
@testable import EmployeeManagement
@testable import EmployeeManagementPlugins
import UIKit
import XCTest

private final class Application: MainComponent {
    let options: MainOptions = .default
    let registry = BoardProducer()
    var producer: any BoardDynamicProducer { registry }
    private var launchSettings = [(any FlowMotherboard) -> Void]()

    init() {
        let launchers: [any LauncherPlugin] = [
            AuthenticationLauncherPlugin(),
            EmployeeManagementLauncherPlugin(),
            DashboardLauncherPlugin()
        ]
        for launcher in launchers {
            let component = launcher.prepareForLaunching(withOptions: options)
            for plugin in component.modulePlugins {
                plugin.apply(for: self)
            }
            launchSettings.append(component.launchSettings)
        }
    }

    func makeMainboard() -> Motherboard {
        let main = Motherboard(boardProducer: registry)
        launchSettings.forEach { $0(main) }
        return main
    }
}

private final class UserObserver: CurrentUserObserver {
    private(set) var names = [String?]()
    func update(currentUser: User?) {
        names.append(currentUser?.username)
    }
}

private final class LoginRecorder: LoginDelegate {
    private(set) var names = [String]()
    func loadData() {}
    private(set) weak var source: LoginUserInterface?
    func userDidLogin(_ user: User, from source: LoginUserInterface) {
        self.source = source
        names.append(user.username)
    }
}

final class ExampleFeatureTests: XCTestCase {
    func testAuthenticationRegistersItsThreePublicServices() {
        let app = Application()
        XCTAssertTrue(app.registry.produceBoard(for: .login) is LoginBoard)
        XCTAssertTrue(app.registry.produceBoard(for: .currentUser) is CurrentUserBoard)
        XCTAssertTrue(app.registry.produceBoard(for: .logout) is LogoutBoard)
        XCTAssertNil(app.registry.produceBoard(for: .authentication)?.identifier)
    }

    func testLoginNotifiesTheCurrentUserObserverOnlyForValidInput() throws {
        let app = Application()
        let main = app.makeMainboard()
        let state = AuthStateProvider.shared
        let saved = state.currentUser
        state.update(user: nil)
        defer { state.update(user: saved) }

        let observer = UserObserver()
        main.io(.currentUser).activation.activate(with: CurrentUserInput(observer: observer))
        let delegate = LoginRecorder()
        let component = LoginBuilder(authStateProvider: state).build(withDelegate: delegate)
        let screen = try XCTUnwrap(component.userInterface as? LoginViewController)
        screen.loadViewIfNeeded()

        screen.interactor.login(username: "", password: "")
        XCTAssertEqual(observer.names, [nil])
        XCTAssertTrue(delegate.names.isEmpty)

        screen.interactor.login(username: "alice", password: "example")
        XCTAssertEqual(observer.names, [nil, "alice"])
        XCTAssertEqual(delegate.names, ["alice"])
        XCTAssertTrue(delegate.source === screen)

        screen.interactor.login(username: " \t\r\n ", password: "example")
        XCTAssertEqual(state.currentUser?.username, "alice")
        XCTAssertEqual(observer.names, [nil, "alice"])
        XCTAssertEqual(delegate.names, ["alice"])

        screen.interactor.login(username: "\n  Alice  Nguyen\t\r\n", password: "example")
        XCTAssertEqual(state.currentUser?.username, "Alice  Nguyen")
        XCTAssertEqual(observer.names, [nil, "alice", "Alice  Nguyen"])
        XCTAssertEqual(delegate.names, ["alice", "Alice  Nguyen"])
    }

    func testLoginDismissesOnlyTheOriginatingScreenAcrossActivations() throws {
        final class Root: UIViewController {
            override func present(_ viewControllerToPresent: UIViewController, animated: Bool,
                                  completion: (() -> Void)? = nil) {
                completion?()
            }
        }
        final class Screen: UIViewController, LoginUserInterface, LoginControllable {
            var dismissals = [() -> Void]()
            override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
                if let completion { dismissals.append(completion) }
            }
        }
        final class Builder: LoginBuildable {
            var screens = [Screen]()
            weak var firstScreen: Screen?
            func build(withDelegate delegate: LoginDelegate?) -> LoginInterface {
                let screen = Screen()
                if screens.isEmpty { firstScreen = screen }
                screens.append(screen)
                return LoginInterface(userInterface: screen, controller: screen)
            }
        }

        let root = Root()
        let builder = Builder()
        let producer = BoardProducer()
        producer.registerBoard(port: .login) { id in
            LoginBoard(identifier: id, builder: builder, producer: BoardProducer())
        }
        let main = Motherboard(boardProducer: producer)
        main.putIntoContext(root)
        var names = [String]()
        main.io(.login).flow.handle { names.append($0.username) }
        try autoreleasepool {
            main.io(.login).activation.activate()
            main.io(.login).activation.activate()
            let board = try XCTUnwrap(main.getOrProduceBoard(for: .login) as? LoginBoard)
            board.userDidLogin(User(username: "alice"), from: builder.screens[0])
            XCTAssertEqual(builder.screens.map(\.dismissals.count), [1, 0])
            board.userDidLogin(User(username: "bob"), from: builder.screens[1])
            XCTAssertEqual(builder.screens.map(\.dismissals.count), [1, 1])
            XCTAssertTrue(names.isEmpty)
            try XCTUnwrap(builder.screens[0].dismissals.first)()
            XCTAssertEqual(names, ["alice"])
            try XCTUnwrap(builder.screens[1].dismissals.first)()
            XCTAssertEqual(names, ["alice", "bob"])
            XCTAssertNotNil(builder.firstScreen)
            builder.screens.removeFirst()
        }
        XCTAssertNotNil(main.installedBoard(for: .login))
        XCTAssertNil(builder.firstScreen)
    }

    func testLoginPortObservesTheRegisteredSource() throws {
        let app = Application()
        let main = app.makeMainboard()
        let login = try XCTUnwrap(main.getOrProduceBoard(for: .login) as? LoginBoard)
        var direct = [String]()
        main.io(.login).flow.handle { direct.append($0.username) }
        login.sendOutput(User(username: "alice"))
        XCTAssertEqual(direct, ["alice"])
    }

    func testLogoutPreservesNilAndDoesNotNotifyTheAuthenticationRoot() throws {
        let app = Application()
        let main = app.makeMainboard()
        let logout = try XCTUnwrap(main.getOrProduceBoard(for: .logout) as? LogoutBoard)
        var outputs = [String?]()
        main.io(.logout).flow.handle { outputs.append($0?.username) }
        main.io(.authentication).flow.handle { _ in XCTFail("Unexpected root event") }
        logout.sendOutput(nil)
        XCTAssertEqual(outputs, [nil])
    }

    func testDashboardInstallsItsNavigationControllerAndLoadsTheCurrentUser() throws {
        let app = Application()
        let main = app.makeMainboard()
        let window = UIWindow(frame: UIScreen.main.bounds)
        main.putIntoContext(window)
        main.io(.dashboard).activation.activate()
        let navigation = try XCTUnwrap(window.rootViewController as? UINavigationController)
        let dashboard = try XCTUnwrap(navigation.topViewController as? DashboardViewController)
        dashboard.loadViewIfNeeded()
        XCTAssertTrue(main.installedBoard(for: .currentUser) is CurrentUserBoard)
        let first = main.installedBoard(for: .dashboard)
        main.io(.dashboard).activation.activate()
        XCTAssertTrue(main.installedBoard(for: .dashboard) === first)
    }

    func testEmployeeManagementActivatesItsPrivateListInsideTheParent() throws {
        let app = Application()
        let main = app.makeMainboard()
        let navigation = UINavigationController(rootViewController: UIViewController())
        main.putIntoContext(navigation)
        main.io(.employeeManagement).activation.activate()
        let parent = try XCTUnwrap(main.installedBoard(for: .employeeManagement)
            as? EmployeeManagementBoardFactory.EmployeeManagementFlow)
        let local = parent.motherboard
        let list = try XCTUnwrap(local.installedBoard(for: .employeeList) as? EmployeeListBoard)

        XCTAssertNil(app.registry.produceBoard(for: .employeeList)?.identifier)
        XCTAssertNil(main.installedBoard(for: .employeeList)?.identifier)
        XCTAssertTrue(list.delegate === local)
        XCTAssertTrue(list.motherboard.context is EmployeeListViewController)
        XCTAssertTrue(navigation.topViewController is EmployeeListViewController)
    }

    func testEmployeeListCanBeRecreatedInItsOwnScope() throws {
        let app = Application()
        let main = app.makeMainboard()
        let navigation = UINavigationController(rootViewController: UIViewController())
        main.putIntoContext(navigation)
        main.io(.employeeManagement).activation.activate()
        let parent = try XCTUnwrap(main.installedBoard(for: .employeeManagement)
            as? EmployeeManagementBoardFactory.EmployeeManagementFlow)
        let local = parent.motherboard
        let first = try XCTUnwrap(local.installedBoard(for: .employeeList) as? EmployeeListBoard)
        local.removeBoard(for: .employeeList)
        local.io(.employeeList).activation.activate()
        XCTAssertNil(first.delegate)
        XCTAssertTrue(local.installedBoard(for: .employeeList) is EmployeeListBoard)
        XCTAssertFalse(local.installedBoard(for: .employeeList) === first)
    }
}

private final class PresentationRecorder: UIViewController {
    private(set) var presentations = [UIViewController]()
    private(set) var dismissals = [() -> Void]()

    override func present(_ controller: UIViewController, animated: Bool, completion: (() -> Void)? = nil) {
        presentations.append(controller)
        completion?()
    }

    override func dismiss(animated: Bool, completion: (() -> Void)? = nil) {
        if let completion { dismissals.append(completion) }
    }
}

private extension UIView {
    func descendants<T: UIView>(of type: T.Type) -> [T] {
        subviews.flatMap { view -> [T] in
            if let match = view as? T { return [match] }
            return view.descendants(of: type)
        }
    }
}

final class DashboardJourneyTests: XCTestCase {
    private func button(in screen: UIViewController, action: String) throws -> UIButton {
        let buttons = screen.view.descendants(of: UIButton.self)
        return try XCTUnwrap(buttons.first {
            $0.actions(forTarget: screen, forControlEvent: .touchUpInside)?.contains(action) == true
        })
    }

    private func waitForGreeting(_ greeting: String, on screen: DashboardViewController) {
        let rendered = NSPredicate { _, _ in
            screen.view.descendants(of: UILabel.self).contains { $0.text == greeting }
        }
        let update = expectation(for: rendered, evaluatedWith: screen)
        wait(for: [update], timeout: 3)
        screen.view.layoutIfNeeded()
    }

    private func dashboard(in main: Motherboard, window: UIWindow) throws -> DashboardViewController {
        main.putIntoContext(window)
        main.io(.dashboard).activation.activate()
        let navigation = try XCTUnwrap(window.rootViewController as? UINavigationController)
        let dashboard = try XCTUnwrap(navigation.topViewController as? DashboardViewController)
        dashboard.loadViewIfNeeded()
        return dashboard
    }

    func testLoginUpdatesDashboardAndPublishesWithoutDismissingTheRoot() throws {
        let state = AuthStateProvider.shared
        let saved = state.currentUser
        defer { state.update(user: saved) }
        state.update(user: nil)
        let app = Application()
        let main = app.makeMainboard()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let screen = try dashboard(in: main, window: window)
        waitForGreeting("Not logged in yet", on: screen)
        let content = try XCTUnwrap(screen.view.descendants(of: UIScrollView.self).first)
        let button = try button(in: screen, action: "loginButtonTapped")
        XCTAssertTrue(content.isHidden)
        let presenter = PresentationRecorder()
        window.rootViewController = presenter
        var outputs = [String]()
        main.io(.login).flow.handle { outputs.append($0.username) }

        button.sendActions(for: .touchUpInside)
        let login = try XCTUnwrap(presenter.presentations.first as? LoginViewController)
        XCTAssertEqual(presenter.presentations.count, 1)
        XCTAssertNil(main.installedBoard(for: .logout))
        login.loadViewIfNeeded()
        let fields = login.view.descendants(of: UITextField.self)
        let username = try XCTUnwrap(fields.first { !$0.isSecureTextEntry })
        let password = try XCTUnwrap(fields.first { $0.isSecureTextEntry })
        let submit = try XCTUnwrap(login.view.descendants(of: UIButton.self).first)
        username.text = ""
        password.text = "example"
        submit.sendActions(for: .touchUpInside)
        XCTAssertNil(state.currentUser)
        XCTAssertTrue(presenter.dismissals.isEmpty)
        XCTAssertTrue(outputs.isEmpty)

        username.text = "  alice  "
        submit.sendActions(for: .touchUpInside)
        XCTAssertEqual(state.currentUser?.username, "alice")
        waitForGreeting("Hello, alice", on: screen)
        XCTAssertFalse(content.isHidden)
        XCTAssertEqual(button.currentTitle, "Logout")
        XCTAssertTrue(presenter.dismissals.isEmpty)
        XCTAssertEqual(outputs, ["alice"])
    }

    func testLogoutRequestsConfirmationWithoutChangingTheSession() throws {
        let state = AuthStateProvider.shared
        let saved = state.currentUser
        defer { state.update(user: saved) }
        state.update(user: User(username: "alice"))
        let app = Application()
        let main = app.makeMainboard()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let screen = try dashboard(in: main, window: window)
        waitForGreeting("Hello, alice", on: screen)
        let button = try button(in: screen, action: "loginButtonTapped")
        let presenter = PresentationRecorder()
        window.rootViewController = presenter
        main.io(.logout).flow.handle { _ in XCTFail("Logout before confirmation") }

        button.sendActions(for: .touchUpInside)

        let alert = try XCTUnwrap(presenter.presentations.first as? UIAlertController)
        XCTAssertEqual(presenter.presentations.count, 1)
        XCTAssertEqual(alert.actions.map(\.style), [.cancel, .destructive])
        XCTAssertEqual(state.currentUser?.username, "alice")
        XCTAssertNil(main.installedBoard(for: .login))
    }

    func testEmployeeButtonPushesTheListWithoutExposingItsPrivatePort() throws {
        let state = AuthStateProvider.shared
        let saved = state.currentUser
        defer { state.update(user: saved) }
        state.update(user: User(username: "alice"))
        let app = Application()
        let main = app.makeMainboard()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let screen = try dashboard(in: main, window: window)
        waitForGreeting("Hello, alice", on: screen)
        let navigation = try XCTUnwrap(screen.navigationController)
        let button = try button(in: screen, action: "employeeManagementButtonTapped")
        XCTAssertNil(main.installedBoard(for: .employeeManagement))

        button.sendActions(for: .touchUpInside)

        let list = try XCTUnwrap(navigation.topViewController as? EmployeeListViewController)
        list.loadViewIfNeeded()
        XCTAssertEqual(navigation.viewControllers.count, 2)
        XCTAssertTrue(navigation.viewControllers.first === screen)
        XCTAssertNotNil(main.installedBoard(for: .employeeManagement))
        XCTAssertNil(main.installedBoard(for: .employeeList))
    }
}

final class DismissalContextTests: XCTestCase {
    private final class TestWindow: UIWindow {
        final class Cover: UIView {
            var fades = 0
            override var alpha: CGFloat {
                didSet {
                    if alpha == 0 && UIView.inheritedAnimationDuration > 0 { fades += 1 }
                }
            }
        }

        var cover: Cover?
        var snapshots = 0

        override func snapshotView(afterScreenUpdates afterUpdates: Bool) -> UIView? {
            guard let snapshot = super.snapshotView(afterScreenUpdates: afterUpdates) else { return nil }
            let wrapper = Cover(frame: bounds)
            wrapper.addSubview(snapshot)
            cover = wrapper
            snapshots += 1
            return wrapper
        }
    }

    private final class Screen: UIViewController {
        var onAppear: (() -> Void)?
        var dismissals: [Bool] = []

        override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
            dismissals.append(flag)
            super.dismiss(animated: flag, completion: completion)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            onAppear?()
            onAppear = nil
        }
    }

    private final class Navigation: UINavigationController {
        enum Step: Equatable {
            case dismiss(animated: Bool)
            case pop(animated: Bool)
        }

        var steps: [Step] = []

        override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
            steps.append(.dismiss(animated: flag))
            super.dismiss(animated: flag, completion: completion)
        }

        override func popToViewController(_ viewController: UIViewController, animated: Bool) -> [UIViewController]? {
            XCTAssertNil(presentedViewController)
            steps.append(.pop(animated: animated))
            return super.popToViewController(viewController, animated: animated)
        }
    }

    @MainActor
    @discardableResult
    private func show(_ screen: Screen) -> TestWindow {
        let ready = expectation(description: "Màn hình đã xuất hiện")
        screen.onAppear = { ready.fulfill() }
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { TestWindow(windowScene: $0) } ?? TestWindow(frame: UIScreen.main.bounds)
        window.rootViewController = screen.navigationController ?? screen
        window.isHidden = false
        wait(for: [ready], timeout: 2)
        addTeardownBlock { @MainActor in
            window.isHidden = true
            window.rootViewController = nil
        }
        return window
    }

    @MainActor
    private func requireCovered(_ screens: [Screen], in window: TestWindow) {
        for screen in screens {
            screen.onAppear = { [weak window] in
                guard let window, let cover = window.cover else {
                    return XCTFail("Màn trung gian xuất hiện khi chưa được che")
                }
                XCTAssertTrue(window.subviews.last === cover)
                XCTAssertEqual(cover.frame, window.bounds)
                XCTAssertEqual(cover.alpha, 1)
                XCTAssertFalse(cover.isHidden)
            }
        }
    }

    @MainActor
    private func assertReveal(_ window: TestWindow, animated: Bool = true) {
        XCTAssertEqual(window.snapshots, 1)
        XCTAssertEqual(window.cover?.fades, animated ? 1 : 0)
        XCTAssertNil(window.cover?.superview)
    }

    private final class InteractiveExit: NSObject, UIViewControllerTransitioningDelegate,
                                         UINavigationControllerDelegate, UIViewControllerAnimatedTransitioning {
        var driver = UIPercentDrivenInteractiveTransition()

        func animationController(forDismissed dismissed: UIViewController) -> UIViewControllerAnimatedTransitioning? {
            self
        }

        func interactionControllerForDismissal(using animator: UIViewControllerAnimatedTransitioning) -> UIViewControllerInteractiveTransitioning? {
            driver
        }

        func navigationController(_ navigationController: UINavigationController, animationControllerFor operation: UINavigationController.Operation,
                                  from fromVC: UIViewController, to toVC: UIViewController) -> UIViewControllerAnimatedTransitioning? {
            operation == .pop ? self : nil
        }

        func navigationController(_ navigationController: UINavigationController, interactionControllerFor animationController: UIViewControllerAnimatedTransitioning) -> UIViewControllerInteractiveTransitioning? {
            driver
        }

        func transitionDuration(using transitionContext: UIViewControllerContextTransitioning?) -> TimeInterval { 0.2 }

        func animateTransition(using context: UIViewControllerContextTransitioning) {
            guard let outgoing = context.view(forKey: .from) else {
                XCTFail("Thiếu màn hình nguồn")
                context.completeTransition(false)
                return
            }
            if let incoming = context.view(forKey: .to), incoming.superview == nil {
                context.containerView.insertSubview(incoming, belowSubview: outgoing)
            }
            UIView.animate(withDuration: transitionDuration(using: context), animations: {
                outgoing.alpha = 0
            }, completion: { _ in
                outgoing.alpha = 1
                context.completeTransition(!context.transitionWasCancelled)
            })
        }
    }

    @MainActor
    func testInteractiveModalCancelThenRetry() throws {
        let root = Screen(), screen = Screen()
        show(root)
        let exit = InteractiveExit()
        screen.modalPresentationStyle = .custom
        screen.transitioningDelegate = exit
        let ready = expectation(description: "Đã present màn nguồn")
        root.present(screen, animated: true) { ready.fulfill() }
        wait(for: [ready], timeout: 3)
        try assertCancelThenRetry(screen, exit: exit, owner: screen) {
            root.presentedViewController === screen
        }
        XCTAssertNil(root.presentedViewController)
    }

    @MainActor
    func testInteractivePopCancelThenRetry() throws {
        let root = Screen(), screen = Screen()
        let navigation = Navigation(rootViewController: root)
        navigation.pushViewController(screen, animated: false)
        show(screen)
        let exit = InteractiveExit()
        navigation.delegate = exit
        try assertCancelThenRetry(screen, exit: exit, owner: navigation) {
            navigation.topViewController === screen
        }
        XCTAssertEqual(navigation.viewControllers, [root])
    }

    @MainActor
    private func assertCancelThenRetry(_ screen: Screen, exit: InteractiveExit, owner: UIViewController,
                                       stillOpen: @escaping () -> Bool) throws {
        let bus = Bus<(source: UIViewController, value: Int)>()
        var outputs: [Int] = []
        let success = expectation(description: "Chỉ lần thử lại được phát kết quả")
        success.assertForOverFulfill = true
        bus.connectDismissal(of: screen) { value in
            XCTAssertFalse(stillOpen())
            outputs.append(value)
            XCTAssertEqual(outputs, [2])
            if value == 2 { success.fulfill() }
        }

        for attempt in [1, 2] {
            let cancel = attempt == 1
            let ended = expectation(description: "Kết thúc transition lần \(attempt)")
            let driver = UIPercentDrivenInteractiveTransition()
            exit.driver = driver
            bus.transport(input: (screen, attempt))
            let coordinator = try XCTUnwrap(owner.transitionCoordinator)
            XCTAssertTrue(coordinator.isInteractive)
            coordinator.animate(alongsideTransition: nil) { context in
                XCTAssertEqual(context.isCancelled, cancel)
                ended.fulfill()
            }
            driver.update(0.35)
            // Nhấn lại khi transition chưa kết thúc không được mở thêm một lượt.
            bus.transport(input: (screen, 99))
            XCTAssertTrue(outputs.isEmpty)
            if cancel { driver.cancel() } else { driver.finish() }
            wait(for: cancel ? [ended] : [ended, success], timeout: 3)
            XCTAssertEqual(stillOpen(), cancel)
            XCTAssertEqual(outputs, cancel ? [] : [2])
        }
    }

    @MainActor
    func testSingleModalKeepsNativeDismissal() {
        let root = Screen(), modal = Screen()
        let window = show(root)
        present(modal, from: root)
        dismissContext(modal, returningTo: root)
        XCTAssertEqual(root.dismissals, [true])
        XCTAssertNil(root.presentedViewController)
        XCTAssertEqual(window.snapshots, 0)
    }

    @MainActor
    func testPageSheetKeepsNativeDismissalAndCompletesOnce() {
        let root = Screen(), sheet = Screen()
        let window = show(root)
        present(sheet, from: root, style: .pageSheet)

        let finished = expectation(description: "Đóng page sheet đúng một lần")
        finished.assertForOverFulfill = true
        var completions = 0
        sheet.dismissContext {
            completions += 1
            finished.fulfill()
        }

        wait(for: [finished], timeout: 3)
        XCTAssertEqual(completions, 1)
        XCTAssertEqual(root.dismissals, [true])
        XCTAssertNil(root.presentedViewController)
        XCTAssertEqual(window.snapshots, 0)
    }

    @MainActor
    func testDismissalClosesEntirePresentationChain() {
        let root = Screen()
        let window = show(root)
        let a = Screen(), b = Screen(), c = Screen()
        present(a, from: root)
        present(b, from: a)
        present(c, from: b)
        XCTAssertTrue(b.presentedViewController === c)
        requireCovered([a, b], in: window)
        dismissContext(a, returningTo: root)
        XCTAssertNil(root.presentedViewController)
        XCTAssertEqual(root.dismissals, [false])
        XCTAssertEqual(a.dismissals, [false])
        XCTAssertEqual(b.dismissals, [false])
        assertReveal(window)
        XCTAssertNil(a.presentedViewController)
        XCTAssertNil(b.presentedViewController)
    }

    @MainActor
    func testDismissChildContextsKeepsPresentedSource() {
        let root = Screen(), a = Screen(), b = Screen(), c = Screen()
        let window = show(root)
        present(a, from: root)
        present(b, from: a)
        present(c, from: b)
        requireCovered([b], in: window)
        let finished = expectation(description: "Chỉ giữ lại A")
        finished.assertForOverFulfill = true
        a.dismissChildContexts { finished.fulfill() }
        wait(for: [finished], timeout: 3)
        XCTAssertTrue(root.presentedViewController === a)
        XCTAssertNil(a.presentedViewController)
        XCTAssertEqual(a.dismissals, [false])
        XCTAssertEqual(b.dismissals, [false])
        assertReveal(window)
        XCTAssertTrue(root.dismissals.isEmpty)
    }

    @MainActor
    func testDismissChildContextsKeepsPushedSourceAndRespectsAnimationFlag() {
        let root = Screen(), a = Screen(), b = Screen()
        let navigation = Navigation(rootViewController: root)
        navigation.setViewControllers([root, a, b], animated: false)
        let window = show(b)
        present(Screen(), from: b)
        requireCovered([b], in: window)
        let finished = expectation(description: "Quay về A")
        finished.assertForOverFulfill = true
        a.dismissChildContexts(animated: false) { finished.fulfill() }
        wait(for: [finished], timeout: 3)
        XCTAssertEqual(navigation.viewControllers, [root, a])
        assertReveal(window, animated: false)
        XCTAssertEqual(navigation.steps, [.dismiss(animated: false), .pop(animated: false)])
    }

    @MainActor
    func testDismissalClosesPresentedNavigationFromRoot() {
        let root = Screen()
        let window = show(root)
        let a = UIViewController(), b = Screen()
        let navigation = Navigation(rootViewController: a)
        navigation.pushViewController(b, animated: false)
        present(navigation, from: root)
        present(UIViewController(), from: b)
        XCTAssertNotNil(navigation.presentedViewController)
        requireCovered([b], in: window)
        dismissContext(a, returningTo: root)
        XCTAssertNil(root.presentedViewController)
        XCTAssertEqual(root.dismissals, [false])
        XCTAssertEqual(navigation.steps, [.dismiss(animated: false)])
        assertReveal(window)
        XCTAssertNil(navigation.presentedViewController)
    }

    @MainActor
    func testDismissalPopsOnceToPreviousScreen() {
        let root = Screen(), previous = Screen(), a = Screen(), b = Screen(), c = Screen()
        let navigation = Navigation(rootViewController: root)
        navigation.setViewControllers([root, previous, a, b, c], animated: false)
        show(c)
        dismissContext(a, returningTo: previous)
        XCTAssertEqual(navigation.steps, [.pop(animated: true)])
        XCTAssertEqual(navigation.viewControllers, [root, previous])
    }

    @MainActor
    func testDismissalRemovesModalBeforePoppingItsContext() {
        let root = Screen()
        let navigation = Navigation(rootViewController: root)
        let a = UIViewController(), b = Screen()
        let previous = Screen()
        navigation.setViewControllers([root, previous, a, b], animated: false)
        let window = show(b)
        let modal = Screen()
        present(modal, from: b)
        present(Screen(), from: modal)
        XCTAssertTrue(navigation.presentedViewController === modal)
        requireCovered([modal, b], in: window)
        dismissContext(a, returningTo: previous)
        XCTAssertNil(navigation.presentedViewController)
        XCTAssertEqual(modal.dismissals, [false])
        XCTAssertEqual(navigation.steps, [.dismiss(animated: false), .pop(animated: false)])
        assertReveal(window)
        XCTAssertEqual(navigation.viewControllers, [root, previous])
    }

    @MainActor
    private func present(_ screen: UIViewController, from presenter: UIViewController,
                         style: UIModalPresentationStyle = .fullScreen) {
        let ready = expectation(description: "Đã present")
        screen.modalPresentationStyle = style
        presenter.present(screen, animated: true) { ready.fulfill() }
        wait(for: [ready], timeout: 2)
    }

    @MainActor
    private func dismissContext(_ source: UIViewController, returningTo destination: Screen) {
        var appeared = false
        destination.onAppear = { appeared = true }
        let bus = Bus<(source: UIViewController, value: Bool)>()
        let finished = expectation(description: "Đã đóng toàn bộ context")
        finished.assertForOverFulfill = true
        bus.connectDismissal(of: source) { value in
            XCTAssertTrue(value)
            XCTAssertTrue(appeared, "Completion phải chạy khi đã trở về đích")
            finished.fulfill()
        }
        bus.transport(input: (source, true))
        wait(for: [finished], timeout: 3)
    }
}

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

        username.text = "alice"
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

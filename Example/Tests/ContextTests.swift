@testable import Boardy
import BoardyLegacy
import UIKit
import XCTest

// MARK: - Fixtures for nested-flow tests

private extension BoardID {
    static let child: BoardID = "child"
}

/// Produces exactly one identifier, via one factory. Enough for a sub-motherboard to activate
/// something real instead of falling through to `NoBoard` (which presents an alert and traps
/// without a UIKit context).
private final class SingleBoardProducer: ActivatableBoardProducer {
    private let identifier: BoardID
    private let factory: (BoardID) -> ActivatableBoard

    init(identifier: BoardID, factory: @escaping (BoardID) -> ActivatableBoard) {
        self.identifier = identifier
        self.factory = factory
    }

    func produceBoard(identifier requested: BoardID) -> ActivatableBoard? {
        requested == identifier ? factory(requested) : nil
    }
}

/// A minimal `ModernContinuableBoard`: `ActivatableBoard` conformance is only what's needed to
/// install it into a containing `Motherboard`, since `addBoard` requires it.
private final class ParentContinuableBoard: ModernContinuableBoard, LegacyActivatableBoard {
    func activate(withOption _: Any?) {}
}

/// A `BoardFlowAction` a child board can raise, to be traced up through `forwardActionFlow`.
private struct TestFlowAction: BoardFlowAction, Equatable {
    let payload: String
}

/// Raises whatever `BoardFlowAction` it's activated with, via `sendFlowAction`.
private final class ActionRaisingBoard: Board, LegacyActivatableBoard {
    func activate(withOption option: Any?) {
        guard let action = option as? BoardFlowAction else { return }
        sendFlowAction(action)
    }
}

/// Declares `InputType = String` with no override, to exercise the shared default conversion —
/// the difference under test lives entirely in `DedicatedBoard`/`GuaranteedBoard`'s own
/// `activate(withOption:)`, not in any custom adapter.
private final class TypedDedicatedBoard: Board, DedicatedBoard {
    typealias InputType = String

    private(set) var receivedInputs: [String?] = []

    func activate(withInput input: String?) {
        receivedInputs.append(input)
    }
}

private final class TypedGuaranteedBoard: Board, GuaranteedBoard {
    typealias InputType = String

    private(set) var receivedInputs: [String] = []

    func activate(withGuaranteedInput input: String) {
        receivedInputs.append(input)
    }
}

final class ContextTests: XCTestCase {
    // MARK: - Root context resolution

    //
    // These four also serve as the validation of `UIHost`: every later slice relies on it, so a
    // broken helper must fail here rather than inside somebody else's test.

    func testBoardResolvesRootViewControllerFromAWindowContext() {
        let host = UIHost()
        let board = RecordingBoard(identifier: "board")

        board.putIntoContext(host.window)

        XCTAssertTrue(board.rootViewController === host.navigationController)
        XCTAssertTrue(board.window === host.window)
    }

    func testBoardResolvesRootViewControllerFromAViewControllerContext() {
        let screen = UIViewController()
        let board = RecordingBoard(identifier: "board")

        board.putIntoContext(screen)

        XCTAssertTrue(board.rootViewController === screen)
    }

    func testBoardResolvesTheEnclosingNavigationController() {
        let host = UIHost()
        let board = RecordingBoard(identifier: "board")

        board.putIntoContext(host.window)

        XCTAssertTrue(board.navigationController === host.navigationController)
    }

    func testBoardResolvesTheEnclosingTabBarController() {
        let host = UIHost(tabBarBased: true)
        let board = RecordingBoard(identifier: "board")

        board.putIntoContext(host.window)

        XCTAssertTrue(board.tabBarController === host.tabBarController)
    }

    // MARK: - Root context installation

    func testInstallIntoRootViewControllerPutsBoardIntoThatContext() {
        let screen = UIViewController()
        let board = RecordingBoard(identifier: "board")

        board.installIntoRootViewController(screen)

        XCTAssertTrue(board.rootViewController === screen)
    }

    func testInstallIntoWindowPutsBoardIntoThatContext() {
        let host = UIHost()
        let board = RecordingBoard(identifier: "board")

        board.installIntoWindow(host.window)

        XCTAssertTrue(board.window === host.window)
    }

    func testReinstallingContextReplacesTheRootController() {
        let board = RecordingBoard(identifier: "screen")
        let first = UIViewController()
        let second = UIViewController()
        board.installIntoRootViewController(first)
        board.installIntoRootViewController(second)
        XCTAssertTrue(board.rootViewController === second)
    }

    func testGuaranteedBoardAcceptsOnlyConvertibleInputs() {
        let board = TypedGuaranteedBoard(identifier: "required")
        XCTAssertNil(board.convertOptionToInput(42))
        board.activate(withOption: "confirmed")
        XCTAssertEqual(board.receivedInputs, ["confirmed"])
    }

    // MARK: - Nested flow (ModernContinuableBoard)

    func testMountBuildsSubMotherboardAndInstallsIntoContext() {
        let parentBoard = ParentContinuableBoard(identifier: "parent", boardProducer: NoBoardProducer())
        let context = UIViewController()

        let sub = parentBoard.mountContinuousMotherboard(to: context)

        XCTAssertTrue(sub.context === context)
    }

    func testMountBuildOverloadReturnsCallersMotherboardType() {
        let parentBoard = ParentContinuableBoard(identifier: "parent", boardProducer: NoBoardProducer())
        let context = UIViewController()

        // Typing `sub` as the concrete `Motherboard` (not `FlowMotherboard`) only compiles if the
        // `build:` overload actually returns the caller's own type rather than an existential.
        let sub: Motherboard = parentBoard.mountContinuousMotherboard(to: context) { producer in
            Motherboard(identifier: "custom-sub", boardProducer: producer)
        }

        XCTAssertEqual(sub.identifier, "custom-sub")
        XCTAssertTrue(sub.context === context)
    }

    func testAttachRetainsMotherboardOnContextUnlikeMount() {
        let parentBoard = ParentContinuableBoard(identifier: "parent", boardProducer: NoBoardProducer())
        let mountContext = UIViewController()
        let attachContext = UIViewController()

        let mounted = parentBoard.mountContinuousMotherboard(to: mountContext)
        let attached = parentBoard.attachContinuousMotherboard(to: attachContext)

        XCTAssertTrue(attachContext.attachedObjects().contains { $0 === attached as AnyObject })
        XCTAssertFalse(mountContext.attachedObjects().contains { $0 === mounted as AnyObject })
    }

    func testFlowRegisteredInsideSubMotherboardDoesNotFireOnParent() {
        let topMotherboard = Motherboard()
        let parentBoard = ParentContinuableBoard(
            identifier: "parent",
            boardProducer: SingleBoardProducer(identifier: .child) { identifier in
                SyncEmittingBoard<String>(identifier: identifier)
            }
        )
        topMotherboard.addBoard(parentBoard)

        let sibling = SyncEmittingBoard<String>(identifier: "sibling")
        topMotherboard.addBoard(sibling)

        var subFlowFired = false
        let sub = parentBoard.mountContinuousMotherboard(to: UIViewController()) { subMotherboard in
            subMotherboard.registerGeneralFlow(uniqueOutputType: String.self) { _ in
                subFlowFired = true
            }
        }

        // A board outside the sub-motherboard sends the same output type the sub's flow matches —
        // it must not reach a flow registered on the sub.
        sibling.activate(withGuaranteedInput: "from outside")
        XCTAssertFalse(subFlowFired, "a flow registered on the sub-motherboard must not react to boards outside it")

        // Confirm the flow does fire for a board that is actually inside the sub, so the negative
        // result above isn't just a flow that never fires at all.
        sub.activateBoard(identifier: .child, withOption: "from inside")
        XCTAssertTrue(subFlowFired)
    }

    func testFlowActionRaisedInSubMotherboardForwardsToParentBoard() {
        let topMotherboard = Motherboard()
        let parentBoard = ParentContinuableBoard(
            identifier: "parent",
            boardProducer: SingleBoardProducer(identifier: .child) { identifier in
                ActionRaisingBoard(identifier: identifier)
            }
        )
        topMotherboard.addBoard(parentBoard)

        var receivedActions: [TestFlowAction] = []
        topMotherboard.registerGeneralFlow(uniqueOutputType: TestFlowAction.self) {
            receivedActions.append($0)
        }

        let sub = parentBoard.mountContinuousMotherboard(to: UIViewController())
        sub.activateBoard(identifier: .child, withOption: TestFlowAction(payload: "up"))

        XCTAssertEqual(receivedActions, [TestFlowAction(payload: "up")])
    }

    // MARK: - DedicatedBoard versus GuaranteedBoard

    func testDedicatedBoardReceivesNilOnMismatchedOptionWithoutTrapping() {
        let board = TypedDedicatedBoard(identifier: "dedicated")

        board.activate(withOption: 42) // Int, mismatched against the declared String InputType

        XCTAssertEqual(board.receivedInputs, [nil])
    }
}

final class WatchedContentTests: XCTestCase {
    private final class Screen {}

    func testWatchingFiltersLiveObjectsInRegistrationOrderWithoutRetainingThem() throws {
        let board = Board(identifier: "checkout")
        var first: Screen? = Screen()
        let second = Screen()
        let unrelated = NSObject()
        XCTAssertFalse(board.watchedContentIsAvailable)

        board.watch(content: try XCTUnwrap(first))
        board.watch(content: unrelated)
        board.watch(content: second)
        XCTAssertTrue(board.firstAvailableWatchedContent(Screen.self) === first)
        XCTAssertTrue(board.lastAvailableWatchedContent(Screen.self) === second)
        XCTAssertEqual(board.availableWatchedContents(Screen.self).count, 2)

        first = nil
        XCTAssertTrue(board.firstAvailableWatchedContent(Screen.self) === second)
        XCTAssertTrue(board.firstAvailableWatchedContent(NSObject.self) === unrelated)
        XCTAssertTrue(board.watchedContentIsAvailable)

        board.resetWatchedContents()
        withExtendedLifetime((second, unrelated)) {
            XCTAssertFalse(board.watchedContentIsAvailable)
            XCTAssertTrue(board.availableWatchedContents(Screen.self).isEmpty)
        }
    }

    func testReleasingTheLastContentMakesTheBoardAvailableForNewContent() throws {
        let board = Board(identifier: "checkout")
        var screen: Screen? = Screen()
        board.watch(content: try XCTUnwrap(screen))
        XCTAssertTrue(board.watchedContentIsAvailable)

        screen = nil
        XCTAssertFalse(board.watchedContentIsAvailable)

        let replacement = Screen()
        board.watch(content: replacement)
        XCTAssertTrue(board.firstAvailableWatchedContent(Screen.self) === replacement)
    }
}

extension ContextTests {
    func testNavigationFollowsTheSelectedTabAndItsCurrentContent() {
        let tabs = UITabBarController()
        let first = UINavigationController(rootViewController: UIViewController())
        let content = UIViewController()
        let second = UINavigationController(rootViewController: content)
        tabs.viewControllers = [first, second]
        let board = RecordingBoard(identifier: "navigation")
        board.putIntoContext(tabs)
        XCTAssertTrue(board.navigationController === first)

        tabs.selectedIndex = 1
        XCTAssertTrue(board.navigationController === second)

        board.putIntoContext(content)
        XCTAssertTrue(board.navigationController === second)
        XCTAssertTrue(board.tabBarController === tabs)
    }

    func testWindowResolutionFollowsTheViewAcrossWindows() throws {
        let first = UIHost(visible: false)
        let second = UIHost()
        let view = UIView()
        let board = RecordingBoard(identifier: "window")
        first.window.addSubview(view)
        board.putIntoContext(view)
        XCTAssertTrue(board.window === first.window)

        second.window.addSubview(view)
        XCTAssertTrue(board.window === second.window)

        let root = try XCTUnwrap(second.window.rootViewController)
        let attachedWindow = try XCTUnwrap(root.view.window)
        XCTAssertTrue(attachedWindow === second.window)
        board.putIntoContext(root)
        XCTAssertTrue(board.window === second.window)
    }
}

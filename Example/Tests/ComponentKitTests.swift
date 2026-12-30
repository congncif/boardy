@_spi(BoardPortDeclaration) @testable import Boardy
import UIKit
import XCTest

// MARK: - Test Helpers

private enum TestFlowAction: BoardFlowAction {
    case didActivate
    case didInteract
}

private struct TestInput {
    let value: String
}

private struct TestOutput {
    let result: String
}

private struct TestCommand {
    let command: String
}

// MARK: - FlowBoard Tests

final class ComponentKitTests: XCTestCase {}

extension ComponentKitTests {
    func testFlowBoardRegistersBeforeActivationAndForwardsTheChildOutput() {
        let parent = BoardPort<TestFlowIO>("parent")
        let child = BoardPort<TestFlowIO>("child")
        let local = BoardProducer()
        var events = [String]()
        local.registerBoard(port: child) { id in
            FlowBoard<TestFlowIO>(identifier: id, producer: NoBoardProducer(),
                                  flowRegistration: { _ in },
                                  flowActivation: { board, input in board.sendOutput(TestOutput(result: input.value)) },
                                  flowInteraction: { board, _ in board.broadcastAction(.didInteract) })
        }
        let producer = BoardProducer()
        producer.registerBoard(port: parent) { id in
            FlowBoard<TestFlowIO>(identifier: id, producer: local) { board in
                events.append("registered")
                board.motherboard.io(child).flow.sendOutput(through: board)
                board.motherboard.io(child).actionFlow.addTarget(board) { $0.broadcastAction($1) }
            } flowActivation: { board, input in
                board.motherboard.io(child).activation.activate(with: input)
            } flowInteraction: { board, command in
                board.motherboard.io(child).interaction.send(command: command)
            }
        }
        let main = Motherboard(boardProducer: producer)
        main.io(parent).flow.handle { events.append($0.result) }
        main.io(parent).actionFlow.handle { _ in events.append("action") }

        XCTAssertTrue(events.isEmpty)
        main.io(parent).activation.activate(with: TestInput(value: "first"))
        main.io(parent).interaction.send(command: TestCommand(command: "refresh"))
        main.io(parent).activation.activate(with: TestInput(value: "second"))
        XCTAssertEqual(events, ["registered", "first", "action", "second"])
        XCTAssertNil(main.installedBoard(for: child)?.identifier)
    }

    func testFlowBoardReceivesActivationOnTheInstalledInstance() {
        let port = BoardPort<TestFlowIO>("flow")
        var received = [String]()
        let flow = port.makeBoard { id in
            FlowBoard<TestFlowIO>(identifier: id, producer: NoBoardProducer(),
                                  flowRegistration: { _ in },
                                  flowActivation: { board, input in
                                      XCTAssertEqual(board.identifier, id)
                                      received.append(input.value)
                                  }, flowInteraction: { _, _ in })
        }
        let main = Motherboard(boards: [flow])
        main.io(port).activation.activate(with: TestInput(value: "typed"))
        XCTAssertEqual(received, ["typed"])
        XCTAssertTrue(main.installedBoard(for: port) === flow)
    }

    func testCommandDoesNotCreateABoardAndReachesItOnlyWhileActive() {
        let port = BoardPort<TestFlowIO>("commands")
        var received = [String]()
        let producer = BoardProducer()
        producer.registerBoard(port: port) { id in
            FlowBoard<TestFlowIO>(identifier: id, producer: NoBoardProducer(),
                                  flowRegistration: { _ in }, flowActivation: { _, _ in },
                                  flowInteraction: { _, command in received.append(command.command) })
        }
        let main = Motherboard(boardProducer: producer)
        let route = PortDestination(port: port, mainboard: main)
        route.interaction.send(command: TestCommand(command: "early"))
        XCTAssertNil(main.installedBoard(for: port)?.identifier)
        route.activation.activate(with: TestInput(value: "open"))
        route.interaction.send(command: TestCommand(command: "valid"))
        route.completer.complete()
        route.interaction.send(command: TestCommand(command: "late"))
        XCTAssertEqual(received, ["valid"])
    }

    // MARK: FlowBoard - shouldBypassGatewayBarrier follows allowBypassGatewayBarrier

    func testShouldBypassGatewayBarrierReturnsTrueByDefault() {
        let producer = BoardProducer()
        let board = FlowBoard<TestFlowIO>(
            identifier: .flow,
            producer: producer,
            flowRegistration: { _ in },
            flowActivation: { _, _ in },
            flowInteraction: { _, _ in }
        )

        XCTAssertTrue(board.shouldBypassGatewayBarrier(), "shouldBypassGatewayBarrier should return true by default")
    }

    func testShouldBypassGatewayBarrierReturnsFalseWhenSetToFalse() {
        let producer = BoardProducer()
        let board = FlowBoard<TestFlowIO>(
            identifier: .flow,
            producer: producer,
            allowBypassGatewayBarrier: false,
            flowRegistration: { _ in },
            flowActivation: { _, _ in },
            flowInteraction: { _, _ in }
        )

        XCTAssertFalse(board.shouldBypassGatewayBarrier(), "shouldBypassGatewayBarrier should return false when set to false")
    }

    func testShouldBypassGatewayBarrierReturnsTrueWhenSetToTrue() {
        let producer = BoardProducer()
        let board = FlowBoard<TestFlowIO>(
            identifier: .flow,
            producer: producer,
            allowBypassGatewayBarrier: true,
            flowRegistration: { _ in },
            flowActivation: { _, _ in },
            flowInteraction: { _, _ in }
        )

        XCTAssertTrue(board.shouldBypassGatewayBarrier(), "shouldBypassGatewayBarrier should return true when set to true")
    }
}

// MARK: - AlertBoard Tests

extension ComponentKitTests {
    // MARK: AlertBoard - presents UIAlertController with documented style (.alert)

    func testAlertBoardPresentsAlertControllerWithAlertStyle() {
        let host = UIHost()
        let producer = BoardProducer()

        let alertBoard = AlertBoard(identifier: .alert)
        let motherboard = Motherboard(identifier: .main, boardProducer: producer, boards: [alertBoard])
        motherboard.putIntoContext(host.window)

        let alert = Alert(
            title: "Test Title",
            message: "Test Message",
            style: .alert,
            actions: [AlertAction(title: "OK", handler: nil)]
        )

        alertBoard.activate(withGuaranteedInput: alert)

        let presented = host.root.presentedViewController as? UIAlertController
        XCTAssertNotNil(presented, "AlertBoard should present a UIAlertController")
        XCTAssertEqual(presented?.title, "Test Title", "Alert title should match")
        XCTAssertEqual(presented?.message, "Test Message", "Alert message should match")
        XCTAssertEqual(presented?.preferredStyle, .alert, "Alert style should be .alert")
    }

    // MARK: AlertBoard - presents UIAlertController with documented style (.actionSheet)

    func testAlertBoardPresentsAlertControllerWithActionSheetStyle() {
        let host = UIHost()
        let producer = BoardProducer()

        let alertBoard = AlertBoard(identifier: .alert)
        let motherboard = Motherboard(identifier: .main, boardProducer: producer, boards: [alertBoard])
        motherboard.putIntoContext(host.window)

        let alert = Alert(
            title: "Sheet Title",
            message: "Sheet Message",
            style: .actionSheet,
            actions: [AlertAction(title: "Action", handler: nil)]
        )

        alertBoard.activate(withGuaranteedInput: alert)

        let presented = host.root.presentedViewController as? UIAlertController
        XCTAssertNotNil(presented, "AlertBoard should present a UIAlertController")
        XCTAssertEqual(presented?.preferredStyle, .actionSheet, "Alert style should be .actionSheet")
    }

    // MARK: AlertBoard - actions have matching titles

    func testAlertBoardActionsHaveMatchingTitles() {
        let host = UIHost()
        let producer = BoardProducer()

        let alertBoard = AlertBoard(identifier: .alert)
        let motherboard = Motherboard(identifier: .main, boardProducer: producer, boards: [alertBoard])
        motherboard.putIntoContext(host.window)

        let alert = Alert(
            title: nil,
            message: nil,
            style: .alert,
            actions: [
                AlertAction(title: "First", handler: nil),
                AlertAction(title: "Second", handler: nil),
                AlertAction(title: "Third", handler: nil),
            ]
        )

        alertBoard.activate(withGuaranteedInput: alert)

        let presented = host.root.presentedViewController as? UIAlertController
        XCTAssertEqual(presented?.actions.count, 3, "Should have 3 actions")
        XCTAssertEqual(presented?.actions[0].title, "First")
        XCTAssertEqual(presented?.actions[1].title, "Second")
        XCTAssertEqual(presented?.actions[2].title, "Third")
    }

    // MARK: AlertBoard - preferredAction set when shouldBePreferred is true

    func testAlertBoardPreferredActionSetWhenShouldBePreferredIsTrue() {
        let host = UIHost()
        let producer = BoardProducer()

        let alertBoard = AlertBoard(identifier: .alert)
        let motherboard = Motherboard(identifier: .main, boardProducer: producer, boards: [alertBoard])
        motherboard.putIntoContext(host.window)

        let alert = Alert(
            title: nil,
            message: nil,
            style: .alert,
            actions: [
                AlertAction(title: "Cancel", style: .cancel, handler: nil),
                AlertAction(title: "OK", style: .default, shouldBePreferred: true, handler: nil),
            ]
        )

        alertBoard.activate(withGuaranteedInput: alert)

        let presented = host.root.presentedViewController as? UIAlertController
        XCTAssertNotNil(presented?.preferredAction, "preferredAction should be set")
        XCTAssertEqual(presented?.preferredAction?.title, "OK", "preferredAction should be the action with shouldBePreferred = true")
    }

    // MARK: AlertBoard - action handler runs when invoked

    func testAlertActionHandlerRunsWhenInvoked() {
        var handlerCalled = false

        let action = AlertAction(title: "Test", handler: {
            handlerCalled = true
        })

        action.handler?()

        XCTAssertTrue(handlerCalled, "Handler should run when invoked")
    }

    // MARK: AlertBoard - target-based init holds target weakly

    func testAlertActionTargetBasedInitHoldsTargetWeakly() throws {
        class TestTarget: NSObject {
            var callCount = 0
            func handle() {
                callCount += 1
            }
        }

        // The contract is that the *caller's* closure is skipped once the target is gone — count its
        // invocations rather than asserting a flag this test sets itself, which would pass either way.
        var closureInvocations = 0

        var target: TestTarget? = TestTarget()
        weak let weakTarget = target

        let action = AlertAction(title: "Test", target: try XCTUnwrap(target), handler: { t in
            closureInvocations += 1
            t.handle()
        })

        // Handler should work while target is alive
        action.handler?()
        XCTAssertEqual(closureInvocations, 1, "Handler should run while the target is alive")
        XCTAssertEqual(target?.callCount, 1, "Handler should call target while alive")

        // Release the target
        target = nil
        XCTAssertNil(weakTarget, "Target should be deallocated")

        // Invoking the stored handler must not crash and must not reach the released target.
        action.handler?()
        XCTAssertEqual(closureInvocations, 1, "Handler must not run once the target is released")
    }

    // MARK: AlertBoard - activateAlert installs and presents alert

    func testActivateAlertInstallsAndPresentsAlert() {
        let host = UIHost()
        let producer = BoardProducer()

        let motherboard = Motherboard(identifier: .main, boardProducer: producer, boards: [])
        motherboard.putIntoContext(host.window)

        let alert = Alert(
            title: "Via Extension",
            message: "Direct activation",
            style: .alert,
            actions: [AlertAction(title: "OK", handler: nil)]
        )

        motherboard.activateAlert(alert)

        let presented = host.root.presentedViewController as? UIAlertController
        XCTAssertNotNil(presented, "activateAlert should present a UIAlertController")
        XCTAssertEqual(presented?.title, "Via Extension", "Alert title should match")
    }
}

// MARK: - BoardID Extensions

private extension BoardID {
    static let flow = BoardID(rawValue: "test-flow")
    static let alert = BoardID(rawValue: "test-alert")
    static let main = BoardID(rawValue: "test-main")
}

private enum TestFlowIO: BoardIO {
    typealias Input = TestInput
    typealias Output = TestOutput
    typealias Command = TestCommand
    typealias Action = TestFlowAction
}

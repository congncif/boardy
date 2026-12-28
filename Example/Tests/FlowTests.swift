@_spi(BoardPortDeclaration) import Boardy
import BoardyLegacy
import UIKit
import XCTest

private enum LineIO: BoardIO {
    typealias Input = String
    typealias Output = String
    enum Action: BoardFlowAction { case submitted }
}

private final class LineBoard: Board, TypedBoard {
    typealias IO = LineIO

    func activate(with input: String) {
        sendOutput(input)
    }
}

final class FlowTests: XCTestCase {
    private let source = BoardPort<LineIO>("line.source")
    private let destination = BoardPort<LineIO>("line.destination")

    func testLegacyChainFallsBackForUnhandledValues() {
        let board = SyncEmittingBoard<Any>(identifier: "legacy")
        let main = Motherboard(boards: [board])
        var events = [String]()
        main.registerChainFlow(matchedIdentifiers: [board.identifier], target: self)
            .handle(outputType: Int.self) { _, value in events.append("number: \(value)") }
            .handle(outputType: String.self) { _, value in events.append("text: \(value)") }
            .eventuallyHandle { _, value in
                XCTAssertEqual(value as? Bool, false)
                events.append("fallback")
            }

        board.sendOutput(11)
        board.sendOutput("hello")
        board.sendOutput(false)

        XCTAssertEqual(events, ["number: 11", "text: hello", "fallback"])
    }

    func testGuaranteedFlowDeliversTheValueToTheRegisteredTarget() {
        let board = SyncEmittingBoard<String>(identifier: "legacy")
        let main = Motherboard(boards: [board])
        var results = [String]()
        main.registerGuaranteedFlow(matchedIdentifiers: [board.identifier], target: self,
                                    uniqueOutputType: String.self) { target, value in
            XCTAssertTrue(target === self)
            results.append(value)
        }
        board.sendOutput("text")
        XCTAssertEqual(results, ["text"])
    }

    func testCompletionReleasesTheInstalledInstance() {
        let main = Motherboard()
        weak var installed: LineBoard?
        do {
            let board = source.makeBoard { LineBoard(identifier: $0) }
            installed = board
            main.addBoard(board)
        }
        XCTAssertNotNil(installed)
        PortDestination(port: source, mainboard: main).completer.complete()
        XCTAssertNil(installed)
    }

    func testChainForwardsTheValueToTheFinalBoard() {
        let end = BoardPort<LineIO>("line.end")
        let producer = BoardProducer()
        for port in [source, destination, end] {
            producer.registerBoard(port: port) { LineBoard(identifier: $0) }
        }
        let main = Motherboard(boardProducer: producer)
        var results = [String]()
        main.registerFlowSteps(source ->> destination ->> end)
        main.io(end).flow.handle { results.append($0) }
        main.io(source).activation.activate(with: "message")
        XCTAssertEqual(results, ["message"])
    }

    func testBindingForwardsEachOutputToTheBusOnce() {
        let main = Motherboard(boards: [source.makeBoard { LineBoard(identifier: $0) }])
        let bus = Bus<String>()
        var values = [String]()
        bus.connect(BusCable { values.append($0) })
        main.io(source).flow.bind(to: bus)
        for value in ["one", "two"] { main.io(source).activation.activate(with: value) }
        XCTAssertEqual(values, ["one", "two"])
    }

    func testConditionalForwardingCreatesTheDestinationOnlyForAcceptedValues() {
        let producer = BoardProducer()
        var creations = 0
        producer.registerBoard(port: source) { LineBoard(identifier: $0) }
        producer.registerBoard(port: destination) { id in
            creations += 1
            return LineBoard(identifier: id)
        }
        let main = Motherboard(boardProducer: producer)
        var results = [String]()
        main.io(source).flow.activate(main.io(destination).activation, where: { !$0.isEmpty })
        main.io(destination).flow.handle { results.append($0) }

        main.io(source).activation.activate(with: "")
        XCTAssertEqual(creations, 0)
        main.io(source).activation.activate(with: "accepted")
        XCTAssertEqual(creations, 1)
        XCTAssertEqual(results, ["accepted"])
    }

    func testCompletionFollowsOutputAndIgnoresOtherAddresses() {
        let first = source.makeBoard { LineBoard(identifier: $0) }
        let second = destination.makeBoard { LineBoard(identifier: $0) }
        let main = Motherboard(boards: [first, second])
        let route = PortDestination(port: source, mainboard: main)
        var events = [String]()
        route.flow.handle { events.append($0) }
        route.completion.handle { events.append($0 ? "done" : "cancelled") }

        second.complete()
        route.activation.activate(with: "value")
        first.complete(false)
        first.complete()
        XCTAssertEqual(events, ["value", "cancelled"])
    }

    func testActionIsDeliveredOnlyToItsSourceObservers() {
        let first = source.makeBoard { LineBoard(identifier: $0) }
        let second = destination.makeBoard { LineBoard(identifier: $0) }
        let main = Motherboard(boards: [first, second])
        var actions = [LineIO.Action]()
        main.io(source).actionFlow.handle { actions.append($0) }

        second.broadcastAction(.submitted)
        first.broadcastAction(.submitted)
        XCTAssertEqual(actions, [.submitted])
    }

    func testDestinationDoesNotRetainItsMotherboard() {
        var owner: Motherboard? = Motherboard()
        weak var reference = owner
        let route = owner?.io(source)
        owner = nil
        XCTAssertNil(reference)
        route?.activation.activate(with: "detached")
    }
}

final class BusTests: XCTestCase {
    func testSourceFiltersByIdentityWithoutRetainingTarget() {
        let bus = Bus<(source: NSObject, value: Int)>()
        let second = NSMutableString(string: "same")
        var received: [Int] = []
        bus.connect(source: second) { _, value in received.append(-value) }
        let reference = autoreleasepool {
            let first = NSMutableString(string: "same")
            XCTAssertEqual(first, second)
            bus.connect(source: first) { _, value in received.append(value) }
            bus.transport(input: (first, 1))
            return { [weak first] in first }
        }
        XCTAssertNil(reference())
        bus.transport(input: (second, 2))
        XCTAssertEqual(received, [1, -2])
    }

    @MainActor
    func testDismissalWaitsForModalCompletionAndFiltersSource() {
        let bus = Bus<(source: UIViewController, value: Bool)>()
        let screen = DismissSpy()
        let other = DismissSpy()
        var results: [Bool] = []
        bus.connectDismissal(of: screen) { results.append($0) }
        bus.connectDismissal(of: other) { _ in XCTFail() }
        bus.transport(input: (screen, false))
        XCTAssertNil(other.finish)
        XCTAssertTrue(results.isEmpty)
        screen.finish?()
        XCTAssertEqual(results, [false])
    }

    @MainActor
    func testDismissalRemovesSourceAndAllLaterPushes() {
        let root = UIViewController()
        let a = UIViewController(), b = UIViewController(), c = UIViewController()
        let navigation = UINavigationController()
        navigation.setViewControllers([root, a, b, c], animated: false)
        let bus = Bus<(source: UIViewController, value: Int)>()
        var results: [Int] = []
        bus.connectDismissal(of: a) { results.append($0) }
        bus.connectDismissal(of: b) { _ in XCTFail() }
        bus.connectDismissal(of: c) { _ in XCTFail() }
        bus.transport(input: (a, 1))
        XCTAssertEqual(navigation.viewControllers, [root])
        XCTAssertEqual(results, [1])
    }

    @MainActor
    func testDismissalPreservesApplicationRootWhenThereIsNoPresenter() {
        let root = UIViewController()
        let navigation = UINavigationController(rootViewController: root)
        navigation.pushViewController(UIViewController(), animated: false)
        let bus = Bus<(source: UIViewController, value: Bool)>()
        var results: [Bool] = []
        bus.connectDismissal(of: root) { results.append($0) }
        bus.transport(input: (root, false))
        XCTAssertEqual(navigation.viewControllers, [root])
        XCTAssertEqual(results, [false])
    }

    @MainActor
    func testDismissalUsesStackEntryOfEmbeddedController() {
        let root = UIViewController(), page = UIViewController(), child = UIViewController()
        page.addChild(child)
        child.didMove(toParent: page)
        let navigation = UINavigationController()
        navigation.setViewControllers([root, page, UIViewController()], animated: false)
        var calls = 0
        child.dismissChildContexts(animated: false) { calls += 1 }
        XCTAssertEqual(navigation.viewControllers, [root, page])
        XCTAssertEqual(calls, 1)
        child.dismissContext(animated: false) { calls += 1 }
        XCTAssertEqual(navigation.viewControllers, [root])
        XCTAssertEqual(calls, 2)
    }

    @MainActor
    func testDismissingNoChildContextsCompletesWithoutDismissingSelf() {
        let screen = DismissSpy()
        var calls = 0
        screen.dismissChildContexts { calls += 1 }
        XCTAssertNil(screen.finish)
        XCTAssertEqual(calls, 1)
    }

    func testBusHandlerCanConnectToTheSameBus() {
        let bus = Bus<String>()
        var received: [String] = []

        bus.connect(BusCable<String> { [weak bus] value in
            received.append("first:\(value)")
            if value == "one" {
                bus?.connect(BusCable<String> { later in
                    received.append("second:\(later)")
                })
            }
        })

        bus.transport(input: "one")
        bus.transport(input: "two")

        // The cable added mid-transport takes effect from the next transport, not retroactively.
        XCTAssertEqual(received, ["first:one", "first:two", "second:two"])
    }

    /// A handler that invalidates its own cable must not disturb the transport in progress.
    func testBusHandlerCanInvalidateItsOwnCableDuringTransport() {
        let bus = Bus<String>()
        var received: [String] = []

        let once = BusCable<String> { received.append("once:\($0)") }
        bus.connect(once)
        bus.connect(BusCable<String> { value in
            received.append("always:\(value)")
            once.invalidate()
        })

        bus.transport(input: "one")
        bus.transport(input: "two")

        XCTAssertEqual(received, ["once:one", "always:one", "always:two"])
    }

    /// Re-entering `transport` from a handler must not trap either.
    func testBusHandlerCanReenterTransport() {
        let bus = Bus<String>()
        var received: [String] = []

        bus.connect(BusCable<String> { [weak bus] value in
            received.append(value)
            if value == "outer" {
                bus?.transport(input: "inner")
            }
        })

        bus.transport(input: "outer")

        XCTAssertEqual(received, ["outer", "inner"])
    }
}

private final class EventRecorder {
    var values = [String]()
}

final class ChainDataHandlerTests: XCTestCase {
    func testFirstMatchWinsAndUnhandledDataFallsBack() {
        let target = EventRecorder()
        let handlers = ChainDataHandler(target)
            .with(dataType: Int.self) { $0.values.append(String($1)) }
            .with(dataType: Int.self) { _, _ in XCTFail("Second handler matched") }
            .with(dataType: String.self) { $0.values.append($1) }
            .fallback { recorder, value in
                XCTAssertNil(value)
                recorder.values.append("empty")
            }

        handlers.handle(data: 7)
        handlers.handle(data: "ready")
        handlers.handle(data: nil)
        XCTAssertEqual(target.values, ["7", "ready", "empty"])
    }

    func testReleasedTargetReceivesNeitherMatchesNorFallbacks() {
        let handlers: ChainDataHandler<EventRecorder>
        do {
            let target = EventRecorder()
            handlers = ChainDataHandler(target)
                .with(dataType: String.self) { _, _ in XCTFail("Released target") }
                .fallback { _, _ in XCTFail("Released target") }
            XCTAssertTrue(handlers.target === target)
        }
        XCTAssertNil(handlers.target)
        handlers.handle(data: "late")
        handlers.handle(data: nil)
    }
}

extension BusTests {
    func testVoidSignalStopsReachingAReleasedTarget() {
        let bus = Bus<Void>()
        var calls = 0
        do {
            let target = EventRecorder()
            bus.connect(target: target) { _ in calls += 1 }
            withExtendedLifetime(target) { bus.transport() }
        }
        bus.transport()
        XCTAssertEqual(calls, 1)
    }

    func testNilTransportDeliversOneEvent() {
        let bus = Bus<Any?>()
        var values = [Any?]()
        bus.deliver { values.append($0) }
        bus.transport()
        XCTAssertEqual(values.count, 1)
        XCTAssertTrue(values.allSatisfy { $0 == nil })
    }
}

private final class DismissSpy: UIViewController {
    var finish: (() -> Void)?
    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        finish = completion
    }
}

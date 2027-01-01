@_spi(BoardPortDeclaration) @testable import Boardy
import BoardyLegacy
import UIComposable
import UIKit
import XCTest

private enum ProbeAction: BoardFlowAction, Equatable {
    case received(Bool)
}

private enum ProbeIO: BoardIO {
    typealias Input = Int
    typealias Output = String
    typealias Command = Bool
    typealias Action = ProbeAction
}

private enum DifferentIO: BoardIO {
    typealias Input = Int
    typealias Output = Bool
    typealias Command = Bool
    typealias Action = ProbeAction
}

private extension BoardPort where IO == ProbeIO {
    static var probe: BoardPort<ProbeIO> { .init("test.port.probe") }
}

private final class ProbeBoard: Board, TypedBoard {
    typealias IO = ProbeIO
    func activate(with input: Int) { sendOutput(String(input)) }
    func handle(command: Bool) { broadcastAction(.received(command)) }
}

private final class PortComponent: MainComponent {
    let options: MainOptions = .default
    let root = BoardProducer()
    var producer: any BoardDynamicProducer { root }
}

final class TypedModulePluginTests: XCTestCase {
    func testLazyPluginKeepsInternalRegistrationsLocal() {
        let component = PortComponent()
        let child = BoardPort<ProbeIO>("test.child")
        var events = [String]()
        let plugin = TypedModuleBuilderPlugin(port: .probe, registrations: { _, _ in
            BoardRegistration(port: child) { ProbeBoard(identifier: $0) }
            BoardRegistration("test.legacy") { RecordingBoard(identifier: $0) }
        }, didLoad: { _ in events.append("load") }) { id, _, local in
            events.append("build")
            XCTAssertTrue(local.produceBoard(for: child) is ProbeBoard)
            XCTAssertTrue(local.produceBoard(identifier: "test.legacy") is RecordingBoard)
            return ProbeBoard(identifier: id)
        }
        XCTAssertEqual(plugin.identifier, "test.port.probe")
        plugin.apply(for: component)
        XCTAssertEqual(events, ["load"])
        XCTAssertEqual(component.root.registrations.map { $0.identifier }, [plugin.identifier])
        let main = Motherboard(boardProducer: component.producer)
        var output: String?
        main.io(.probe).flow.handle { output = $0 }
        main.io(.probe).activation.activate(with: 12)
        XCTAssertEqual(output, "12")
        XCTAssertEqual(events, ["load", "build"])
    }

    func testRegistrationPreservesAliasAndIdentity() {
        let typed = BoardRegistration(port: .probe) { ProbeBoard(identifier: $0) }
        let legacy = BoardRegistration("test.port.probe") { ProbeBoard(identifier: $0) }
        XCTAssertEqual(Set([typed, legacy]).count, 1)
        let alias = BoardPort<ProbeIO>("alias")
        XCTAssertNil(typed.constructor("alias"))
        XCTAssertEqual(typed.make(from: .probe, to: alias)?.identifier, "alias")
        let plugin = TypedModuleBuilderPlugin(port: .probe) { id, _, _ in ProbeBoard(identifier: id) }
        let component = PortComponent()
        plugin.apply(for: component)
        XCTAssertEqual(component.producer.matchBoard(from: .probe, to: alias)?.identifier, "alias")
    }
}

private final class SwitchingProducer: ActivatableBoardProducer {
    func produceBoard<IO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        BoardPort<IO>(result.identifier.contract == nil ? port.id : result.identifier).checked(result)
    }

    var result: any ActivatableBoard
    init(_ result: any ActivatableBoard) { self.result = result }
    func produceBoard(identifier _: BoardID) -> (any ActivatableBoard)? { result }
}

private final class PackageCapture: Board, ActivatableBoard {
    var captured: BoardDelivery?
    func receiveActivation(_ delivery: BoardDelivery) { captured = delivery }
}

private enum EchoIO: BoardIO {
    typealias Input = Int
    typealias Output = Int
}

private final class IntEcho: Board, TypedBoard {
    typealias IO = EchoIO
    func activate(with input: Int) { sendOutput(input) }
}

private enum IdenticalIO: BoardIO {
    typealias Input = Int
    typealias Output = String
    typealias Command = Bool
    typealias Action = ProbeAction
}

private enum EventIO: BoardIO {
    typealias Output = ProbeAction
    typealias Command = Void
    typealias Action = ProbeAction
}

private final class EventBoard: Board, TypedBoard {
    typealias IO = EventIO
    var commands = 0
    func activate(with _: Void) { sendOutput(.received(false)) }
    func handle(command _: Void) {
        commands += 1
        broadcastAction(.received(true))
    }
}

private enum OptionalIO: BoardIO {
    typealias Input = String?
    typealias Output = String?
}

private final class OptionalBoard: Board, TypedBoard {
    typealias IO = OptionalIO
    func activate(with input: String?) { sendOutput(input) }
}

private final class GatedBoard: Board, TypedBoard {
    typealias IO = EchoIO
    var gate: ActivationBarrier?
    func activationBarrier(for _: Int) -> ActivationBarrier? { gate }
    func activate(with input: Int) { sendOutput(input) }
}

private final class MutableRouteBoard: TypedBoard {
    typealias IO = EchoIO
    var identifier: BoardID
    weak var delegate: (any BoardDelegate)?
    var context: AnyObject? { nil }
    func putIntoContext(_: AnyObject) {}
    init(_ id: BoardID) { identifier = id }
    func activate(with input: Int) { sendOutput(input) }
}

private enum CollidingIO: BoardIO {
    struct Input: Hashable {
        let value: Int
        func hash(into hasher: inout Hasher) { hasher.combine(0) }
    }
}

private final class PrivateGate: Board, TypedBoard {
    typealias IO = EchoIO
    var values = [Int]()
    func activate(with input: Int) { values.append(input) }
}

private struct SelectItem: UIPluginAction {
    typealias Response = Bool
    let itemID: Int
}

private struct SelectCommand: UIPluginCommand {
    typealias Response = String
    let itemID: Int
}

final class ComposablePluginTests: XCTestCase {
    private let id = UIPluginID("test.selection")
    private let row = UIPluginElementID("main")

    @MainActor
    func testPluginActionActivatesTypedPortOnlyWhileInstalled() async throws {
        let producer = BoardProducer()
        producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        let main: FlowComposableMotherboard = producer.produceComposableMotherboard(identifier: "feed")
        let engine = UICompositionEngine(onSnapshotChange: { _ in })
        let key = UIElementKey(pluginID: id, elementID: row)
        var installed: UIPluginContext?
        var outputs = [String]()
        var factories = 0
        let plugin = main.makePlugin(for: .probe, id: id, onActivate: { context in
            installed = context
            context.handle(SelectCommand.self) { command in
                main.io(.probe).activation.activate(with: command.itemID)
                return "ok"
            }
        }) { [row] value, revision, _ in
            outputs.append(value)
            return [UIPluginElement(id: row, revision: revision) {
                factories += 1
                let controller = UIViewController()
                controller.title = value
                return controller
            }]
        }
        engine.handle(SelectItem.self) { [id] source, action in
            guard source.pluginID == id else { return false }
            main.io(.probe).activation.activate(with: action.itemID)
            return true
        }
        let placement = UIPlacementPlan(ranks: [key: 7])
        XCTAssertTrue(engine.setPlugins([plugin], placement: placement))
        XCTAssertTrue(engine.currentSnapshot.elements.isEmpty)
        let context = try XCTUnwrap(installed)
        guard case .success(true) = await context.send(SelectItem(itemID: 42)) else {
            return XCTFail("Host phải nhận action từ plugin đang hoạt động")
        }
        XCTAssertEqual(outputs, ["42"])
        XCTAssertEqual(factories, 0)
        let first = try XCTUnwrap(engine.currentSnapshot.elements.first)
        XCTAssertEqual(first.key, key)
        XCTAssertEqual(first.rank, 7)
        XCTAssertEqual(try first.makeViewController().title, "42")
        XCTAssertEqual(factories, 1)

        let batch = await engine.send(SelectCommand(itemID: 43), to: .plugin(id))
        guard case .success("ok") = try XCTUnwrap(batch.results.first).outcome else {
            return XCTFail("Plugin phải nhận đúng command đã đăng ký")
        }
        let second = try XCTUnwrap(engine.currentSnapshot.elements.first)
        XCTAssertGreaterThan(second.revision, first.revision)
        XCTAssertEqual(try second.makeViewController().title, "43")

        _ = engine.removePlugin(id: id)
        guard case .pluginRemoved = await context.send(SelectItem(itemID: 44)) else {
            return XCTFail("Context cũ phải bị từ chối sau khi gỡ plugin")
        }
        main.io(.probe).activation.activate(with: 45)
        XCTAssertTrue(engine.currentSnapshot.elements.isEmpty)
        XCTAssertTrue(engine.setPlugins([plugin], placement: placement))
        XCTAssertTrue(engine.currentSnapshot.elements.isEmpty)
        main.io(.probe).activation.activate(with: 46)
        XCTAssertEqual(outputs, ["42", "43", "46"])
    }

    @MainActor
    func testOnlyTheBoundPortUpdatesAndNilIsAnOutput() {
        let port = BoardPort<OptionalIO>("test.plugin.optional")
        let other = BoardPort<OptionalIO>("test.plugin.other")
        let main = ComposableMotherboard(boards: [
            port.makeBoard { OptionalBoard(identifier: $0) },
            other.makeBoard { OptionalBoard(identifier: $0) },
        ])
        let engine = UICompositionEngine(onSnapshotChange: { _ in })
        var outputs = [String?]()
        let plugin = main.makePlugin(for: port, id: id) { value, _, _ in
            outputs.append(value)
            return []
        }
        engine.setPlugins([plugin], placement: UIPlacementPlan(ranks: [:]))
        main.io(other).activation.activate(with: "other")
        main.io(port).activation.activate(with: "item")
        main.io(port).activation.activate(with: nil)
        XCTAssertEqual(outputs, ["item", nil])
    }

    @MainActor
    func testDelayedOutputCannotReplaceNewerStateOrEnterANewInstallation() async {
        let board = BoardPort.probe.makeBoard { ProbeBoard(identifier: $0) }
        let main = ComposableMotherboard(boards: [board])
        let engine = UICompositionEngine(onSnapshotChange: { _ in })
        let placement = UIPlacementPlan(ranks: [:])
        var outputs = [String]()
        let plugin = main.makePlugin(for: .probe, id: id) { value, _, _ in
            XCTAssertTrue(Thread.isMainThread)
            outputs.append(value)
            return []
        }
        let source = Locked(board)
        // Giữ main queue đến khi background đã giao output vào flow.
        func enqueue(_ value: String) {
            let sent = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                let sender = source.withLock { $0 }
                sender.sendOutput(value)
                sent.signal()
            }
            XCTAssertEqual(sent.wait(timeout: .now() + 3), .success)
        }
        func drain() async {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.async { continuation.resume() }
            }
        }
        engine.setPlugins([plugin], placement: placement)
        enqueue("late")
        board.sendOutput("current")
        await drain()
        XCTAssertEqual(outputs, ["current"])

        enqueue("removed")
        _ = engine.removePlugin(id: id)
        engine.setPlugins([plugin], placement: placement)
        await drain()
        XCTAssertEqual(outputs, ["current"])
        enqueue("new")
        await drain()
        XCTAssertEqual(outputs, ["current", "new"])
    }

    @MainActor
    func testRemovingAFlowCanReleaseTheEngineAndCancelItsSubscription() throws {
        let main = ComposableMotherboard()
        for reset in [false, true] {
            weak var retainedByFlow: UICompositionEngine?
            do {
                let engine = UICompositionEngine(onSnapshotChange: { _ in })
                retainedByFlow = engine
                let plugin = main.makePlugin(for: .probe, id: id) { _, _, _ in [] }
                engine.setPlugins([plugin], placement: UIPlacementPlan(ranks: [:]))
                main.io(.probe).flow.handle { [engine] _ in withExtendedLifetime(engine) {} }
            }
            XCTAssertNotNil(retainedByFlow)
            if reset {
                main.resetFlows()
            } else {
                main.removeFlow(by: try XCTUnwrap(main.portFlows.identifiers.last))
            }
            XCTAssertNil(retainedByFlow)
            XCTAssertTrue(main.portFlows.identifiers.isEmpty)
        }
    }

    @MainActor
    func testReplacementAndEngineReleaseRemoveOnlyThePluginObserver() {
        let main = ComposableMotherboard(boards: [BoardPort.probe.makeBoard { ProbeBoard(identifier: $0) }])
        var other = [String]()
        main.io(.probe).flow.handle { other.append($0) }
        let original = main.portFlows.identifiers
        var engine: UICompositionEngine? = UICompositionEngine(onSnapshotChange: { _ in })
        let placement = UIPlacementPlan(ranks: [:])
        var calls = [String]()
        let first = main.makePlugin(for: .probe, id: id) { _, _, _ in
            calls.append("first")
            return []
        }
        engine?.setPlugins([first], placement: placement)
        engine?.setPlugins([first], placement: placement)
        main.io(.probe).activation.activate(with: 1)
        engine?.setPlugins([main.makePlugin(for: .probe, id: id) { _, _, _ in
            calls.append("second")
            return []
        }], placement: placement)
        main.io(.probe).activation.activate(with: 2)
        XCTAssertEqual(calls, ["first", "second"])
        XCTAssertEqual(main.portFlows.identifiers.count, original.count + 1)
        engine = nil
        XCTAssertEqual(main.portFlows.identifiers, original)
        main.io(.probe).activation.activate(with: 3)
        XCTAssertEqual(other, ["1", "2", "3"])
    }
}

final class PortTypeSafetyTests: XCTestCase {
    func testActivationAndCommandReachDistinctOutputAndActionChannels() {
        let producer = BoardProducer()
        producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        let io = main.io(.probe)
        var outputs = [String]()
        var actions = [ProbeAction]()
        io.flow.handle { outputs.append($0) }
        io.actionFlow.handle { actions.append($0) }
        io.activation.activate(with: 42)
        io.interaction.send(command: true)
        XCTAssertEqual(outputs, ["42"])
        XCTAssertEqual(actions, [.received(true)])
    }

    func testLegacyPayloadCannotReachTypedBoardWithWrongType() {
        let producer = BoardProducer()
        producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var outputs = [String]()
        main.io(.probe).flow.handle { outputs.append($0) }
        main.activateBoard(identifier: "test.port.probe", withOption: "wrong")
        main.io(.probe).activation.activate(with: 8)
        let board = main.installedBoard(for: .probe)
        board?.sendToMotherboard(data: 42)
        main.interaction("test.port.probe").send(command: "wrong")
        XCTAssertEqual(outputs, ["8"])
    }

    func testLegacyBoardWithIncompatibleOutputCannotReceiveTypedInput() {
        let producer = BoardProducer()
        producer.registerBoard("test.port.probe") { RecordingBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var outputs = [String]()
        main.matchedFlow("test.port.probe", with: String.self).handle { outputs.append($0) }
        let wrong = BoardPort<DifferentIO>("test.port.probe")
        main.io(wrong).activation.activate(with: 42)
        XCTAssertTrue(outputs.isEmpty)
        main.io(.probe).activation.activate(with: 9)
        XCTAssertTrue(outputs.isEmpty)
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testSameIDWithDifferentOutputIsRejectedBeforeActivation() {
        let producer = BoardProducer()
        producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var outputs = [String]()
        main.io(.probe).flow.handle { outputs.append($0) }
        let wrong = BoardPort<DifferentIO>("test.port.probe")
        main.io(wrong).flow.handle { _ in XCTFail("Không được chuyển output sang port sai kiểu") }
        main.io(wrong).activation.activate(with: 7)
        main.io(.probe).activation.activate(with: 8)
        XCTAssertEqual(outputs, ["8"])
    }

    func testOptionalNilAndRepeatedSourceInCombinedFlows() {
        let port = BoardPort<OptionalIO>("optional")
        let board = port.makeBoard { OptionalBoard(identifier: $0) }
        let main = Motherboard(boards: [board])
        var values = [String?]()
        main.io(port).flow.handle { values.append($0) }
        let s = port.outputSpecification
        var batches = [Int]()
        main.registerCombinedFlow(s, s) { a, b in
            XCTAssertNil(a)
            XCTAssertNil(b)
            batches.append(2)
        }
        main.registerCombinedFlow(s, s, s) { _, _, _ in batches.append(3) }
        main.registerCombinedFlow(s, s, s, s) { _, _, _, _ in batches.append(4) }
        main.registerCombinedFlow(s, s, s, s, s) { _, _, _, _, _ in batches.append(5) }
        main.io(port).activation.activate(with: nil)
        XCTAssertEqual(values, [nil])
        XCTAssertEqual(batches, [2, 3, 4, 5])
    }

    func testDeferredActivationCannotSurviveReinstallationOfSameObject() {
        let gate = BoardPort<EchoIO>("gate")
        let target = BoardPort<EchoIO>("target")
        let check = gate.makeBoard { IntEcho(identifier: $0) }
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        let main = Motherboard(boards: [check, board])
        board.gate = main.io(gate).activation.barrier(scope: .mainboard, with: 42)
        var values = [Int]()
        main.io(target).flow.handle { values.append($0) }
        main.io(target).activation.activate(with: 7)
        main.removeBoard(for: target)
        main.addBoard(board)
        check.complete()
        XCTAssertTrue(values.isEmpty)
        board.gate = nil
        main.io(target).activation.activate(with: 8)
        XCTAssertEqual(values, [8])
    }

    func testOptionalLayersCannotHideErasedChannels() {
        XCTAssertTrue(isErasedChannel(Any??.self))
        XCTAssertTrue(isErasedChannel(AnyObject???.self))
        XCTAssertFalse(isErasedChannel(String??.self))
        XCTAssertFalse(isErasedChannel(Never.self))
        XCTAssertFalse(isErasedChannel(Void.self))
    }
}

final class PortRegistryTests: XCTestCase {
    func testTypedActivationRejectsLegacyRegistration() {
        let producer = BoardProducer()
        producer.registerBoard("test.port.probe") { RecordingBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var output: String?
        main.matchedFlow("test.port.probe", with: String.self).handle { output = $0 }
        main.io(.probe).activation.activate(with: 7)
        XCTAssertNil(output)
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testLegacyActivationRejectsTypedRegistration() {
        let producer = BoardProducer()
        producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        let legacy = MainboardGenericDestination<Int, String, Bool, ProbeAction>(
            destinationID: "test.port.probe", mainboard: main
        )
        var output: String?
        legacy.flow.handle { output = $0 }
        legacy.activation(with: Int.self).activate(with: 9)
        XCTAssertNil(output)
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testRawReplacementCannotDowngradeTypedRegistration() {
        let producers: [any BoardDynamicProducer] = [BoardProducer(), BoardContainer()]
        for producer in producers {
            producer.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
            producer.registerBoard("test.port.probe", replacingExisting: true) { RecordingBoard(identifier: $0) }
            XCTAssertTrue(producer.produceBoard(for: .probe) is ProbeBoard)
        }
    }

    func testRejectsForeignIdentityAndDoesNotCacheInvalidBoard() {
        let other = ProbeBoard(identifier: BoardPort<ProbeIO>("other").id)
        let producer = SwitchingProducer(other)
        let main = Motherboard(boardProducer: producer)
        main.io(.probe).activation.activate(with: 1)
        XCTAssertNil(other.delegate)
        XCTAssertTrue(main.boards.isEmpty)
        producer.result = RecordingBoard(identifier: "test.port.probe")
        main.io(.probe).activation.activate(with: 2)
        XCTAssertTrue(main.boards.isEmpty)
        producer.result = ProbeBoard(identifier: BoardPort.probe.id)
        var values = [String]()
        main.io(.probe).flow.handle { values.append($0) }
        main.io(.probe).activation.activate(with: 3)
        XCTAssertEqual(values, ["3"])
    }

    func testRawRemovalAndAliasCannotReplaceContract() {
        let entry = BoardRegistration(port: .probe) { ProbeBoard(identifier: $0) }
        let raw = BoardRegistration(BoardID(entry.identifier.rawValue)) { _ in nil }
        let producer = BoardProducer(registrations: [entry])
        XCTAssertFalse(producer.remove(registration: raw))
        let incompatible = BoardRegistration(port: BoardPort<EchoIO>("other")) { id in
            IntEcho(identifier: id)
        }
        XCTAssertNil(entry.constructor(incompatible.identifier))
        XCTAssertTrue(producer.produceBoard(for: .probe) is ProbeBoard)
        XCTAssertTrue(producer.remove(registration: entry))
    }

    func testStolenIdentifierCannotAuthorizeReplacementOrRemoval() {
        let entry = BoardRegistration(port: .probe) { ProbeBoard(identifier: $0) }
        let producer = BoardProducer(registrations: [entry])
        let forged = BoardRegistration(entry.identifier) { RecordingBoard(identifier: $0) }
        XCTAssertFalse(producer.remove(registration: forged))
        for registry: any BoardDynamicProducer in [producer, BoardContainer()] {
            registry.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
            registry.registerBoard(entry.identifier, replacingExisting: true) { RecordingBoard(identifier: $0) }
            XCTAssertTrue(registry.produceBoard(for: .probe) is ProbeBoard)
        }
    }

    func testTypedRegistrationWinsAgainstRawRegardlessOfOrder() {
        let raw = BoardRegistration("test.port.probe") { RecordingBoard(identifier: $0) }
        let typed = BoardRegistration(port: .probe) { ProbeBoard(identifier: $0) }
        for entries in [[raw, typed], [typed, raw]] {
            let producer = BoardProducer(registrations: entries)
            XCTAssertTrue(producer.produceBoard(for: .probe) is ProbeBoard)
        }
        for registry: any BoardDynamicProducer in [BoardProducer(), BoardContainer()] {
            registry.registerBoard(raw.identifier) { RecordingBoard(identifier: $0) }
            registry.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
            XCTAssertTrue(registry.produceBoard(for: .probe) is ProbeBoard)
        }
    }

    func testForeignOwnerIsNeverReassigned() {
        let board = ProbeBoard(identifier: BoardPort.probe.id)
        let owner = Motherboard(boards: [board])
        let other = Motherboard(boardProducer: SwitchingProducer(board))
        other.io(.probe).activation.activate(with: 5)
        XCTAssertTrue(other.boards.isEmpty)
        XCTAssertTrue(board.delegate === owner)
    }

    func testSamePayloadDifferentServiceCannotResolveEvenFromCache() {
        let other = BoardPort<IdenticalIO>("test.port.probe")
        for registry: any BoardDynamicProducer in [BoardProducer(), BoardContainer()] {
            registry.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
            let main = Motherboard(boardProducer: registry)
            main.io(other).activation.activate(with: 1)
            XCTAssertTrue(main.boards.isEmpty)
            main.io(.probe).activation.activate(with: 2)
            XCTAssertNil(main.installedBoard(for: other)?.identifier)
            XCTAssertNil(main.getBoard(identifier: "test.port.probe"))
            main.removeBoard(withIdentifier: "test.port.probe")
            main.removeBoard(for: other)
            XCTAssertEqual(main.installedBoard(for: .probe)?.identifier, "test.port.probe")
        }
    }

    func testPreinstalledRegistrationCannotRebindAnInstance() throws {
        let board = BoardPort.probe.makeBoard { ProbeBoard(identifier: $0) }
        let entry = try XCTUnwrap(board.asBoardRegistrations().first)
        XCTAssertTrue(entry.make(for: .probe) === board)
        XCTAssertNil(entry.make(from: .probe, to: BoardPort<ProbeIO>("other"))?.identifier)
    }

    func testReentrantFactoryPrefersTheFirstInstalledInstance() {
        let producer = BoardProducer()
        let main = Motherboard(boardProducer: producer)
        let initial = BoardPort.probe.makeBoard { ProbeBoard(identifier: $0) }
        producer.registerBoard(port: .probe) { [weak main] id in
            main?.addBoard(initial)
            return ProbeBoard(identifier: id)
        }
        XCTAssertTrue(main.getOrProduceBoard(for: .probe) === initial)
        XCTAssertEqual(main.boards.count, 1)
    }

    func testRawFactoryCannotShadowInstalledPortOrRunAfterRejectedInstallation() {
        let port = BoardPort<EchoIO>("occupied")
        let producer = BoardProducer()
        let main = Motherboard(boardProducer: producer)
        let installed = port.makeBoard { IntEcho(identifier: $0) }
        main.addBoard(installed)
        var calls = 0
        let raw = RecordingBoard(identifier: "occupied")
        producer.registerBoard("occupied") { _ in
            calls += 1
            return raw
        }
        main.activation("occupied", with: Int.self).activate(with: 3)
        XCTAssertEqual(calls, 0)
        XCTAssertEqual(raw.activationCount, 0)
        XCTAssertTrue(main.installedBoard(for: port) === installed)
    }

    func testReentrantRawFactoryCannotActivateDetachedCandidate() {
        let port = BoardPort<EchoIO>("overlap")
        let producer = BoardProducer()
        let main = Motherboard(boardProducer: producer)
        let raw = RecordingBoard(identifier: "overlap")
        producer.registerBoard("overlap") { [weak main] _ in
            main?.addBoard(port.makeBoard { IntEcho(identifier: $0) })
            return raw
        }
        main.activation("overlap", with: Int.self).activate(with: 1)
        XCTAssertEqual(raw.activationCount, 0)
        XCTAssertNil(raw.delegate)
        XCTAssertEqual(main.boards.count, 1)
    }

    func testTypedLookupRejectsAddressChangedAfterInstallation() {
        let a = BoardPort<EchoIO>("a")
        let b = BoardPort<EchoIO>("b")
        let source = a.makeBoard(MutableRouteBoard.init)
        let main = Motherboard(boards: [source])
        source.identifier = b.id
        XCTAssertNil(main.installedBoard(for: b)?.identifier)
        XCTAssertNil(main.getOrProduceBoard(for: b)?.identifier)
    }

    func testAliasCannotClaimAddressOfRegisteredTypedService() {
        let port = BoardPort<EchoIO>("owned")
        for producer: any BoardDynamicProducer in [BoardProducer(), BoardContainer()] {
            producer.registerBoard(port: port) { IntEcho(identifier: $0) }
            producer.registerBoard("legacy") { RecordingBoard(identifier: $0) }
            XCTAssertNil(producer.matchBoard(withIdentifier: "legacy", to: "owned"))
            XCTAssertTrue(producer.matchBoard(withIdentifier: "legacy", to: "free") is RecordingBoard)
        }
    }

    func testLegacyPluginCannotSuppressNominalRegistration() {
        let legacy = RecordingBoard(identifier: "test.port.probe")
        let typed = TypedModuleBuilderPlugin(port: .probe) { id, _, _ in ProbeBoard(identifier: id) }
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: SingleBoardPlugin(board: legacy))
            .install(plugin: typed)
            .instantiate()
        launcher.activateNow { main in
            main.io(.probe).activation.activate(with: 1)
            XCTAssertTrue(main.installedBoard(for: .probe) is ProbeBoard)
        }
    }
}

final class PortDeliveryTests: XCTestCase {
    func testActionDoesNotCrossPortsWithSameActionType() {
        let producer = BoardProducer()
        let other = BoardPort<ProbeIO>("other")
        producer.registerBoard(port: other) { ProbeBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var actions = [ProbeAction]()
        main.io(.probe).actionFlow.handle { actions.append($0) }
        main.io(other).activation.activate(with: 4)
        main.io(other).interaction.send(command: true)
        XCTAssertTrue(actions.isEmpty)
    }

    func testDeliveryIsSingleUseAndChecksSourceChannelAndRecipient() {
        let first = ProbeBoard(identifier: "first")
        let second = ProbeBoard(identifier: "second")
        let main = Motherboard()
        let message = BoardDelivery(value: nil, recipient: main, channel: .output, source: first)
        let copy = message
        XCTAssertNil(message.take(main, .activation) as Any?)
        XCTAssertNil(message.take(main, .output, from: second) as Any?)
        XCTAssertNil(message.take(second, .output, from: first) as Any?)
        guard case .some(.none) = message.take(main, .output, from: first) else {
            return XCTFail("Mất payload nil hợp lệ")
        }
        XCTAssertNil(copy.take(main, .output, from: first) as Any?)
    }

    func testCapturedDeliveryCannotBeReplayedOnDifferentBoard() throws {
        let capture = PackageCapture(identifier: "capture")
        let main = Motherboard(boards: [capture])
        main.activateBoard(identifier: capture.identifier, withOption: 7)
        let destination = SyncEmittingBoard<Int>(identifier: "destination")
        destination.receiveActivation(try XCTUnwrap(capture.captured))
        XCTAssertTrue(destination.activatedValues.isEmpty)
    }

    func testVoidSignalAndDistinctChannelsIncludingReset() {
        let port = BoardPort<EventIO>("event")
        let board = port.makeBoard { EventBoard(identifier: $0) }
        let main = Motherboard(boards: [board])
        let io = PortDestination(port: port, mainboard: main)
        var outputs = [ProbeAction]()
        var actions = [ProbeAction]()
        var completions = [Bool]()
        main.registerGeneralFlow { (_: ProbeAction) in XCTFail("Typed event leaked") }
        io.flow.handle { outputs.append($0) }
        io.actionFlow.handle { actions.append($0) }
        io.completion.handle { completions.append($0) }
        io.activation.activate()
        io.interaction.send()
        XCTAssertEqual(board.commands, 1)
        XCTAssertEqual(outputs, [.received(false)])
        XCTAssertEqual(actions, [.received(true)])
        io.completer.complete(false)
        XCTAssertEqual(completions, [false])
        XCTAssertTrue(main.boards.isEmpty)
        main.addBoard(board)
        main.resetFlows()
        io.activation.activate()
        XCTAssertEqual(outputs.count, 1)
    }

    func testChangingCustomBoardAddressDoesNotRedirectOutputOrCompletion() {
        let a = BoardPort<EchoIO>("a")
        let b = BoardPort<EchoIO>("b")
        let source = a.makeBoard(MutableRouteBoard.init)
        let victim = b.makeBoard { IntEcho(identifier: $0) }
        let main = Motherboard(boards: [victim, source])
        var received = [Int]()
        main.io(b).flow.handle { received.append($0) }
        source.identifier = b.id
        main.addBoard(RecordingBoard(identifier: "unrelated"))
        source.sendOutput(3)
        source.complete()
        XCTAssertTrue(received.isEmpty)
        XCTAssertTrue(victim.delegate === main)
        XCTAssertTrue(main.boards.contains { $0 === victim })
    }

    func testInputDeliveryCannotBeConsumedAsOutput() {
        let owner = Motherboard()
        let source = RecordingBoard(identifier: "sender")
        let message = BoardDelivery(value: 12, recipient: owner, channel: .activation)
        owner.receiveOutput(from: source, delivery: message)
        XCTAssertEqual(message.take(owner, .activation) as? Int, 12)
    }

    func testStaleInputDeliveryCannotCrossInstallationBoundary() {
        let board = BoardPort.probe.makeBoard { ProbeBoard(identifier: $0) }
        let main = Motherboard(boards: [board])
        let pending = BoardDelivery(value: 3, recipient: board, channel: .activation)
        var values = [String]()
        main.io(.probe).flow.handle { values.append($0) }
        main.removeBoard(for: .probe)
        main.addBoard(board)
        board.receiveActivation(pending)
        XCTAssertTrue(values.isEmpty)
        main.io(.probe).activation.activate(with: 4)
        XCTAssertEqual(values, ["4"])
    }

    func testSharedFlowStoreCannotLeakObserversWhenOwnerIsReleased() throws {
        let store = PortFlowStore()
        var first: Motherboard? = Motherboard()
        var values = [Int]()
        store.add(owner: try XCTUnwrap(first), channel: .output, id: BoardPort.probe.id) { _ in values.append(1) }
        first = nil
        let second = Motherboard()
        store.add(owner: second, channel: .output, id: BoardPort.probe.id) { _ in values.append(2) }
        XCTAssertEqual(store.identifiers.count, 1)
    }
}

final class PortBarrierTests: XCTestCase {
    func testTypedBarrierWaitsAndRejectsStaleActivation() {
        let gate = BoardPort<EchoIO>("gate")
        let target = BoardPort<EchoIO>("target")
        let gateBoard = gate.makeBoard { IntEcho(identifier: $0) }
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        let main = Motherboard(boards: [gateBoard, board])
        board.gate = main.io(gate).activation.barrier(scope: .mainboard, with: 4)
        var received = [Int]()
        main.io(target).flow.handle { received.append($0) }
        main.io(target).activation.activate(with: 7)
        XCTAssertEqual(received, [])
        gateBoard.complete()
        XCTAssertEqual(received, [7])
        main.addBoard(gateBoard)
        main.io(target).activation.activate(with: 8)
        main.removeBoard(for: target)
        gateBoard.complete()
        XCTAssertEqual(received, [7])
    }

    func testTypedGatewayChecksInputAndReleasesPendingActivation() {
        let port = BoardPort<EchoIO>("gated")
        var events = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: port) { id, _, _ in IntEcho(identifier: id) })
            .install(gatewayBarrier: .register(for: port) { barrier, input in
                events.append(input)
                barrier.complete(true)
            })
            .instantiate { _ in }
        launcher.activateNow { main in
            main.io(port).flow.handle { events.append($0 * 2) }
            main.io(port).activation.activate(with: 5)
        }
        XCTAssertEqual(events, [5, 10])
    }

    func testStolenIDCannotTurnLegacyBarrierIntoTypedRoute() {
        let port = BoardPort<EchoIO>("barrier")
        let board = port.makeBoard { IntEcho(identifier: $0) }
        let main = Motherboard(boards: [board])
        let barrier = main.activation(board.identifier, with: Int.self).barrier(with: 1)
        XCTAssertNil(barrier.identifier.contract)
        XCTAssertTrue(main.io(port).activation.barrier(with: 1).identifier.accepts(board.identifier))
        XCTAssertNil(main.getOrProduceBoard(identifier: board.identifier))
    }

    func testUniqueBarriersCompareInputValuesEvenWhenHashesMatch() {
        let main = Motherboard()
        let activation = main.io(BoardPort<CollidingIO>("check")).activation
        let first = activation.uniqueBarrier(with: .init(value: 1))
        let same = activation.uniqueBarrier(with: .init(value: 1))
        let second = activation.uniqueBarrier(with: .init(value: 2))
        XCTAssertEqual(first.barrierIdentifier, same.barrierIdentifier)
        XCTAssertNotEqual(first.barrierIdentifier, second.barrierIdentifier)
        XCTAssertFalse(ActivationBarrierFactory.makeBarrierBoard(first) === ActivationBarrierFactory.makeBarrierBoard(second))
    }

    func testLegacyGatewayCannotInspectTypedPayload() {
        let port = BoardPort<EchoIO>("protected")
        let producer = BoardProducer()
        producer.registerBoard(port: port) { IntEcho(identifier: $0) }
        let raw = RecordingBoard(identifier: port.id.gateway)
        producer.registerGatewayBoard("protected") { _ in raw }
        let main = Motherboard(boardProducer: producer)
        main.io(port).activation.activate(with: 123)
        XCTAssertEqual(raw.activationCount, 1)
        let request = raw.activatedOptions.first.flatMap { $0 as? BoardInputModel }
        XCTAssertNil(request?.option)
        XCTAssertNil(request?.identifier.contract)
    }

    func testSeparateBarrierInputsRequireSeparateDecisions() {
        let gate = BoardPort<EchoIO>("check")
        let target = BoardPort<EchoIO>("target")
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        let producer = BoardProducer()
        var gates = [PrivateGate]()
        producer.registerBoard(port: gate) { id in
            let instance = PrivateGate(identifier: id)
            gates.append(instance)
            return instance
        }
        let main = Motherboard(boardProducer: producer, boards: [board])
        var received = [Int]()
        main.io(target).flow.handle { received.append($0) }
        for input in [1, 2] {
            board.gate = main.io(gate).activation.uniqueBarrier(scope: .mainboard, with: input)
            main.io(target).activation.activate(with: input)
        }
        XCTAssertEqual(gates.first?.values, [1])
        gates.first?.complete(true)
        XCTAssertEqual(received, [1])
        XCTAssertEqual(gates.count, 2)
        XCTAssertEqual(gates.last?.values, [2])
        gates.last?.complete(false)
        XCTAssertEqual(received, [1])
    }

    func testInvalidGatewayProducerDoesNotInstallForeignBoard() {
        let producer = BoardProducer()
        let port = BoardPort<EchoIO>("service")
        let foreign = RecordingBoard(identifier: port.id.gateway)
        let owner = Motherboard(boards: [foreign])
        producer.registerGatewayBoard("service") { _ in foreign }
        producer.registerBoard(port: port) { IntEcho(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        var output = [Int]()
        main.io(port).flow.handle { output.append($0) }
        main.io(port).activation.activate(with: 1)
        XCTAssertTrue(output.isEmpty)
        XCTAssertTrue(foreign.delegate === owner)
        XCTAssertFalse(main.boards.contains { $0 === foreign })
    }

    func testApplicationBarrierDoesNotRetainUniqueInputAfterLastUse() {
        weak var released: NSObject?
        autoreleasepool {
            let value = NSObject()
            released = value
            let check = ActivationBarrier(identifier: .random(), scope: .application, option: .unique(value))
            _ = ActivationBarrierFactory.makeBarrierBoard(check)
        }
        XCTAssertNil(released)
    }

    func testTypedGatewayMustDecideEachInputIndependently() {
        let port = BoardPort<EchoIO>("gateway.per.request")
        var gates = [any GatewayBarrierBoard]()
        var inputs = [Int]()
        var values = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: port) { id, _, _ in IntEcho(identifier: id) })
            .install(gatewayBarrier: .register(for: port) { gate, input in
                gates.append(gate)
                inputs.append(input)
            })
            .instantiate()
        launcher.activateNow { main in
            main.io(port).flow.handle { values.append($0) }
            main.io(port).activation.activate(with: 1)
            main.io(port).activation.activate(with: 2)
            XCTAssertEqual(inputs, [1])
            gates.first?.complete(true)
            XCTAssertEqual(inputs, [1, 2])
            XCTAssertEqual(values, [1])
            gates.last?.complete(false)
            XCTAssertEqual(values, [1])
        }
    }

    func testReplacedGateCannotReleaseAnEarlierRequest() {
        let target = BoardPort<EchoIO>("guarded")
        let check = BoardPort<EchoIO>("permission")
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        let original = check.makeBoard { PrivateGate(identifier: $0) }
        let main = Motherboard(boards: [board, original])
        board.gate = main.io(check).activation.barrier(scope: .mainboard, with: 42)
        var received = [Int]()
        main.io(target).flow.handle { received.append($0) }
        main.io(target).activation.activate(with: 7)
        main.removeBoard(for: check)
        let replacement = check.makeBoard { PrivateGate(identifier: $0) }
        main.addBoard(replacement)
        replacement.complete()
        XCTAssertTrue(received.isEmpty)
        main.addBoard(replacement)
        main.io(target).activation.activate(with: 8)
        replacement.complete()
        XCTAssertEqual(received, [8])
    }
}

extension PortRegistryTests {
    func testConditionalRegistrationsSelectOnlyEnabledPortsAndBuildOnDemand() {
        let fallback = BoardPort<ProbeIO>("fallback")
        let peers = [BoardPort<ProbeIO>("east"), BoardPort<ProbeIO>("west")]
        var builds = [BoardID]()
        func registration(_ port: BoardPort<ProbeIO>) -> BoardRegistration {
            BoardRegistration(port: port) { id in
                builds.append(id)
                return ProbeBoard(identifier: id)
            }
        }

        for enabled in [false, true] {
            builds.removeAll()
            let main = Motherboard { _ in
                if enabled {
                    registration(.probe)
                } else {
                    registration(fallback)
                }
                if enabled {
                    for port in peers {
                        registration(port)
                    }
                }
            }

            XCTAssertTrue(builds.isEmpty)
            XCTAssertNil(main.getOrProduceBoard(for: enabled ? fallback : .probe))
            let selected: BoardPort<ProbeIO> = enabled ? .probe : fallback
            main.io(selected).activation.activate(with: 1)
            main.io(selected).activation.activate(with: 2)
            XCTAssertEqual(builds.count, 1)
            for peer in peers {
                XCTAssertEqual(main.getOrProduceBoard(for: peer) is ProbeBoard, enabled)
            }
            XCTAssertEqual(builds, enabled ? ["test.port.probe", "east", "west"] : ["fallback"])
        }
    }
}

extension PortDeliveryTests {
    private final class CompletionObserver {
        var results = [Bool]()
    }

    func testCompletionTargetsReceiveEachInstallationOnceAndAreHeldWeakly() throws {
        let main = Motherboard { _ in
            BoardRegistration(port: .probe) { ProbeBoard(identifier: $0) }
        }
        let destination = PortDestination(port: .probe, mainboard: main)
        var observer: CompletionObserver? = CompletionObserver()
        weak let lifetime = observer
        var calls = 0
        destination.completion.addTarget(try XCTUnwrap(observer)) { target, result in
            target.results.append(result)
            calls += 1
        }
        var allResults = [Bool]()
        destination.completion.handle { allResults.append($0) }

        destination.completer.complete()
        XCTAssertNil(main.installedBoard(for: .probe))
        destination.activation.activate(with: 1)
        destination.completer.complete(false)
        destination.completer.complete(true)
        XCTAssertEqual(observer?.results, [false])

        destination.activation.activate(with: 2)
        destination.completer.complete()
        XCTAssertEqual(observer?.results, [false, true])

        observer = nil
        XCTAssertNil(lifetime)
        destination.activation.activate(with: 3)
        destination.completer.complete(false)
        XCTAssertEqual(calls, 2)
        XCTAssertEqual(allResults, [false, true, false])
    }
}

extension PortRegistryTests {
    func testAliasChecksTheLocalDestinationBeforeInvokingAnExternalFactory() {
        let alias = BoardPort<ProbeIO>("alias")
        let conflict = BoardPort<DifferentIO>("alias")
        for local in [false, true] {
            let external = BoardProducer()
            let container = BoardContainer(externalProducer: external)
            let source: any BoardDynamicProducer = local ? container : external
            var requests = [BoardID]()
            source.registerBoard(port: .probe) { id in
                requests.append(id)
                return ProbeBoard(identifier: id)
            }

            let board = container.matchBoard(from: .probe, to: alias)
            XCTAssertEqual(board?.identifier, "alias")
            XCTAssertEqual(requests, ["alias"])

            container.registerBoard(port: conflict) { id in
                DifferentProbeBoard(identifier: id)
            }
            XCTAssertNil(container.matchBoard(from: .probe, to: alias))
            XCTAssertEqual(requests, ["alias"])
            XCTAssertTrue(container.produceBoard(for: conflict) is DifferentProbeBoard)
        }
    }

    private final class DifferentProbeBoard: Board, TypedBoard {
        typealias IO = DifferentIO
        func activate(with input: Int) { sendOutput(input > 0) }
        func handle(command: Bool) { broadcastAction(.received(command)) }
    }

    func testGatewayResolutionPrefersSpecificThenWildcardThenExternalFactory() {
        let external = BoardProducer()
        external.registerGatewayBoard(.wildcard) { RecordingBoard(identifier: $0) }
        for producer: any BoardDynamicProducer in [
            BoardContainer(externalProducer: external),
            BoardProducer(externalProducer: external)
        ] {
            var calls = [String]()
            XCTAssertTrue(producer.produceGatewayBoard(identifier: "order") is RecordingBoard)
            producer.registerGatewayBoard(.wildcard) { id in
                calls.append("wildcard")
                return RecordingBoard(identifier: id)
            }
            producer.registerGatewayBoard("order") { id in
                calls.append("order")
                return RecordingBoard(identifier: id)
            }
            for id: BoardID in [.wildcard, "order"] {
                producer.registerGatewayBoard(id) { id in
                    XCTFail("Duplicate gateway replaced the original factory")
                    return RecordingBoard(identifier: id)
                }
            }

            let order: BoardID = "order"
            let cart: BoardID = "cart"
            XCTAssertEqual(producer.produceGatewayBoard(identifier: order)?.identifier, order.gateway)
            XCTAssertEqual(producer.produceGatewayBoard(identifier: cart)?.identifier, cart.gateway)
            XCTAssertEqual(calls, ["order", "wildcard"])
        }
    }
}

// Producer dùng đúng IO nhưng có thể phân giải nhầm địa chỉ trong cùng hợp đồng.
private final class RedirectingProducer: ActivatableBoardProducer {
    let registry = BoardProducer()
    var redirects = true

    func produceBoard<IO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        registry.produceBoard(for: redirects ? BoardPort<IO>("other") : port)
    }

    func matchBoard<IO>(from source: BoardPort<IO>, to destination: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        registry.matchBoard(from: source, to: redirects ? source : destination)
    }

    func produceBoard(identifier: BoardID) -> (any ActivatableBoard)? {
        registry.produceBoard(identifier: identifier)
    }
}

extension PortRegistryTests {
    func testNestedRegistriesRejectMisdirectedLookupAndAliasThenRetryTheRequestedRoute() {
        let external = RedirectingProducer()
        let alias = BoardPort<ProbeIO>("alias")
        let other = BoardPort<ProbeIO>("other")
        external.registry.registerBoard(port: .probe) { ProbeBoard(identifier: $0) }
        external.registry.registerBoard(port: other) { ProbeBoard(identifier: $0) }

        for registry: any BoardDynamicProducer in [
            BoardProducer(externalProducer: external), BoardContainer(externalProducer: external)
        ] {
            external.redirects = true
            XCTAssertEqual(external.produceBoard(for: .probe)?.identifier, "other")
            XCTAssertEqual(external.matchBoard(from: .probe, to: alias)?.identifier, "test.port.probe")
            XCTAssertNil(registry.produceBoard(for: .probe))
            XCTAssertNil(registry.matchBoard(from: .probe, to: alias))

            external.redirects = false
            XCTAssertEqual(registry.produceBoard(for: .probe)?.identifier, "test.port.probe")
            XCTAssertEqual(registry.matchBoard(from: .probe, to: alias)?.identifier, "alias")
        }
    }

    func testLocalContractConflictDoesNotFallBackToAnExternalFactory() {
        let external = BoardProducer()
        var builds = 0
        external.registerBoard(port: .probe) { id in
            builds += 1
            return ProbeBoard(identifier: id)
        }
        let conflict = BoardPort<EchoIO>("test.port.probe")
        for registry: any BoardDynamicProducer in [
            BoardProducer(externalProducer: external), BoardContainer(externalProducer: external)
        ] {
            XCTAssertTrue(registry.registerBoard(port: conflict) { IntEcho(identifier: $0) })
            XCTAssertNil(registry.produceBoard(for: .probe))
            XCTAssertNil(registry.matchBoard(from: .probe, to: BoardPort<ProbeIO>("alias")))
            XCTAssertTrue(registry.produceBoard(for: conflict) is IntEcho)
            XCTAssertEqual(builds, 0)
        }
        XCTAssertTrue(external.produceBoard(for: .probe) is ProbeBoard)
        XCTAssertEqual(builds, 1)
    }
}

extension PortBarrierTests {
    func testReentrantGatewayRequestWaitsBehindEarlierInputAndRequiresItsOwnDecision() {
        let port = BoardPort<EchoIO>("gateway.reentrant")
        var gates = [any GatewayBarrierBoard]()
        var inputs = [Int]()
        var outputs = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: port) { id, _, _ in IntEcho(identifier: id) })
            .install(gatewayBarrier: .register(for: port) { gate, input in
                gates.append(gate)
                inputs.append(input)
            }).instantiate()

        launcher.activateNow { main in
            let activation = main.io(port).activation
            main.io(port).flow.handle { value in
                outputs.append(value)
                if value == 1 {
                    activation.activate(with: 3)
                    XCTAssertEqual(inputs, [1])
                }
            }
            activation.activate(with: 1)
            activation.activate(with: 2)
            gates.first?.complete(true)
            XCTAssertEqual(inputs, [1, 2])
            XCTAssertEqual(outputs, [1])

            gates.last?.complete(false)
            XCTAssertEqual(inputs, [1, 2, 3])
            XCTAssertEqual(outputs, [1])
            gates.last?.complete(true)
            XCTAssertEqual(outputs, [1, 3])
        }
    }

    func testClearingActiveBoardsCancelsQueuedInputAndIsolatesLateGatewayCompletion() {
        let port = BoardPort<EchoIO>("gateway.clear")
        var gates = [any GatewayBarrierBoard]()
        var inputs = [Int]()
        var outputs = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: port) { id, _, _ in IntEcho(identifier: id) })
            .install(gatewayBarrier: .register(for: port) { gate, input in
                gates.append(gate)
                inputs.append(input)
            }).instantiate()

        launcher.activateNow { main in
            let activation = main.io(port).activation
            main.io(port).flow.handle { outputs.append($0) }
            activation.activate(with: 1)
            activation.activate(with: 2)
            let old = main.installedBoard(for: port)
            XCTAssertEqual(inputs, [1])

            main.clearActiveBoards()
            XCTAssertTrue(main.boards.isEmpty)
            XCTAssertNil(old?.delegate)
            activation.activate(with: 3)
            XCTAssertFalse(main.installedBoard(for: port) === old)
            XCTAssertEqual(inputs, [1, 3])

            gates.first?.complete(true)
            XCTAssertTrue(outputs.isEmpty)
            gates.last?.complete(true)
            XCTAssertEqual(outputs, [3])
            XCTAssertEqual(inputs, [1, 3])
        }
    }
}

extension PortBarrierTests {
    private func checkAfterDenial(throughTarget: Bool, expected: [Int]) {
        let target = BoardPort<EchoIO>("review.target")
        let check = BoardPort<EchoIO>("review.check")
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        var inputs = [Int]()
        var outputs = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: check) { id, _, _ in PrivateGate(identifier: id) })
            .install(gatewayBarrier: .register(for: check) { gate, input in
                inputs.append(input)
                gate.complete(input == 2)
            }).instantiate()
        launcher.activateNow { main in
            main.addBoard(board)
            main.io(target).flow.handle { outputs.append($0) }
            board.gate = main.io(check).activation.uniqueBarrier(scope: .mainboard, with: 1)
            main.io(target).activation.activate(with: 1)
            XCTAssertEqual(inputs, [1])
            XCTAssertTrue(outputs.isEmpty)

            if throughTarget {
                board.gate = main.io(check).activation.uniqueBarrier(scope: .mainboard, with: 2)
                main.io(target).activation.activate(with: 2)
            } else {
                main.io(check).activation.activate(with: 2)
            }
            XCTAssertEqual(inputs, [1, 2])
            let checking = main.installedBoard(for: check) as? PrivateGate
            XCTAssertEqual(checking?.values, [2])
            if checking?.values == [2] { checking?.complete(true) }
            XCTAssertEqual(outputs, expected)
        }
    }

    func testGatewayDenialDoesNotBlockNextCheck() {
        checkAfterDenial(throughTarget: true, expected: [2])
    }

    func testIndependentCheckCannotReleaseDeniedInput() {
        checkAfterDenial(throughTarget: false, expected: [])
    }

    func testLateGatewayDenialAfterRemovalDoesNotCancelReplacementCheck() {
        let target = BoardPort<EchoIO>("guarded.target")
        let check = BoardPort<EchoIO>("guarded.check")
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        var decisions = [any GatewayBarrierBoard]()
        var outputs = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: check) { id, _, _ in PrivateGate(identifier: id) })
            .install(gatewayBarrier: .register(for: check) { gate, _ in decisions.append(gate) })
            .instantiate()
        launcher.activateNow { main in
            main.addBoard(board)
            main.io(target).flow.handle { outputs.append($0) }
            for value in [1, 2, 3] {
                board.gate = main.io(check).activation.uniqueBarrier(scope: .mainboard, with: value)
                main.io(target).activation.activate(with: value)
            }
            XCTAssertEqual(decisions.count, 1)
            decisions.first?.complete(false)
            XCTAssertEqual(decisions.count, 2)
            main.removeBoard(for: check)
            decisions.last?.complete(false)
            XCTAssertEqual(decisions.count, 3)
            decisions.last?.complete(true)
            let checking = main.installedBoard(for: check) as? PrivateGate
            XCTAssertEqual(checking?.values, [3])
            checking?.complete(true)
            XCTAssertEqual(outputs, [3])
        }
    }

    func testEarlierCompletionCannotApproveCheckStillWaitingForGateway() {
        let target = BoardPort<EchoIO>("waiting.target")
        let check = BoardPort<EchoIO>("waiting.check")
        let board = target.makeBoard { GatedBoard(identifier: $0) }
        var pending: (any GatewayBarrierBoard)?
        var outputs = [Int]()
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: check) { id, _, _ in PrivateGate(identifier: id) })
            .install(gatewayBarrier: .register(for: check) { gate, input in
                if input == 1 { pending = gate } else { gate.complete(true) }
            }).instantiate()
        launcher.activateNow { main in
            main.addBoard(board)
            main.io(target).flow.handle { outputs.append($0) }
            main.io(check).activation.activate(with: 2)
            let checking = main.installedBoard(for: check) as? PrivateGate
            board.gate = main.io(check).activation.uniqueBarrier(scope: .mainboard, with: 1)
            main.io(target).activation.activate(with: 1)
            XCTAssertNotNil(pending)
            XCTAssertEqual(checking?.values, [2])
            checking?.complete(true)
            pending?.complete(false)
            XCTAssertTrue(outputs.isEmpty)
        }
    }
}

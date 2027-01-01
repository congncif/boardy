//
//  Flow.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 3/18/20.
//

import Foundation

/// Special data type which should be forwarded through all of steps of the flow.
public protocol BoardFlowAction {}

public enum BoardFlowNoneAction: BoardFlowAction {}

public typealias FlowStepID = BoardID

/// Holds the flows that decide what happens after a board emits.
///
/// A flow is a match plus a handler: match this identifier and this output type, then run this.
/// Registering flows is how boards get composed without knowing each other — the flow, not the
/// board, names what comes next.
///
/// ```swift
/// motherboard.matchedFlow(.checkout, with: Receipt.self)
///     .nextToBoard(.receipt)
/// ```
///
/// - Important: register and reset flows on the main thread. Dispatch may happen on any thread,
///   because a board sends output from wherever its work finished.
public protocol FlowManageable: AnyObject {
    var portFlows: PortFlowStore { get }
    var flows: [BoardFlow] { get }

    @discardableResult
    func registerFlow(_ flow: BoardFlow) -> Self

    func resetFlows()

    func removeFlow(by identifier: String)
}

public extension FlowManageable {
    @discardableResult
    func registerFlows(_ flows: [BoardFlow]) -> Self {
        flows.forEach { [unowned self] in
            self.registerFlow($0)
        }
        return self
    }

    /// A General Flow doesn't check identifier of sender, handler will be executed whenever data matches with Output type. This mean it will be applied for all senders in workflow.
    @discardableResult
    func registerGeneralFlow<Output>(uniqueOutputType _: Output.Type = Output.self, nextHandler: @escaping (Output) -> Void) -> Self {
        let generalFlow = BoardActivateFlow(matcher: { _ in true }, nextHandler: { data in
            guard let output = data as? Output else { return }
            nextHandler(output)
        })
        registerFlow(generalFlow)
        return self
    }

    /// A General Flow doesn't check identifier of sender, handler will be executed whenever data matches with Output type. This mean it will be applied for all senders in workflow.
    @discardableResult
    func registerGeneralFlow<Target, Output>(
        target: Target,
        uniqueOutputType _: Output.Type = Output.self,
        nextHandler: @escaping (Target, Output) -> Void
    ) -> Self {
        let box = ObjectBox()
        box.setObject(target)
        let generalFlow = BoardActivateFlow(matcher: { _ in true }, nextHandler: { [box] data in
            guard let output = data as? Output, let target = box.unboxed(Target.self) else { return }
            nextHandler(target, output)
        })
        registerFlow(generalFlow)
        return self
    }

    /// Default flow is a dedicated flow with specified output type. If data matches with Output type, handler will be executed, otherwise the handler will be skipped.
    @discardableResult
    func registerFlow<Output>(
        matchedIdentifiers: [FlowStepID],
        uniqueOutputType _: Output.Type = Output.self,
        nextHandler: @escaping (Output) -> Void
    ) -> Self {
        let generalFlow = BoardActivateFlow(matchedIdentifiers: matchedIdentifiers, dedicatedNextHandler: { (output: Output?) in
            guard let output = output else { return }
            nextHandler(output)
        })
        registerFlow(generalFlow)
        return self
    }

    /// Default flow is a dedicated flow with specified output type. If data matches with Output type, handler will be executed, otherwise the handler will be skipped.
    @discardableResult
    func registerFlow<Target, Output>(
        matchedIdentifiers: [FlowStepID],
        target: Target,
        uniqueOutputType _: Output.Type = Output.self,
        nextHandler: @escaping (Target, Output) -> Void
    ) -> Self {
        let box = ObjectBox()
        box.setObject(target)
        let generalFlow = BoardActivateFlow(matchedIdentifiers: matchedIdentifiers, dedicatedNextHandler: { [box] (output: Output?) in
            guard let output = output, let target = box.unboxed(Target.self) else { return }
            nextHandler(target, output)
        })
        registerFlow(generalFlow)
        return self
    }

    /// Guaranteed Flow ensures data must match with Output type if not handler will fatal in debug and will be skipped in release mode.
    @discardableResult
    func registerGuaranteedFlow<Target, Output>(
        matchedIdentifiers: [FlowStepID],
        target: Target,
        uniqueOutputType _: Output.Type = Output.self,
        handler: @escaping (Target, Output) -> Void
    ) -> Self {
        let box = ObjectBox()
        box.setObject(target)
        let generalFlow = BoardActivateFlow(matchedIdentifiers: matchedIdentifiers, guaranteedNextHandler: { [box] (output: Output) in
            if let target = box.unboxed(Target.self) {
                handler(target, output)
            }
        })
        registerFlow(generalFlow)
        return self
    }

    /// Chain Flow handles step by step of chain of handlers until a handler in chain is executed. Eventually handler is mandatory to register this flow.
    func registerChainFlow<Target>(matchedIdentifiers: [FlowStepID], target: Target) -> ChainBoardFlow<Target> {
        let flow = ChainBoardFlow(manager: self, target: target) {
            matchedIdentifiers.contains(where: $0.matchesRoute)
        }
        return flow
    }

    @discardableResult
    func registerCompletionFlow(
        matchedIdentifiers: [FlowStepID],
        nextHandler: @escaping (_ isDone: Bool) -> Void
    ) -> Self {
        let flow = BoardActivateFlow(matchedIdentifiers: matchedIdentifiers, nextHandler: { data in
            guard let completionAction = data as? CompleteAction else { return }
            nextHandler(completionAction.isDone)
        })
        registerFlow(flow)
        return self
    }
}

public extension FlowManageable where Self: MotherboardType {
    /// Flow Steps will skip Silent Data Types (`BoardFlowAction`, `BoardInputModel`, `BoardCommandModel`, `CompleteAction`). So to register Flow Steps, the Board InputType can't be Silent Data Types. If you still want to handle Silent Data Types as Input of your board, you must register by regular `BoardActivateFlow`.
    @discardableResult
    func registerFlowSteps(_ flowSteps: [IDFlowStep]) -> Self {
        let activateFlows = flowSteps.map { flowStep in
            BoardActivateFlow(
                matcher: { board -> Bool in
                    flowStep.source.matches(board)
                },
                nextHandler: { [weak self] data in
                    // Guaranteed data is not Silent Data Types otherwise skip handling.
                    guard !isSilentData(data) else { return }
                    self?.activateBoard(identifier: flowStep.destination, withOption: data)
                }
            )
        }
        registerFlows(activateFlows)
        return self
    }
}

public struct IDFlowStep {
    public let source: FlowStepID
    public let destination: FlowStepID

    public init(source: FlowStepID, destination: FlowStepID) {
        self.source = source
        self.destination = destination
    }
}

infix operator ->>: MultiplicationPrecedence
public func ->> (left: FlowStepID, right: FlowStepID) -> [IDFlowStep] {
    [IDFlowStep(source: left, destination: right)]
}

public func ->> (left: [IDFlowStep], right: FlowStepID) -> [IDFlowStep] {
    guard let lastLeft = left.last else {
        assertionFailure("Empty flow is not allowed")
        return []
    }
    return left + [IDFlowStep(source: lastLeft.destination, destination: right)]
}

/// Chuỗi giữ kiểu đầu vào và đầu ra. Chỉ toán tử `->>` được tạo chuỗi sau khi khớp từng cạnh.
public struct BoardPortChain<First: BoardIO, Last: BoardIO> {
    fileprivate let steps: [IDFlowStep]
}

public func ->> <L, R>(left: BoardPort<L>, right: BoardPort<R>) -> BoardPortChain<L, R> where L.Output == R.Input {
    BoardPortChain(steps: left.id ->> right.id)
}

public func ->> <F, L, R>(left: BoardPortChain<F, L>, right: BoardPort<R>) -> BoardPortChain<F, R> where L.Output == R.Input {
    BoardPortChain(steps: left.steps ->> right.id)
}

public extension FlowManageable where Self: MotherboardType {
    @discardableResult
    func registerFlowSteps<F, L>(_ chain: BoardPortChain<F, L>) -> Self {
        for step in chain.steps {
            portFlows.add(owner: self, channel: .output, id: step.source) { [weak self] value in
                self?.activatePort(step.destination, value: value)
            }
        }
        return self
    }
}

/// Private dispatch for events proven to originate at a bound board.
public final class PortFlowStore {
    private struct Entry {
        let identifier: String
        let channel: BoardDelivery.Channel
        let handle: (OutputModel) -> Void
    }

    private let entries = Locked<[Entry]>([])
    // Capture the route once per installation. A custom identifier getter can
    // change, and the same object may be installed again while a gate is open.
    final class Installation {
        let id: BoardID

        init(_ id: BoardID) { self.id = id }

        func matches(_ current: BoardID) -> Bool {
            id == current && id.accepts(current)
        }
    }

    private let sources = Locked<[ObjectIdentifier: Installation]>([:])
    private weak var owner: (any FlowManageable)?

    // Completion carries a Bool but no request identifier. Allow only one
    // pending decision per service. Equal barriers already coalesce upstream.
    private final class GateRequest {
        init(begin: @escaping (@escaping (Bool) -> Void) -> Void, finish: @escaping (Bool) -> Void) {
            self.begin = begin
            self.finish = finish
        }

        var finishing = false
        var activated = false
        let begin: (@escaping (Bool) -> Void) -> Void
        let finish: (Bool) -> Void
    }

    private let gates = Locked<[OutputKey: [GateRequest]]>([:])

    public init() {}

    private func bind(_ manager: any FlowManageable) {
        if let owner {
            precondition(owner === manager, "PortFlowStore requires a single owner")
            return
        }
        reset()
        cancelGates()
        owner = manager
    }

    func cancelGates() {
        let previous = gates.withLock { pending in
            let old = pending
            pending = [:]
            return old
        }
        withExtendedLifetime(previous) {}
    }

    func enqueueGate(owner: any FlowManageable, id: BoardID, begin: @escaping (@escaping (Bool) -> Void) -> Void,
                     finish: @escaping (Bool) -> Void) {
        bind(owner)
        let key = OutputKey(id)
        let request = GateRequest(begin: begin, finish: finish)
        let start = gates.withLock { queues in
            queues[key, default: []].append(request)
            return queues[key]?.count == 1
        }
        if start { startGate(request, key: key) }
    }

    private func startGate(_ request: GateRequest, key: OutputKey) {
        // Quyết định đến muộn chỉ được kết thúc yêu cầu đã tạo ra nó.
        request.begin { [weak self, weak request] allowed in
            guard let request else { return }
            self?.finishGate(key, matching: request, allowed: allowed)
        }
    }

    func finishGate(_ key: OutputKey, allowed: Bool) {
        finishGate(key, matching: nil, allowed: allowed)
    }

    private func finishGate(_ key: OutputKey, matching request: GateRequest?, allowed: Bool) {
        guard let current = gates.withLock({ queues -> GateRequest? in
            guard let head = queues[key]?.first, !head.finishing,
                  request == nil || head === request else { return nil }
            // Gateway trả quyết định cuối. Board kiểm tra còn phải chạy và gửi completion.
            if request != nil, key.contract != nil, allowed {
                head.activated = true
                return nil
            }
            head.finishing = true
            return head
        }) else { return }
        // Leave the head in place until its callbacks return. Reentrant
        // requests must join the tail, never consume this completion.
        current.finish(allowed && (key.contract == nil || current.activated))
        let next = gates.withLock { queues -> GateRequest? in
            guard queues[key]?.first === current else { return nil }
            queues[key]?.removeFirst()
            if queues[key]?.isEmpty == true { queues[key] = nil }
            return queues[key]?.first
        }
        if let next { startGate(next, key: key) }
    }

    public func reset() { removeEntries { _ in true } }
    public func remove(by identifier: String) { removeEntries { $0.identifier == identifier } }

    private func removeEntries(where matches: (Entry) -> Bool) {
        // Giải phóng closure sau khi nhả khóa. deinit của plugin có thể hủy flow khác.
        let previous = entries.withLock { current in
            let previous = current
            current.removeAll(where: matches)
            return previous
        }
        withExtendedLifetime(previous) {}
    }
    var identifiers: [String] { entries.withLock { $0.map(\.identifier) } }

    func updateSources(_ boards: [any ActivatableBoard]) {
        let previous = sources.withLock { $0 }
        var current = [ObjectIdentifier: Installation]()
        for board in boards {
            let key = ObjectIdentifier(board)
            current[key] = previous[key] ?? Installation(board.identifier)
        }
        sources.withLock { $0 = current }
    }

    func installation(of board: any IdentifiableBoard) -> Installation? {
        sources.withLock { $0[ObjectIdentifier(board)] }
    }

    func occupies(_ id: BoardID) -> Bool {
        sources.withLock { $0.values.contains { $0.id == id } }
    }

    func add(owner: any FlowManageable, channel: BoardDelivery.Channel, id: BoardID,
             identifier: String = UUID().uuidString, handler: @escaping (Any?) -> Void) {
        append(owner: owner, identifier: identifier, channel: channel) { event in
            if id == event.identifier, id.accepts(event.identifier) { handler(event.data) }
        }
    }

    func add(owner: any FlowManageable, flow: OutputCombinedFlow) {
        append(owner: owner, identifier: flow.identifier, channel: .output) { event in
            if flow.match(with: event) { flow.doNext(with: event) }
        }
    }

    private func append(owner: any FlowManageable, identifier: String, channel: BoardDelivery.Channel,
                        handle: @escaping (OutputModel) -> Void) {
        boardyAssertMainThread()
        bind(owner)
        entries.withLock { $0.append(Entry(identifier: identifier, channel: channel, handle: handle)) }
    }

    func dispatch(owner: any FlowManageable, board: any ActivatableBoard, channel: BoardDelivery.Channel, value: Any?) {
        let id = board.identifier
        guard let contract = id.contract, contract.acceptsBoard(board), board.delegate === owner,
              let main = owner as? any MotherboardType else { return }
        if owner is Motherboard {
            guard installation(of: board)?.matches(id) == true else { return }
        } else if !main.boards.contains(where: { $0 === board }) { return }

        let snapshot = self.owner === owner ? entries.withLock { $0 } : []
        switch channel {
        case .output: guard contract.acceptsOutput(value) else { return }
        case .action: guard contract.acceptsAction(value) else { return }
        case .completion:
            guard let allowed = value as? Bool else { return }
            if let builtIn = main as? Motherboard {
                builtIn.detachCompletedBoard(board)
            } else {
                contract.remove(id, on: main)
            }
            if self.owner === owner { finishGate(OutputKey(id), allowed: allowed) }
        default: return
        }
        let event = OutputModel(identifier: id, data: value)
        for entry in snapshot where entry.channel == channel { entry.handle(event) }
    }
}

public typealias FlowMotherboard = MotherboardType & FlowManageable

public extension BoardDelegate where Self: FlowManageable {
    func receiveOutput(from board: IdentifiableBoard, delivery: BoardDelivery) {
        if let main = self as? Motherboard, let entry = main.portFlows.installation(of: board),
           !entry.matches(board.identifier) { return }
        guard let data = delivery.take(self, delivery.channel, from: board) else { return }
        if board.identifier.contract != nil {
            guard let source = board as? any ActivatableBoard else { return }
            portFlows.dispatch(owner: self, board: source, channel: delivery.channel, value: data)
            return
        }
        guard delivery.channel == .output else { return }
        let output = OutputModel(identifier: board.identifier, data: data)
        flows.filter { $0.match(with: output) }.forEach { $0.doNext(with: output) }
    }
}

// MARK: - Forward functions

public extension FlowManageable {
    func forwardActionFlow(to board: IdentifiableBoard) {
        registerGeneralFlow { [weak board] in
            board?.sendFlowAction($0)
        }
    }

    func forwardActivationFlow(to board: IdentifiableBoard) {
        registerGeneralFlow { [weak board] in
            board?.nextToBoard(model: $0)
        }
    }
}

struct OutputModel: BoardOutputModel {
    let identifier: BoardID
    let data: Any?
}

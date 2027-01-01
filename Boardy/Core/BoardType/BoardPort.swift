import Foundation

#if compiler(<6.4)
#error("Boardy 2.0 requires Swift 6.4 or later (Xcode 27+).")
#endif

/// A nominal service contract, independent of the addresses that serve it.
public protocol BoardIO {
    associatedtype Input = Void
    associatedtype Output = Void
    associatedtype Command = Never
    associatedtype Action: BoardFlowAction = BoardFlowNoneAction
}

public protocol TypedBoard<IO>: InteractableBoard {
    associatedtype IO: BoardIO
    func activate(with input: IO.Input)
    func handle(command: IO.Command)
    func activationBarrier(for input: IO.Input) -> ActivationBarrier?
}

// Constrained existential casts require iOS 16. Open the witness once and
// cast its invariant value container on earlier deployment targets.
private struct BoundBoard<IO: BoardIO> {
    let board: any TypedBoard<IO>
}

private extension TypedBoard {
    var boundBoard: Any { BoundBoard<IO>(board: self) }
}

extension TypedBoard {
    func portBarrier(_ value: Any?) -> ActivationBarrier? {
        guard let input = value as? IO.Input else { return nil }
        return activationBarrier(for: input)
    }
}

extension BoardPort {
    func checked(_ board: any ActivatableBoard) -> (any TypedBoard<IO>)? {
        guard id == board.identifier, id.accepts(board.identifier),
              let typed = board as? any TypedBoard else { return nil }
        return (typed.boundBoard as? BoundBoard<IO>)?.board
    }
}

public extension TypedBoard where IO.Command == Never {
    func handle(command _: Never) {}
}

public extension TypedBoard {
    func activationBarrier(for _: IO.Input) -> ActivationBarrier? { nil }

    func receiveActivation(_ delivery: BoardDelivery) {
        guard let value = delivery.take(self, .activation), let input = value as? IO.Input else { return }
        activate(with: input)
    }

    func receiveCommand(_ delivery: BoardDelivery) {
        guard let value = delivery.take(self, .command), let command = value as? IO.Command else { return }
        handle(command: command)
    }

    func sendOutput(_ output: IO.Output) { emit(output, channel: .output) }
    func broadcastAction(_ action: IO.Action) { emit(action, channel: .action) }

    func asBoardRegistrations() -> [BoardRegistration] {
        guard identifier.contract == BoardPort<IO>.self else { return [] }
        return [BoardRegistration(instance: self, port: BoardPort<IO>(identifier))]
    }
}

private protocol OptionalPayload {
    static var wrappedPayload: Any.Type { get }
}

extension Optional: OptionalPayload {
    fileprivate static var wrappedPayload: Any.Type { Wrapped.self }
}

func isErasedChannel(_ type: Any.Type) -> Bool {
    var payload = type
    while let optional = payload as? any OptionalPayload.Type {
        payload = optional.wrappedPayload
    }
    return payload == Any.self || payload == AnyObject.self
}

public struct BoardPort<IO: BoardIO>: Hashable {
    let id: BoardID

    @_spi(BoardPortDeclaration) public init(_ id: BoardID) {
        precondition(id.contract == nil || id.contract == Self.self, "Không thể đổi hợp đồng BoardID")
        precondition(!id.rawValue.isEmpty && id != .wildcard && !id.isGateway &&
            !id.rawValue.contains("___PRIVATE_BARRIER___"), "ID trống hoặc dành cho barrier")
        let channels: [Any.Type] = [IO.Input.self, IO.Output.self, IO.Command.self]
        precondition(!channels.contains(where: isErasedChannel), "BoardPort yêu cầu kiểu cụ thể")
        self.id = id.bound(to: Self.self)
    }

    public func makeBoard<B: TypedBoard>(_ factory: (BoardID) -> B) -> B where B.IO == IO {
        let board = factory(id)
        precondition(id.acceptsBoard(board), "BoardPort: factory phải dùng nguyên identifier được cấp")
        return board
    }
}

protocol PortContract {
    static func acceptsBoard(_ board: any ActivatableBoard) -> Bool
    static func acceptsInput(_ data: Any?) -> Bool
    static func acceptsCommand(_ data: Any?) -> Bool
    static func acceptsOutput(_ data: Any?) -> Bool
    static func acceptsAction(_ data: Any?) -> Bool
    static func resolve(_ id: BoardID, on main: any MotherboardType) -> (any ActivatableBoard)?
    static func remove(_ id: BoardID, on main: any MotherboardType)
}

extension BoardPort: PortContract {
    static func acceptsBoard(_ board: any ActivatableBoard) -> Bool { (board as? any TypedBoard)?.boundBoard is BoundBoard<IO> }
    static func acceptsInput(_ data: Any?) -> Bool { data is IO.Input }
    static func acceptsCommand(_ data: Any?) -> Bool { data is IO.Command }
    static func acceptsOutput(_ data: Any?) -> Bool { data is IO.Output }
    static func acceptsAction(_ data: Any?) -> Bool { data is IO.Action }
    static func resolve(_ id: BoardID, on main: any MotherboardType) -> (any ActivatableBoard)? {
        main.getOrProduceBoard(for: Self(id))
    }

    static func remove(_ id: BoardID, on main: any MotherboardType) {
        main.removeBoard(for: Self(id))
    }
}

public protocol PortIO<IO> {
    associatedtype IO: BoardIO
    var activation: PortActivation<IO> { get }
    var flow: PortFlow<IO> { get }
    var interaction: PortInteraction<IO> { get }
    var actionFlow: PortActionFlow<IO> { get }
}

public struct PortDestination<IO: BoardIO>: PortIO {
    fileprivate let port: BoardPort<IO>
    fileprivate weak var owner: (any FlowMotherboard)?

    @_spi(BoardPortDeclaration) public init(port: BoardPort<IO>, mainboard: any FlowMotherboard) {
        self.port = port
        owner = mainboard
    }

    public var activation: PortActivation<IO> { .init(destination: self) }
    public var flow: PortFlow<IO> { .init(destination: self) }
    public var interaction: PortInteraction<IO> { .init(destination: self) }
    public var actionFlow: PortActionFlow<IO> { .init(destination: self) }
    public var completion: PortCompletion<IO> { .init(destination: self) }
    public var completer: PortCompleter<IO> { .init(destination: self) }

    fileprivate func observe<Value>(_ channel: BoardDelivery.Channel, identifier: String = UUID().uuidString,
                                    _ handler: @escaping (Value) -> Void) {
        guard let owner else { return }
        owner.portFlows.add(owner: owner, channel: channel, id: port.id, identifier: identifier) { value in
            guard let value = value as? Value else { return }
            handler(value)
        }
    }

    fileprivate func observe<T, Value>(_ channel: BoardDelivery.Channel, target: T, action: @escaping (T, Value) -> Void) {
        let box = ObjectBox()
        box.setObject(target)
        observe(channel) { (value: Value) in
            if let target = box.unboxed(T.self) { action(target, value) }
        }
    }
}

public struct PortActivation<IO: BoardIO>: BoardActivating {
    fileprivate let destination: PortDestination<IO>

    public func activate(with input: IO.Input) {
        destination.owner?.activatePort(destination.port.id, value: input)
    }

    public func barrier(scope: ActivationBarrierScope = .application, with input: IO.Input) -> ActivationBarrier {
        ActivationBarrier(identifier: destination.port.id, scope: scope, option: .unidentified(input))
    }

    public func uniqueBarrier(scope: ActivationBarrierScope = .application, with input: IO.Input) -> ActivationBarrier where IO.Input: Hashable {
        ActivationBarrier(identifier: destination.port.id, scope: scope, option: .unique(input))
    }
}

public struct PortInteraction<IO: BoardIO>: BoardInteracting {
    fileprivate let destination: PortDestination<IO>
    public func send(command: IO.Command) {
        guard let owner = destination.owner, let board = owner.installedBoard(for: destination.port),
              board.delegate === owner, destination.port.id.acceptsBoard(board),
              owner.boards.contains(where: { $0 === board }) else { return }
        board.interact(command: command as Any)
    }
}

public struct PortFlow<IO: BoardIO> {
    fileprivate let destination: PortDestination<IO>

    public func handle(_ handler: @escaping (IO.Output) -> Void) { destination.observe(.output, handler) }

    // Một plugin có thể rời feed trước khi Motherboard kết thúc.
    func observeUntilCancelled(_ handler: @escaping (IO.Output) -> Void) -> () -> Void {
        let identifier = UUID().uuidString
        destination.observe(.output, identifier: identifier, handler)
        return { [weak store = destination.owner?.portFlows] in store?.remove(by: identifier) }
    }

    public func addTarget<T>(_ target: T, action: @escaping (T, IO.Output) -> Void) {
        destination.observe(.output, target: target, action: action)
    }

    public func activate<Next: BoardIO>(_ next: PortActivation<Next>, where condition: @escaping (IO.Output) -> Bool = { _ in true }) where IO.Output == Next.Input {
        handle { if condition($0) { next.activate(with: $0) } }
    }

    public func bind(to bus: Bus<IO.Output>) { addTarget(bus) { $0.transport(input: $1) } }

    public func sendOutput<B: TypedBoard>(through board: B) where B.IO.Output == IO.Output {
        addTarget(board) { $0.sendOutput($1) }
    }

    public var specifications: PortOutputSpecification<IO.Output> { destination.port.outputSpecification }
}

public struct PortActionFlow<IO: BoardIO> {
    fileprivate let destination: PortDestination<IO>
    public func handle(_ handler: @escaping (IO.Action) -> Void) { destination.observe(.action, handler) }
    public func addTarget<T>(_ target: T, action: @escaping (T, IO.Action) -> Void) {
        destination.observe(.action, target: target, action: action)
    }
}

public struct PortCompletion<IO: BoardIO> {
    fileprivate let destination: PortDestination<IO>
    public func handle(_ handler: @escaping (Bool) -> Void) { destination.observe(.completion, handler) }
    public func addTarget<T>(_ target: T, action: @escaping (T, Bool) -> Void) {
        destination.observe(.completion, target: target, action: action)
    }
}

public struct PortCompleter<IO: BoardIO>: Completable {
    fileprivate let destination: PortDestination<IO>
    public func complete(_ isDone: Bool = true) {
        guard let owner = destination.owner, let board = owner.installedBoard(for: destination.port),
              board.delegate === owner, destination.port.id.acceptsBoard(board),
              owner.boards.contains(where: { $0 === board }) else { return }
        board.complete(isDone)
    }
}

public extension MotherboardType where Self: FlowManageable {
    func io<IO>(_ port: BoardPort<IO>) -> some PortIO<IO> {
        PortDestination(port: port, mainboard: self)
    }
}

public extension BoardDynamicProducer {
    @discardableResult
    func registerBoard<IO, B: TypedBoard>(port: BoardPort<IO>, factory: @escaping (BoardID) -> B) -> Bool where B.IO == IO {
        register(BoardRegistration(port: port, constructor: factory))
    }
}

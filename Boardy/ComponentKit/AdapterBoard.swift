/// Maps a private destination to a different public service contract.
public final class AdapterBoard<Outer: BoardIO, Destination: TypedBoard>: Board, TypedBoard, BoardDelegate
    where Outer.Command == Destination.IO.Command, Outer.Action == Destination.IO.Action {
    public typealias IO = Outer
    public let destination: Destination
    private var inputMapper: (Outer.Input) -> Destination.IO.Input
    private var outputMapper: (Destination.IO.Output) -> Outer.Output

    public init(identifier: BoardID, destination: Destination,
                inputMapper: @escaping (Outer.Input) -> Destination.IO.Input,
                outputMapper: @escaping (Destination.IO.Output) -> Outer.Output) {
        precondition(destination.delegate == nil && destination.identifier.contract == BoardPort<Destination.IO>.self)
        self.destination = destination
        self.inputMapper = inputMapper
        self.outputMapper = outputMapper
        super.init(identifier: identifier)
        destination.delegate = self
    }

    public func setInputMapper(_ mapper: @escaping (Outer.Input) -> Destination.IO.Input) -> Self {
        inputMapper = mapper
        return self
    }

    public func setOutputMapper(_ mapper: @escaping (Destination.IO.Output) -> Outer.Output) -> Self {
        outputMapper = mapper
        return self
    }

    override public func putIntoContext(_ context: AnyObject) {
        super.putIntoContext(context)
        destination.putIntoContext(context)
    }

    public func activationBarrier(for input: Outer.Input) -> ActivationBarrier? {
        destination.activationBarrier(for: inputMapper(input))
    }

    public func activate(with input: Outer.Input) { destination.activate(with: inputMapper(input)) }
    public func handle(command: Outer.Command) { destination.handle(command: command) }

    public func receiveOutput(from board: IdentifiableBoard, delivery: BoardDelivery) {
        guard board === destination, board.delegate === self,
              let data = delivery.take(self, delivery.channel, from: board) else { return }
        switch delivery.channel {
        case .output:
            if let value = data as? Destination.IO.Output { sendOutput(outputMapper(value)) }
        case .action:
            if let action = data as? Outer.Action { broadcastAction(action) }
        case .completion:
            if let done = data as? Bool { complete(done) }
        default: break
        }
    }

    public func shouldBypassGatewayBarrier() -> Bool { true }
}

public extension AdapterBoard where Outer.Input == Destination.IO.Input {
    convenience init(identifier: BoardID, destination: Destination, outputMapper: @escaping (Destination.IO.Output) -> Outer.Output) {
        self.init(identifier: identifier, destination: destination, inputMapper: { $0 }, outputMapper: outputMapper)
    }
}

public extension AdapterBoard where Outer.Output == Destination.IO.Output {
    convenience init(identifier: BoardID, destination: Destination, inputMapper: @escaping (Outer.Input) -> Destination.IO.Input) {
        self.init(identifier: identifier, destination: destination, inputMapper: inputMapper, outputMapper: { $0 })
    }
}

public extension AdapterBoard where Outer.Input == Destination.IO.Input, Outer.Output == Destination.IO.Output {
    convenience init(identifier: BoardID, destination: Destination) {
        self.init(identifier: identifier, destination: destination, inputMapper: { $0 }, outputMapper: { $0 })
    }
}

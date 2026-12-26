import Boardy

public func makeBoardySmokeMotherboard() -> (BoardID, Motherboard) {
    let identifier: BoardID = "swiftpm-smoke"
    return (identifier, Motherboard(identifier: identifier))
}

enum SmokeIO: BoardIO {
    typealias Output = String
}

private final class SmokeBoard: Board, TypedBoard {
    typealias IO = SmokeIO
    func activate(with _: IO.Input) { sendOutput("ready") }
}

public func runBoardySmoke() -> String? {
    let producer = BoardProducer()
    producer.registerBoard(port: .smoke) { SmokeBoard(identifier: $0) }
    let main = Motherboard(boardProducer: producer)
    var result: String?
    main.io(.smoke).flow.handle { result = $0 }
    main.io(.smoke).activation.activate()
    return result
}

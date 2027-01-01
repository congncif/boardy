@_spi(BoardPortDeclaration) import Boardy
import XCTest

private enum ConversionAction: BoardFlowAction { case confirmed }

private enum TextIO: BoardIO {
    typealias Input = String
    typealias Output = String
    typealias Command = Void
    typealias Action = ConversionAction
}

private enum NumberIO: BoardIO {
    typealias Input = Int
    typealias Output = Int
    typealias Command = Void
    typealias Action = ConversionAction
}

private final class TextBoard: Board, TypedBoard {
    typealias IO = TextIO
    private(set) var inputs = [String]()
    func activate(with input: String) {
        inputs.append(input)
        sendOutput(input)
    }

    func handle(command _: Void) { broadcastAction(.confirmed) }
}

final class AdapterTests: XCTestCase {
    private let numbers = BoardPort<NumberIO>("numbers")
    private let text = BoardPort<TextIO>("text")

    func testAdapterMapsBothDirectionsAndCompletesWithItsChild() {
        let child = text.makeBoard { TextBoard(identifier: $0) }
        let adapter = numbers.makeBoard { id in
            AdapterBoard<NumberIO, TextBoard>(identifier: id, destination: child,
                                              inputMapper: { String($0 + 1) },
                                              outputMapper: { $0.count * 10 })
        }
        let main = Motherboard(boards: [adapter])
        let route = PortDestination(port: numbers, mainboard: main)
        var output = [Int]()
        var completed = [Bool]()
        route.flow.handle { output.append($0) }
        route.completion.handle { completed.append($0) }

        route.activation.activate(with: 99)
        child.complete(false)

        XCTAssertEqual(child.inputs, ["100"])
        XCTAssertEqual(output, [30])
        XCTAssertEqual(completed, [false])
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testIDentityAdapterKeepsCommandsAndActionsOnTheOuterRoute() {
        let outer = BoardPort<TextIO>("outer")
        let child = text.makeBoard { TextBoard(identifier: $0) }
        let main = Motherboard(boards: [outer.makeBoard { AdapterBoard<TextIO, TextBoard>(identifier: $0, destination: child) }])
        var actions = [ConversionAction]()
        main.io(text).actionFlow.handle { _ in XCTFail("Private child event escaped") }
        main.io(outer).actionFlow.handle { actions.append($0) }
        main.io(outer).interaction.send()
        XCTAssertEqual(actions, [.confirmed])
    }
}

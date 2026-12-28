@_spi(BoardPortDeclaration) import Boardy
import XCTest

private enum FormatCountIO: BoardIO {
    typealias Input = Int
    typealias Output = String
}

private extension BoardPort where IO == FormatCountIO {
    static var formatCount: BoardPort<FormatCountIO> { .init("test.formatCount") }
}

private enum ValidateCountIO: BoardIO {
    typealias Input = String
    typealias Output = Bool
}

private extension BoardPort where IO == ValidateCountIO {
    static var validateCount: BoardPort<ValidateCountIO> { .init("test.validateCount") }
}

private enum ScoreCountIO: BoardIO {
    typealias Input = Bool
    typealias Output = Double
}

private extension BoardPort where IO == ScoreCountIO {
    static var scoreCount: BoardPort<ScoreCountIO> { .init("test.scoreCount") }
}

private final class TransformBoard<IO: BoardIO>: Board, TypedBoard where IO.Command == Never {
    let transform: (IO.Input) -> IO.Output

    init(_ identifier: BoardID, transform: @escaping (IO.Input) -> IO.Output) {
        self.transform = transform
        super.init(identifier: identifier)
    }

    func activate(with input: IO.Input) { sendOutput(transform(input)) }
}

private final class CountEventsBoard: Board, TypedBoard {
    typealias IO = FormatCountIO

    func activate(with input: Int) {
        sendOutput("pending")
        sendOutput(String(input))
    }
}

final class PortChainTests: XCTestCase {
    func testChainForwardsEveryOutputOfOneActivation() {
        let producer = BoardProducer()
        producer.registerBoard(port: .formatCount) { CountEventsBoard(identifier: $0) }
        producer.registerBoard(port: .validateCount) { TransformBoard<ValidateCountIO>($0) { $0 == "42" } }
        let main = Motherboard(boardProducer: producer)
        var results = [Bool]()
        main.io(.validateCount).flow.handle { results.append($0) }
        main.registerFlowSteps(.formatCount ->> .validateCount)

        main.io(.formatCount).activation.activate(with: 42)

        XCTAssertEqual(results, [false, true])
    }

    func testHandlerFiltersEventsAndConvertsTheNextInput() {
        let producer = BoardProducer()
        producer.registerBoard(port: .formatCount) { CountEventsBoard(identifier: $0) }
        producer.registerBoard(port: .scoreCount) { TransformBoard<ScoreCountIO>($0) { $0 ? 1.5 : 0 } }
        let main = Motherboard(boardProducer: producer)
        let score = main.io(.scoreCount)
        var results = [Double]()
        score.flow.handle { results.append($0) }
        main.io(.formatCount).flow.handle { text in
            guard let count = Int(text) else { return }
            score.activation.activate(with: count == 42)
        }

        main.io(.formatCount).activation.activate(with: 42)

        XCTAssertEqual(results, [1.5])
    }

    func testThreePortChainPreservesEndpointsAndPropagatesValues() {
        let producer = BoardProducer()
        producer.registerBoard(port: .formatCount) { id in TransformBoard<FormatCountIO>(id) { String($0) } }
        producer.registerBoard(port: .validateCount) { id in TransformBoard<ValidateCountIO>(id) { $0 == "42" } }
        producer.registerBoard(port: .scoreCount) { id in TransformBoard<ScoreCountIO>(id) { $0 ? 1.5 : 0.0 } }
        let main = Motherboard(boardProducer: producer)
        let chain = BoardPort.formatCount ->> .validateCount ->> .scoreCount
        let _: BoardPortChain<FormatCountIO, ScoreCountIO> = chain
        main.registerFlowSteps(chain)
        var validated = [Bool]()
        var scores = [Double]()
        main.io(.validateCount).flow.handle { validated.append($0) }
        main.io(.scoreCount).flow.handle { scores.append($0) }
        main.io(.formatCount).activation.activate(with: 42)
        XCTAssertEqual(validated, [true])
        XCTAssertEqual(scores, [1.5])
    }

    func testResetStopsForwardingUntilTheChainIsRegisteredAgain() {
        let producer = BoardProducer()
        producer.registerBoard(port: .formatCount) { TransformBoard<FormatCountIO>($0, transform: String.init) }
        producer.registerBoard(port: .validateCount) { TransformBoard<ValidateCountIO>($0) { $0 == "42" } }
        producer.registerBoard(port: .scoreCount) { TransformBoard<ScoreCountIO>($0) { $0 ? 1.5 : 0 } }
        let main = Motherboard(boardProducer: producer)
        main.registerFlowSteps(.formatCount ->> .validateCount ->> .scoreCount)
        main.resetFlows()
        var scores = [Double]()
        main.io(.scoreCount).flow.handle { scores.append($0) }
        main.io(.formatCount).activation.activate(with: 42)
        XCTAssertTrue(scores.isEmpty)
        XCTAssertNil(main.installedBoard(for: .validateCount)?.identifier)

        main.registerFlowSteps(.formatCount ->> .validateCount ->> .scoreCount)
        main.io(.formatCount).activation.activate(with: 0)
        XCTAssertEqual(scores, [0])
    }
}

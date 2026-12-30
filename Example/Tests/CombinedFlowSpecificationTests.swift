@_spi(BoardPortDeclaration) import Boardy
import XCTest

private enum LabelIO: BoardIO {
    typealias Input = Bool
    typealias Output = String
}

private final class LabelBoard: Board, TypedBoard {
    typealias IO = LabelIO
    func activate(with input: Bool) { sendOutput(input ? "yes" : "no") }
}

private enum CountIO: BoardIO {
    typealias Input = Int
    typealias Output = Int
}

private final class CountBoard: Board, TypedBoard {
    typealias IO = CountIO
    func activate(with input: Int) { sendOutput(input) }
}

final class CombinedFlowSpecificationTests: XCTestCase {
    func testCombinesDistinctNominalPortOutputs() {
        let label = BoardPort<LabelIO>("combined.label")
        let producer = BoardProducer()
        producer.registerBoard(port: label) { LabelBoard(identifier: $0) }
        let other = BoardPort<CountIO>("combined.count")
        producer.registerBoard(port: other) { CountBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        let count = main.io(other).flow.specifications

        var results = [String]()
        main.registerCombinedFlow(label.outputSpecification, count) { text, number in
            results.append(text + String(number))
        }
        main.io(other).activation.activate(with: 7)
        XCTAssertTrue(results.isEmpty)
        main.io(label).activation.activate(with: true)
        XCTAssertEqual(results, ["yes7"])
    }

    func testCollectionPreservesPortOrderAndLatestValues() {
        let first = BoardPort<LabelIO>("combined.first")
        let second = BoardPort<LabelIO>("combined.second")
        let producer = BoardProducer()
        producer.registerBoard(port: first) { LabelBoard(identifier: $0) }
        producer.registerBoard(port: second) { LabelBoard(identifier: $0) }
        let main = Motherboard(boardProducer: producer)

        var batches = [[String]]()
        main.registerCombinedFlow([first.outputSpecification, second.outputSpecification],
                                  strategy: .latestForever) { batches.append($0) }
        main.io(second).activation.activate(with: false)
        main.io(first).activation.activate(with: true)
        main.io(second).activation.activate(with: true)
        XCTAssertEqual(batches, [["yes", "no"], ["yes", "yes"]])
    }
}

private final class CombinedReceiver {
    var batches = [[Int]]()
}

extension CombinedFlowSpecificationTests {
    func testTargetOverloadsPreserveDeclaredOrderAcrossAllArities() {
        let ports = (1...5).map { BoardPort<CountIO>(BoardID("count.\($0)")) }
        let main = Motherboard(boards: ports.map { $0.makeBoard { CountBoard(identifier: $0) } })
        let specs = ports.map(\.outputSpecification)
        let target = CombinedReceiver()

        main.registerCombinedFlow(specs[0], specs[1], target: target) { $0.batches.append([$1, $2]) }
        main.registerCombinedFlow(specs[0], specs[1], specs[2], target: target) { $0.batches.append([$1, $2, $3]) }
        main.registerCombinedFlow(specs[0], specs[1], specs[2], specs[3], target: target) {
            $0.batches.append([$1, $2, $3, $4])
        }
        main.registerCombinedFlow(specs[0], specs[1], specs[2], specs[3], specs[4], target: target) {
            $0.batches.append([$1, $2, $3, $4, $5])
        }
        main.registerCombinedFlow(Array(specs.reversed()), target: target) { $0.batches.append($1) }

        for available in ports.indices.reversed() {
            main.io(ports[available]).activation.activate(with: available + 1)
        }
        XCTAssertEqual(target.batches, [[1, 2], [1, 2, 3], [1, 2, 3, 4], [1, 2, 3, 4, 5], [5, 4, 3, 2, 1]])
    }

    func testBatchConsumesEverySourceBeforeStartingTheNextBatch() {
        let first = BoardPort<CountIO>("first")
        let second = BoardPort<CountIO>("second")
        let main = Motherboard(boards: [first, second].map { $0.makeBoard { CountBoard(identifier: $0) } })
        var batches = [[Int]]()
        main.registerCombinedFlow([first.outputSpecification, second.outputSpecification],
                                  strategy: .batchOneByOne) { batches.append($0) }

        main.io(first).activation.activate(with: 1)
        main.io(first).activation.activate(with: 2)
        main.io(second).activation.activate(with: 3)
        main.io(second).activation.activate(with: 4)
        XCTAssertEqual(batches, [[2, 3]])
        main.io(first).activation.activate(with: 5)
        XCTAssertEqual(batches, [[2, 3], [5, 4]])
    }
}

extension CombinedFlowSpecificationTests {
    func testReentrantOutputStartsTheNextBatchBeforeTheHandlerReturns() {
        let first = BoardPort<CountIO>("first")
        let second = BoardPort<CountIO>("second")
        let main = Motherboard(boards: [first, second].map { $0.makeBoard { CountBoard(identifier: $0) } })
        let start = main.io(first).activation
        var batches = [[Int]]()
        main.registerCombinedFlow([first.outputSpecification, second.outputSpecification],
                                  strategy: .batchOneByOne) { values in
            batches.append(values)
            if values == [1, 2] { start.activate(with: 3) }
        }

        start.activate(with: 1)
        main.io(second).activation.activate(with: 2)
        XCTAssertEqual(batches, [[1, 2]])

        main.io(second).activation.activate(with: 4)
        XCTAssertEqual(batches, [[1, 2], [3, 4]])
    }

    func testReleasedTargetStopsReceivingBatchesWhileOtherSubscribersContinue() throws {
        let first = BoardPort<CountIO>("first")
        let second = BoardPort<CountIO>("second")
        let main = Motherboard(boards: [first, second].map { $0.makeBoard { CountBoard(identifier: $0) } })
        let specs = [first.outputSpecification, second.outputSpecification]
        var target: CombinedReceiver? = CombinedReceiver()
        weak let lifetime = target
        var targetCalls = 0
        var observed = [[Int]]()
        main.registerCombinedFlow(specs, strategy: .latestForever, target: try XCTUnwrap(target)) {
            $0.batches.append($1)
            targetCalls += 1
        }
        main.registerCombinedFlow(specs, strategy: .latestForever) { observed.append($0) }

        main.io(first).activation.activate(with: 1)
        main.io(second).activation.activate(with: 2)
        XCTAssertEqual(target?.batches, [[1, 2]])

        target = nil
        XCTAssertNil(lifetime)
        main.io(second).activation.activate(with: 3)
        XCTAssertEqual(targetCalls, 1)
        XCTAssertEqual(observed, [[1, 2], [1, 3]])
    }
}

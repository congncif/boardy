import Boardy
import BoardyLegacy
import XCTest

final class LegacyModuleTests: XCTestCase {
    func testLegacyClientCanActivateAndObserve() {
        let board = SyncEmittingBoard<String>(identifier: "legacy.echo")
        let main = Motherboard(boards: [board])
        var received: String?
        main.matchedFlow(board.identifier, with: String.self).handle { received = $0 }
        main.activation(board.identifier).activate(with: "v1")
        XCTAssertEqual(received, "v1")
    }
}

private final class LegacyEchoBoard: Board, LegacyInteractableBoard {
    var input: String?
    var command: Int?

    func activate(withOption option: Any?) { input = option as? String }
    func interact(command: Any?) { self.command = command as? Int }
}

extension LegacyModuleTests {
    func testLegacyDestinationDeliversActivationAndCommand() {
        let board = LegacyEchoBoard(identifier: "legacy.destination")
        let main = Motherboard(boards: [board])
        let destination = main.ioDestination(board.identifier)
        destination.activation(with: String.self).activate(with: "start")
        destination.interaction(with: Int.self).send(command: 7)
        XCTAssertEqual(board.input, "start")
        XCTAssertEqual(board.command, 7)
    }
}

extension LegacyModuleTests {
    func testBlockActivationPreservesParametersAndDirectInputsFromBothSenders() {
        typealias Parameter = BlockTaskParameter<Int, String>
        let destination = RecordingBoard(identifier: "legacy.task")
        let sibling = RecordingBoard(identifier: "legacy.sibling")
        let main = Motherboard(boards: [destination, sibling])
        let fromParent = main.blockActivation(destination.identifier, with: Parameter.self)
        let fromSibling = sibling.blockActivation(destination.identifier, with: Parameter.self)
        let request = Parameter(input: 12)
        fromParent.activate(with: request)
        fromSibling.activate(with: request)
        fromParent.activate(with: 34)
        fromSibling.activate(with: 56)

        let options = destination.activatedOptions
        XCTAssertEqual(options.count, 4)
        XCTAssertTrue(options.prefix(2).allSatisfy { ($0 as? Parameter) === request })
        XCTAssertEqual(options.compactMap { $0 as? Int }, [34, 56])
    }
}

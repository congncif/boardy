@_spi(BoardPortDeclaration) @testable import Boardy
import BoardyLegacy
import UIKit
import XCTest

final class BarrierTests: XCTestCase {
    func testOpeningTheBarrierResumesEveryWaiterBeforeOutputAndCompletion() {
        let producer = BoardProducer()
        producer.registerBoard(port: gatePort) { BarrierBoard<GateIO>(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        let route = PortDestination(port: gatePort, mainboard: main)
        var events = [String]()
        route.flow.handle { events.append("output \($0)") }
        route.completion.handle { events.append($0 ? "done" : "cancelled") }

        for name in ["first", "second", "third"] {
            route.activation.activate(with: .wait { events.append("\(name) \($0)") })
        }
        XCTAssertTrue(events.isEmpty)
        route.activation.activate(with: .overcome("ready"))

        XCTAssertEqual(events, ["first ready", "second ready", "third ready", "output ready", "done"])
        XCTAssertNil(main.installedBoard(for: gatePort)?.identifier)
    }

    func testCancellationDiscardsWaitersBeforeTheNextCycle() {
        let producer = BoardProducer()
        producer.registerBoard(port: gatePort) { BarrierBoard<GateIO>(identifier: $0) }
        let main = Motherboard(boardProducer: producer)
        let route = PortDestination(port: gatePort, mainboard: main)
        var completions = [Bool]()
        var outputs = [String]()
        route.flow.handle { outputs.append($0) }
        route.completion.handle { completions.append($0) }

        for _ in 0..<2 {
            route.activation.activate(with: .wait { _ in XCTFail("Cancelled waiter ran") })
        }
        route.activation.activate(with: .cancel)
        XCTAssertTrue(main.boards.isEmpty)
        XCTAssertTrue(outputs.isEmpty)
        route.activation.activate(with: .overcome("next"))
        XCTAssertEqual(outputs, ["next"])
        XCTAssertEqual(completions, [false, true])
    }

    func testMissingGatewayDoesNotInstallPhantomBarrier() {
        let client = RecordingBoard(identifier: "client")
        let main = Motherboard(boards: [client])
        main.activation(client.identifier, with: String.self).activate(with: "value")
        XCTAssertEqual(client.activatedOptions.compactMap { $0 as? String }, ["value"])
        XCTAssertEqual(main.boards.count, 1)
        XCTAssertTrue(main.boards.first === client)
    }

    func testConfigurePopoverAnchorsActionSheetToSourceView() throws {
        let sourceView = UIView(frame: CGRect(x: 0, y: 0, width: 240, height: 120))
        let alertController = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        AlertBoard.configurePopover(for: alertController, sourceView: sourceView)

        let popover = try XCTUnwrap(alertController.popoverPresentationController)
        XCTAssertTrue(popover.sourceView === sourceView)
        XCTAssertEqual(
            popover.sourceRect,
            CGRect(x: sourceView.bounds.midX, y: sourceView.bounds.midY, width: 0, height: 0)
        )
        XCTAssertEqual(popover.permittedArrowDirections, [])
    }

    func testConfigurePopoverLeavesAlertWithoutPopoverConfiguration() {
        let sourceView = UIView(frame: CGRect(x: 0, y: 0, width: 240, height: 120))
        let alertController = UIAlertController(title: nil, message: nil, preferredStyle: .alert)

        AlertBoard.configurePopover(for: alertController, sourceView: sourceView)

        XCTAssertNil(alertController.popoverPresentationController)
    }
}

private enum GateIO: BoardIO {
    typealias Input = BarrierRequest<String>
    typealias Output = String
}

private let gatePort = BoardPort<GateIO>("barrier")

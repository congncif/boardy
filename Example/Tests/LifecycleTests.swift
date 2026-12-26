@testable import Boardy
import BoardyLegacy
import XCTest

final class ContiBoard: ContinuousBoard, LegacyActivatableBoard {
    func activate(withOption _: Any?) {}
}

final class SingleBoard: Board, LegacyActivatableBoard {
    func activate(withOption _: Any?) {}
}

/// Gateway barrier that never calls `complete()`, leaving the pending activation queued forever.
private final class StuckGatewayBoard: Board, LegacyActivatableBoard {
    func activate(withOption _: Any?) {}
}

/// Destination guarded by the stuck gateway. It must not be activated while the gate is pending.
private final class GuardedBoard: Board, LegacyActivatableBoard {
    private(set) var activationCount = 0

    func activate(withOption _: Any?) {
        activationCount += 1
    }
}

private final class LifecycleRecordingBoard: Board, DedicatedBoard {
    typealias InputType = String

    private(set) var receivedInputs: [String?] = []

    func activate(withInput input: String?) {
        receivedInputs.append(input)
    }
}

/// Stores a destination to a sibling on itself — the convenient shape the docs and templates
/// encourage — so the test can check whether that shape retains the board.
private final class DestinationHostBoard: Board, LegacyActivatableBoard {
    private var destination: BoardDestination?
    private var genericDestination: BoardGenericDestination<String, String>?

    func activate(withOption _: Any?) {}

    func storeDestinations() {
        destination = ioDestination("sibling")
        genericDestination = BoardGenericDestination<String, String>(destinationID: "sibling", source: self)
    }
}

private final class DestinationHostMotherboard: Motherboard {
    private var destination: MainboardDestination?
    private var genericDestination: MainboardGenericDestination<String, String, String, NoAction>?

    func storeDestinations() {
        destination = ioDestination("child")
        genericDestination = MainboardGenericDestination(destinationID: "child", mainboard: self)
    }
}

private enum NoAction: BoardFlowAction {}

/// Holds the completion its executor was handed, so a test can fire it after the board is gone —
/// the shape an in-flight URLSession callback has.
private final class DeferredCompletionBoard: Board, LegacyActivatableBoard, GuaranteedOutputSendingBoard {
    typealias OutputType = String

    var deferredOutput: (() -> Void)?

    func activate(withOption _: Any?) {
        deferredOutput = { [weak self] in self?.sendOutput("late") }
    }
}

private final class CountingBoard: Board, LegacyActivatableBoard {
    private(set) var activationCount = 0
    func activate(withOption _: Any?) { activationCount += 1 }
}

final class LifecycleTests: XCTestCase {
    // MARK: - Destination lifetime

    /// Every other reference in this framework is weak — `ObjectBox`, `ContentBox`,
    /// `BarrierOwnerToken`, `BoardProducerBox`. The destination types are the exception, and
    /// storing one on the board it came from is the shape the templates produce.
    func testStoredBoardDestinationDoesNotRetainItsSource() {
        var board: DestinationHostBoard? = DestinationHostBoard(identifier: "host")
        weak var weakBoard = board
        board?.storeDestinations()

        board = nil

        XCTAssertNil(weakBoard, "a destination stored on its own source must not keep it alive")
    }

    func testStoredMainboardDestinationDoesNotRetainItsMotherboard() {
        var motherboard: DestinationHostMotherboard? = DestinationHostMotherboard(identifier: "host")
        weak var weakMotherboard = motherboard
        motherboard?.storeDestinations()

        motherboard = nil

        XCTAssertNil(weakMotherboard, "a destination stored on its own motherboard must not keep it alive")
    }

    /// Releasing the source must make the destination inert rather than unsafe.
    func testDestinationIsInertAfterItsSourceIsReleased() throws {
        var board: DestinationHostBoard? = DestinationHostBoard(identifier: "host")
        let destination = (try XCTUnwrap(board)).ioDestination("sibling")
        board = nil

        // No crash, no delivery: there is nobody left to send to.
        destination.activation(with: String.self).activate(with: "ignored")
        destination.interaction(with: String.self).send(command: "ignored")
        destination.completer.complete()
    }

    // MARK: - Terminal events

    func testOutputReachesTheNextBoardOnlyWhileTheSourceIsInstalled() throws {
        let source = DeferredCompletionBoard(identifier: "source")
        let next = CountingBoard(identifier: "next")
        let motherboard: FlowMotherboard = Motherboard(boards: [source, next])
        motherboard.matchedFlow("source", with: String.self).handle { [unowned motherboard] _ in
            motherboard.activateBoard(identifier: "next", withOption: nil)
        }

        motherboard.activateBoard(identifier: "source", withOption: nil)
        let emit = try XCTUnwrap(source.deferredOutput)
        emit()
        XCTAssertEqual(next.activationCount, 1)

        source.complete()
        XCTAssertFalse(motherboard.boards.contains { $0.identifier == "source" })

        withExtendedLifetime(source) { emit() }
        XCTAssertEqual(next.activationCount, 1)
    }

    func testRepeatedCompletionNotifiesTheMotherboardOnce() {
        let board = CountingBoard(identifier: "board")
        let motherboard: FlowMotherboard = Motherboard(boards: [board])

        var completions: [Bool] = []
        motherboard.completionFlow("board").handle { completions.append($0) }

        board.complete(true)
        board.complete(true)

        XCTAssertTrue(motherboard.boards.isEmpty)
        XCTAssertEqual(completions, [true], "the second completion must not be delivered again")
    }

    func testCompleterOnAnAlreadyRemovedBoardIsANoOp() {
        let board = CountingBoard(identifier: "board")
        let motherboard: FlowMotherboard = Motherboard(boards: [board])

        var completions: [Bool] = []
        motherboard.completionFlow("board").handle { completions.append($0) }

        board.complete(true)
        motherboard.completer("board").complete(true)

        XCTAssertTrue(motherboard.boards.isEmpty)
        XCTAssertEqual(completions, [true])
    }

    func testBoardIsReleasedWhenCompletedBySibling() {
        let motherboard: FlowMotherboard = Motherboard(boards: [SingleBoard(identifier: "1"), ContiBoard(identifier: "2", motherboard: Motherboard())])
        weak var singleBoard = motherboard.boards.first { $0.identifier == "1" }
        weak var contiBoard = motherboard.boards.first { $0.identifier == "2" }

        XCTAssertNotNil(singleBoard)
        XCTAssertNotNil(contiBoard)

        // Board "2" completes board "1" through the shared motherboard, not by touching it.
        contiBoard?.completer("1").complete()
        XCTAssertNil(singleBoard)
        XCTAssertNotNil(contiBoard)
        XCTAssertEqual(motherboard.boards.map(\.identifier), ["2"])

        motherboard.completer("2").complete()
        XCTAssertNil(contiBoard)
        XCTAssertTrue(motherboard.boards.isEmpty)
    }

    /// A board that completes itself is released.
    func testBoardIsReleasedWhenItCompletesItself() {
        let motherboard: FlowMotherboard = Motherboard(boards: [SingleBoard(identifier: "1"), SingleBoard(identifier: "2")])
        weak var firstBoard = motherboard.boards.first { $0.identifier == "1" }
        weak var secondBoard = motherboard.boards.first { $0.identifier == "2" }

        XCTAssertNotNil(firstBoard)
        XCTAssertNotNil(secondBoard)

        firstBoard?.complete()

        XCTAssertNil(firstBoard)
        XCTAssertNotNil(secondBoard)
        XCTAssertEqual(motherboard.boards.map(\.identifier), ["2"])
    }

    func testActivateAllBoardsWithDefaultInputContinuesAfterMissingInput() {
        let firstBoard = LifecycleRecordingBoard(identifier: "1")
        let secondBoard = LifecycleRecordingBoard(identifier: "2")
        let thirdBoard = LifecycleRecordingBoard(identifier: "3")
        let motherboard: FlowMotherboard = Motherboard(boards: [firstBoard, secondBoard, thirdBoard])

        motherboard.activateAllBoards(
            withInputs: [
                BoardInput(target: firstBoard.identifier, input: "first"),
                BoardInput(target: thirdBoard.identifier, input: "third"),
            ],
            defaultInput: "default"
        )

        XCTAssertEqual(firstBoard.receivedInputs, ["first"])
        XCTAssertEqual(secondBoard.receivedInputs, ["default"])
        XCTAssertEqual(thirdBoard.receivedInputs, ["third"])
    }

    func testActivateAllBoardsWithoutDefaultInputContinuesAfterMissingInput() {
        let firstBoard = LifecycleRecordingBoard(identifier: "1")
        let secondBoard = LifecycleRecordingBoard(identifier: "2")
        let thirdBoard = LifecycleRecordingBoard(identifier: "3")
        let motherboard: FlowMotherboard = Motherboard(boards: [firstBoard, secondBoard, thirdBoard])

        motherboard.activateAllBoards(withInputs: [
            BoardInput(target: firstBoard.identifier, input: "first"),
            BoardInput(target: thirdBoard.identifier, input: "third"),
        ])

        XCTAssertEqual(firstBoard.receivedInputs, ["first"])
        XCTAssertEqual(secondBoard.receivedInputs.count, 1)
        XCTAssertNil(secondBoard.receivedInputs[0])
        XCTAssertEqual(thirdBoard.receivedInputs, ["third"])
    }

    /// `getBoard(identifier:)` is a lookup and must have no side effect.
    ///
    /// It used to produce and permanently install a board. With the default `NoBoardProducer` that
    /// means a single read of a mistyped identifier installs a placeholder `NoBoard`, which then
    /// shadows the real board forever — every later activation of that identifier finds the
    /// placeholder first and shows "Feature Not Found".
    func testGetBoardDoesNotInstallBoardForUnknownIdentifier() {
        let motherboard = Motherboard(boards: [SingleBoard(identifier: "known")])

        _ = motherboard.getBoard(identifier: "mistyped")

        XCTAssertEqual(
            motherboard.boards.map(\.identifier),
            ["known"],
            "A read path installed a placeholder board"
        )
    }

    /// The activation path still produces on demand — lazy registration must keep working.
    func testGetOrProduceBoardStillInstallsProducedBoard() {
        let producer = BoardProducer()
        producer.registerBoard("lazy") { identifier in
            SingleBoard(identifier: identifier)
        }
        let motherboard = Motherboard(boardProducer: producer)

        let produced = motherboard.getOrProduceBoard(identifier: "lazy")

        XCTAssertNotNil(produced)
        XCTAssertEqual(motherboard.boards.map(\.identifier), ["lazy"])
    }

    /// A gateway barrier that never completes must not retain its Motherboard.
    ///
    /// The pending activation closure captured `board` and `self` strongly, forming
    /// motherboard -> mainboard -> gatewayBarrierBoard -> pendingTask -> closure -> motherboard.
    func testStuckGatewayBarrierDoesNotRetainMotherboard() {
        let guardedID: BoardID = "guarded"

        weak var weakMotherboard: Motherboard?
        weak var weakGuardedBoard: GuardedBoard?

        autoreleasepool {
            let producer = BoardProducer()
            producer.registerGatewayBoard(guardedID) { identifier in
                StuckGatewayBoard(identifier: identifier)
            }

            let guardedBoard = GuardedBoard(identifier: guardedID)
            let motherboard = Motherboard(boardProducer: producer, boards: [guardedBoard])

            weakMotherboard = motherboard
            weakGuardedBoard = guardedBoard

            // The gateway never completes, so this activation stays pending forever.
            motherboard.activateBoard(identifier: guardedID, withOption: "payload")

            XCTAssertEqual(guardedBoard.activationCount, 0, "Gate is still pending")
        }

        XCTAssertNil(weakMotherboard, "Motherboard leaked through the pending gateway activation")
        XCTAssertNil(weakGuardedBoard, "Guarded board leaked through the pending gateway activation")
    }
}

@_spi(BoardPortDeclaration) @testable import Boardy
import XCTest

final class ResultBoardTests: XCTestCase {
    func testProgressKeepsTheTaskActiveUntilSuccess() throws {
        var callback: ResultTaskBoard<TestResultTaskBoardStringIO>.ExecutorCallback?
        let board = taskPort.makeBoard { id in
            ResultTaskBoard<TestResultTaskBoardStringIO>(identifier: id) { input, complete in
                XCTAssertEqual(input, "request")
                callback = complete
            }
        }
        let main = Motherboard(boards: [board])
        var events = [String]()
        let route = PortDestination(port: taskPort, mainboard: main)
        route.flow.handle { result in
            switch result {
            case let .progress(fraction): events.append("progress \(fraction)")
            case let .success(value): events.append(value)
            default: XCTFail("Unexpected task result")
            }
        }
        route.completion.handle { events.append($0 ? "completed" : "cancelled") }
        route.activation.activate(with: "request")
        let emit = try XCTUnwrap(callback)
        emit(.progress(fractionCompleted: 0.5))
        XCTAssertTrue(main.installedBoard(for: taskPort) === board)
        emit(.success("done"))
        emit(.success("duplicate"))
        XCTAssertEqual(events, ["progress 0.5", "done", "completed"])
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testFailureAndCancellationEachEndTheTaskOnce() {
        enum Failure: Error { case invalid }
        for cancel in [true, false] {
            let board = taskPort.makeBoard { id in
                ResultTaskBoard<TestResultTaskBoardStringIO>(identifier: id) { _, emit in
                    emit(cancel ? .cancel : .failure(Failure.invalid))
                    emit(.success("late"))
                }
            }
            let main = Motherboard(boards: [board])
            let route = PortDestination(port: taskPort, mainboard: main)
            var events = [String]()
            route.flow.handle { result in
                switch result {
                case .cancel: events.append("cancel")
                case .failure: events.append("failure")
                default: XCTFail("Unexpected task result")
                }
            }
            route.completion.handle { events.append($0 ? "done" : "stopped") }
            route.activation.activate(with: "request")
            XCTAssertEqual(events, [cancel ? "cancel" : "failure", "stopped"])
            XCTAssertTrue(main.boards.isEmpty)
        }
    }

    func testLateProgressAndSuccessCannotReachAReinstalledBoard() throws {
        var callbacks = [ResultTaskBoard<TestResultTaskBoardStringIO>.ExecutorCallback]()
        let board = taskPort.makeBoard { id in
            ResultTaskBoard<TestResultTaskBoardStringIO>(identifier: id) { _, emit in callbacks.append(emit) }
        }
        let main = Motherboard(boards: [board])
        var values = [String]()
        main.io(taskPort).flow.handle { result in
            switch result {
            case let .success(value): values.append(value)
            default: XCTFail("Stale progress reached the next request")
            }
        }
        main.io(taskPort).activation.activate(with: "first")
        let first = try XCTUnwrap(callbacks.first)
        first(.success("first"))
        main.addBoard(board)
        main.io(taskPort).activation.activate(with: "second")
        first(.progress)
        first(.success("stale"))
        XCTAssertTrue(main.installedBoard(for: taskPort) === board)
        let second = try XCTUnwrap(callbacks.last)
        second(.success("second"))
        XCTAssertEqual(values, ["first", "second"])
    }

    func testConcurrentActivationRunsTheExecutorExactlyOnce() {
        let lock = NSLock()
        var executions = 0

        // This executor never calls back, so the board stays active for the whole test.
        let board = ResultTaskBoard<TestResultTaskBoardIntIO>(identifier: "result-board-race") { _, _ in
            lock.lock()
            executions += 1
            lock.unlock()
        }

        DispatchQueue.concurrentPerform(iterations: 100) { _ in
            board.activate(with: 1)
        }

        XCTAssertEqual(executions, 1)
    }
}

private enum TestResultTaskBoardStringIO: ResultTaskIO {
    typealias Input = String
    typealias Output = BoardResult<String, Error>
    typealias Success = String
    typealias Failure = Error
}

private enum TestResultTaskBoardIntIO: ResultTaskIO {
    typealias Input = Int
    typealias Output = BoardResult<Int, Error>
    typealias Success = Int
    typealias Failure = Error
}

private let taskPort = BoardPort<TestResultTaskBoardStringIO>("result-board")

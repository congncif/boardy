@_spi(BoardPortDeclaration) @testable import Boardy
import XCTest

final class TaskBoardTests: XCTestCase {
    func testOverlappingRequestsStartOneTaskAndFinishInOrder() throws {
        var events = [String]()
        var finish: TaskBoard<TestTaskBoardStringIO>.ExecutorCompletion?
        let board = taskPort.makeBoard { id in
            TaskBoard<TestTaskBoardStringIO>(identifier: id) { _, input, completion in
                events.append("start \(input)")
                finish = completion
            } processingHandler: { board in
                events.append(board.isProcessing ? "busy" : "idle")
            } completionHandler: { _ in
                events.append("finished")
            }
        }
        let main = Motherboard(boards: [board])
        let route = PortDestination(port: taskPort, mainboard: main)
        route.flow.handle { events.append($0) }
        route.completion.handle { events.append($0 ? "success" : "failure") }

        for input in 1...3 { route.activation.activate(with: input) }
        XCTAssertEqual(events, ["busy", "start 1"])
        let complete = try XCTUnwrap(finish)
        complete(.success("result"))

        XCTAssertEqual(events, ["busy", "start 1", "result", "idle", "finished", "success"])
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testFailureNotifiesTheErrorHandlerAndCompletesWithoutOutput() {
        enum Failure: Error { case offline }
        var errors = [Failure]()
        let board = taskPort.makeBoard { id in
            TaskBoard<TestTaskBoardStringIO>(identifier: id, executor: { _, _, finish in
                finish(.failure(Failure.offline))
            }, errorHandler: { _, error in
                if let failure = error as? Failure { errors.append(failure) }
            })
        }
        let main = Motherboard(boards: [board])
        let route = PortDestination(port: taskPort, mainboard: main)
        var outcomes = [Bool]()
        route.flow.handle { _ in XCTFail("Failure emitted an output") }
        route.completion.handle { outcomes.append($0) }
        route.activation.activate(with: 1)
        XCTAssertEqual(errors, [.offline])
        XCTAssertEqual(outcomes, [false])
        XCTAssertTrue(main.boards.isEmpty)
    }

    func testDuplicateCompletionCannotFinishTheNextActivation() throws {
        var completions = [TaskBoard<TestTaskBoardIntIO>.ExecutorCompletion]()
        var successes = [Int]()
        let board = TaskBoard<TestTaskBoardIntIO>(identifier: "load", executor: { _, _, finish in
            completions.append(finish)
        }, successHandler: { _, output in successes.append(output) })

        board.activate(with: 1)
        let first = try XCTUnwrap(completions.first)
        first(.success(1))
        board.activate(with: 2)
        first(.success(99))

        XCTAssertTrue(board.isProcessing)
        XCTAssertEqual(successes, [1])
        let second = try XCTUnwrap(completions.last)
        second(.success(2))
        XCTAssertEqual(successes, [1, 2])
        XCTAssertTrue(board.isCompleted)
    }

    func testConcurrentActivationRunsTheExecutorExactlyOnce() {
        let lock = NSLock()
        var executions = 0

        // This executor never calls its completion, so the slot stays claimed for the whole test
        // and every activation after the first one must be rejected.
        let board = TaskBoard<TestTaskBoardIntIO>(identifier: "task-board-race") { _, _, _ in
            lock.lock()
            executions += 1
            lock.unlock()
        }

        DispatchQueue.concurrentPerform(iterations: 100) { _ in
            board.activate(with: 1)
        }

        XCTAssertEqual(executions, 1)
        XCTAssertTrue(board.isProcessing)
    }

    /// The counter must also survive concurrent release. Each executor completion decrements it,
    /// and a lost decrement would strand the board in `isProcessing` forever.
    func testConcurrentCompletionReturnsTheBoardToIdle() throws {
        var completions: [(Result<Int, Error>) -> Void] = []
        let lock = NSLock()

        let board = TaskBoard<TestTaskBoardIntIO>(identifier: "task-board-release") { _, _, completion in
            lock.lock()
            completions.append(completion)
            lock.unlock()
        }

        board.activate(with: 1)
        XCTAssertEqual(completions.count, 1)

        // The same completion delivered concurrently must not drive the counter below zero.
        let completion = try XCTUnwrap(completions.first)
        DispatchQueue.concurrentPerform(iterations: 50) { _ in
            completion(.success(1))
        }

        XCTAssertTrue(board.isCompleted)
        XCTAssertFalse(board.isProcessing)
    }
}

private enum TestTaskBoardStringIO: BoardIO {
    typealias Input = Int
    typealias Output = String
}

private enum TestTaskBoardIntIO: BoardIO {
    typealias Input = Int
    typealias Output = Int
}

private let taskPort = BoardPort<TestTaskBoardStringIO>("test-board")

@_spi(BoardPortDeclaration) @testable import Boardy
import XCTest

private final class BlockTaskEventRecorder {
    private let storage = Locked<[String]>([])

    var values: [String] {
        storage.withLock { $0 }
    }

    func append(_ value: String) {
        storage.withLock { $0.append(value) }
    }
}

private final class ControlledBlockTaskExecutor {
    typealias Completion = BlockTaskBoard<TestBlockIO>.ExecutorCompletion

    private struct Invocation {
        let input: String
        let completion: Completion
    }

    private struct State {
        var invocations: [Invocation] = []
        var cancellationCounts: [String: Int] = [:]
        var startObserver: ((String) -> Void)?
    }

    private let state = Locked(State())

    var executor: BlockTaskBoard<TestBlockIO>.Executor {
        { [weak self] _, input, completion in
            guard let self else { return .none }

            let observer = state.withLock { state -> ((String) -> Void)? in
                state.invocations.append(Invocation(input: input, completion: completion))
                return state.startObserver
            }
            observer?(input)

            return .default { [weak self] in
                self?.state.withLock { state in
                    state.cancellationCounts[input, default: 0] += 1
                }
            }
        }
    }

    var startedInputs: [String] {
        state.withLock { $0.invocations.map(\.input) }
    }

    func observeStarts(_ observer: @escaping (String) -> Void) {
        state.withLock { $0.startObserver = observer }
    }

    func cancellationCount(for input: String) -> Int {
        state.withLock { $0.cancellationCounts[input, default: 0] }
    }

    @discardableResult
    func complete(_ input: String, with result: Result<String, Error>) -> Bool {
        guard let completion = state.withLock({ state in
            state.invocations.last { $0.input == input }?.completion
        }) else {
            return false
        }
        completion(result)
        return true
    }
}

private enum BlockTaskTestError: Error {
    case failed
}

final class BlockTaskTests: XCTestCase {
    private let boardID = testBlockPort.id
    private let motherboard = Motherboard()

    func testGatewayPolicySurvivesTypedRegistration() {
        let executor = ControlledBlockTaskExecutor()
        for bypass in [true, false] {
            let registration = BoardRegistration(port: testBlockPort) { id in
                BlockTaskBoard<TestBlockIO>(identifier: id, executingType: .default,
                                            allowBypassGatewayBarrier: bypass, executor: executor.executor)
            }
            XCTAssertEqual(registration.make(for: testBlockPort)?.shouldBypassGatewayBarrier(), bypass)
        }
    }

    func testDuplicateCompletionDeliversSuccessAndTerminalSequenceOnce() {
        let executor = ControlledBlockTaskExecutor()
        let events = BlockTaskEventRecorder()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: executor.executor)
        motherboard.installBoard(board)

        motherboard.io(testBlockPort).flow.handle { output in
            events.append("output.\(output)")
        }
        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete")
        }

        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onSuccess { _, output in events.append("success.\(output)") }
            .onProcessing { _, processing in events.append("processing.\(processing)") }
            .onError { _, _ in events.append("error") }
            .onCompletion { _, status in
                events.append(status == .done ? "completion.done" : "completion.cancelled")
            }

        motherboard.io(testBlockPort).activation.activate(with: parameter)
        XCTAssertEqual(events.values, ["processing.true"])

        XCTAssertTrue(executor.complete("input", with: .success("output")))
        XCTAssertEqual(events.values, [
            "processing.true",
            "success.output",
            "output.output",
            "processing.false",
            "completion.done",
            "board.complete",
        ])

        XCTAssertTrue(executor.complete("input", with: .failure(BlockTaskTestError.failed)))
        XCTAssertEqual(events.values, [
            "processing.true",
            "success.output",
            "output.output",
            "processing.false",
            "completion.done",
            "board.complete",
        ])
    }

    func testFailurePreservesErrorProcessingCompletionAndBoardOrder() {
        let executor = ControlledBlockTaskExecutor()
        let events = BlockTaskEventRecorder()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: executor.executor)
        motherboard.installBoard(board)

        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete")
        }

        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onSuccess { _, _ in events.append("success") }
            .onProcessing { _, processing in events.append("processing.\(processing)") }
            .onError { _, _ in events.append("error") }
            .onCompletion { _, status in
                events.append(status == .done ? "completion.done" : "completion.cancelled")
            }

        motherboard.io(testBlockPort).activation.activate(with: parameter)
        XCTAssertTrue(executor.complete("input", with: .failure(BlockTaskTestError.failed)))

        let expectedEvents = [
            "processing.true",
            "error",
            "processing.false",
            "completion.done",
            "board.complete",
        ]
        XCTAssertEqual(events.values, expectedEvents)

        XCTAssertTrue(executor.complete("input", with: .success("late")))
        XCTAssertEqual(events.values, expectedEvents)
    }

    func testDirectCancellationInvokesRetainedCancelerAndIgnoresLateCompletion() {
        let executor = ControlledBlockTaskExecutor()
        let events = BlockTaskEventRecorder()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: executor.executor)
        motherboard.installBoard(board)

        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete")
        }

        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onSuccess { _, _ in events.append("success") }
            .onProcessing { _, processing in events.append("processing.\(processing)") }
            .onError { _, _ in events.append("error") }
            .onCompletion { _, status in
                events.append(status == .done ? "completion.done" : "completion.cancelled")
            }

        motherboard.io(testBlockPort).activation.activate(with: parameter)
        board.cancelPendingTasksIfNeeded()

        XCTAssertEqual(executor.cancellationCount(for: "input"), 1)
        XCTAssertEqual(events.values, [
            "processing.true",
            "processing.false",
            "completion.cancelled",
        ])

        XCTAssertTrue(executor.complete("input", with: .success("late")))
        XCTAssertEqual(executor.cancellationCount(for: "input"), 1)
        XCTAssertEqual(events.values, [
            "processing.true",
            "processing.false",
            "completion.cancelled",
        ])
    }

    func testLatestCancelsEveryOlderStartedTaskExactlyOnce() {
        let executor = ControlledBlockTaskExecutor()
        let firstStarted = expectation(description: "first started")
        let secondStarted = expectation(description: "second started")
        let thirdStarted = expectation(description: "third started")
        executor.observeStarts { input in
            switch input {
            case "first": firstStarted.fulfill()
            case "second": secondStarted.fulfill()
            case "third": thirdStarted.fulfill()
            default: break
            }
        }

        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .latest, executor: executor.executor)
        motherboard.installBoard(board)
        let statuses = Locked<[String: TaskCompletionStatus]>([:])

        func parameter(_ input: String) -> BlockTaskParameter<String, String> {
            BlockTaskParameter<String, String>(input: input)
                .onCompletion { status in statuses.withLock { $0[input] = status } }
        }

        motherboard.io(testBlockPort).activation.activate(with: parameter("first"))
        wait(for: [firstStarted], timeout: hangGuardTimeout)
        motherboard.io(testBlockPort).activation.activate(with: parameter("second"))
        wait(for: [secondStarted], timeout: hangGuardTimeout)
        motherboard.io(testBlockPort).activation.activate(with: parameter("third"))
        wait(for: [thirdStarted], timeout: hangGuardTimeout)
        XCTAssertTrue(executor.complete("third", with: .success("third")))

        XCTAssertEqual(statuses.withLock { $0["first"] }, .cancelled)
        XCTAssertEqual(statuses.withLock { $0["second"] }, .cancelled)
        XCTAssertEqual(statuses.withLock { $0["third"] }, .done)
        XCTAssertEqual(executor.cancellationCount(for: "first"), 1)
        XCTAssertEqual(executor.cancellationCount(for: "second"), 1)
        XCTAssertEqual(executor.cancellationCount(for: "third"), 0)
    }

    func testQueueStartsNextOnlyAfterCurrentTerminalTransition() {
        let executor = ControlledBlockTaskExecutor()
        let events = BlockTaskEventRecorder()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .queue, executor: executor.executor)
        motherboard.installBoard(board)

        func parameter(_ input: String) -> BlockTaskParameter<String, String> {
            BlockTaskParameter<String, String>(input: input)
                .onSuccess { _, output in events.append("success.\(input).\(output)") }
                .onCompletion { status in
                    events.append(status == .done ? "completion.\(input).done" : "completion.\(input).cancelled")
                }
        }

        motherboard.io(testBlockPort).activation.activate(with: parameter("first"))
        motherboard.io(testBlockPort).activation.activate(with: parameter("second"))
        XCTAssertEqual(executor.startedInputs, ["first"])

        XCTAssertTrue(executor.complete("first", with: .success("one")))
        XCTAssertEqual(executor.startedInputs, ["first", "second"])
        XCTAssertEqual(events.values, ["success.first.one", "completion.first.done"])

        XCTAssertTrue(executor.complete("second", with: .success("two")))
        XCTAssertEqual(events.values, [
            "success.first.one",
            "completion.first.done",
            "success.second.two",
            "completion.second.done",
        ])
    }

    func testQueueReentrantActivationDefersBoardCompletionUntilReentrantTaskFinishes() {
        let executor = ControlledBlockTaskExecutor()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .queue, executor: executor.executor)
        motherboard.installBoard(board)
        let completionCount = Locked(0)
        let statuses = Locked<[String: TaskCompletionStatus]>([:])

        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            completionCount.withLock { $0 += 1 }
        }

        let second = BlockTaskParameter<String, String>(input: "second")
            .onCompletion { status in statuses.withLock { $0["second"] = status } }
        let first = BlockTaskParameter<String, String>(input: "first")
            .onSuccess { [motherboard] _, _ in
                motherboard.io(testBlockPort).activation.activate(with: second)
            }
            .onCompletion { status in statuses.withLock { $0["first"] = status } }

        motherboard.io(testBlockPort).activation.activate(with: first)
        XCTAssertTrue(executor.complete("first", with: .success("first")))

        XCTAssertEqual(executor.startedInputs, ["first", "second"])
        XCTAssertEqual(statuses.withLock { $0["first"] }, .done)
        XCTAssertEqual(completionCount.withLock { $0 }, 0)

        XCTAssertTrue(executor.complete("second", with: .success("second")))
        XCTAssertEqual(statuses.withLock { $0["second"] }, .done)
        XCTAssertEqual(completionCount.withLock { $0 }, 1)
    }

    func testOnlyResultFansResultToPendingHandlersOnceInActivationOrder() {
        let executor = ControlledBlockTaskExecutor()
        let events = BlockTaskEventRecorder()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .onlyResult, executor: executor.executor)
        motherboard.installBoard(board)

        motherboard.io(testBlockPort).flow.handle { output in
            events.append("output.\(output)")
        }
        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete")
        }

        func parameter(_ input: String) -> BlockTaskParameter<String, String> {
            BlockTaskParameter<String, String>(input: input)
                .onSuccess { _, output in events.append("success.\(input).\(output)") }
                .onProcessing { _, processing in events.append("processing.\(input).\(processing)") }
                .onCompletion { status in
                    events.append(status == .done ? "completion.\(input).done" : "completion.\(input).cancelled")
                }
        }

        motherboard.io(testBlockPort).activation.activate(with: parameter("first"))
        motherboard.io(testBlockPort).activation.activate(with: parameter("second"))
        XCTAssertEqual(executor.startedInputs, ["first"])

        XCTAssertTrue(executor.complete("first", with: .success("shared")))
        XCTAssertEqual(events.values, [
            "processing.first.true",
            "processing.second.true",
            "success.first.shared",
            "output.shared",
            "processing.first.false",
            "completion.first.done",
            "success.second.shared",
            "output.shared",
            "processing.second.false",
            "completion.second.done",
            "board.complete",
        ])

        XCTAssertTrue(executor.complete("first", with: .failure(BlockTaskTestError.failed)))
        XCTAssertEqual(events.values.count, 11)
    }

    func testConcurrentZeroIsClampedToOneAndDoesNotStall() {
        let executor = ControlledBlockTaskExecutor()
        let firstStarted = expectation(description: "first started")
        let secondStarted = expectation(description: "second started")
        executor.observeStarts { input in
            if input == "first" {
                firstStarted.fulfill()
            } else if input == "second" {
                secondStarted.fulfill()
            }
        }

        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .concurrent(max: 0), executor: executor.executor)
        motherboard.installBoard(board)
        let statuses = Locked<[String: TaskCompletionStatus]>([:])

        func parameter(_ input: String) -> BlockTaskParameter<String, String> {
            BlockTaskParameter<String, String>(input: input)
                .onCompletion { status in statuses.withLock { $0[input] = status } }
        }

        motherboard.io(testBlockPort).activation.activate(with: parameter("first"))
        motherboard.io(testBlockPort).activation.activate(with: parameter("second"))
        wait(for: [firstStarted], timeout: hangGuardTimeout)
        XCTAssertEqual(executor.startedInputs, ["first"])

        XCTAssertTrue(executor.complete("first", with: .success("first")))
        wait(for: [secondStarted], timeout: hangGuardTimeout)
        XCTAssertEqual(executor.startedInputs, ["first", "second"])
        XCTAssertTrue(executor.complete("second", with: .success("second")))

        XCTAssertEqual(statuses.withLock { $0["first"] }, .done)
        XCTAssertEqual(statuses.withLock { $0["second"] }, .done)
    }

    func testCancellationBeforeDirectCancelerInstallationWinsExactlyOnce() {
        typealias Completion = BlockTaskBoard<TestBlockIO>.ExecutorCompletion
        let enteredExecutor = DispatchSemaphore(value: 0)
        let allowCancelerReturn = DispatchSemaphore(value: 0)
        let completionStore = Locked<Completion?>(nil)
        let cancellationCount = Locked(0)
        let activationReturned = expectation(description: "activation returned")
        let events = BlockTaskEventRecorder()

        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: { _, _, completion in
            completionStore.withLock { $0 = completion }
            enteredExecutor.signal()
            XCTAssertEqual(allowCancelerReturn.wait(timeout: .now() + hangGuardTimeout), .success)
            return .default { cancellationCount.withLock { $0 += 1 } }
        })
        motherboard.installBoard(board)
        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onProcessing { processing in events.append("processing.\(processing)") }
            .onCompletion { status in
                events.append(status == .done ? "completion.done" : "completion.cancelled")
            }

        DispatchQueue.global().async {
            board.activate(with: parameter)
            activationReturned.fulfill()
        }
        XCTAssertEqual(enteredExecutor.wait(timeout: .now() + hangGuardTimeout), .success)

        board.cancelPendingTasksIfNeeded()
        XCTAssertEqual(events.values, ["processing.true", "processing.false", "completion.cancelled"])
        XCTAssertEqual(cancellationCount.withLock { $0 }, 0)

        allowCancelerReturn.signal()
        wait(for: [activationReturned], timeout: hangGuardTimeout)
        XCTAssertEqual(cancellationCount.withLock { $0 }, 1)

        completionStore.withLock { $0 }?(.success("late"))
        XCTAssertEqual(events.values, ["processing.true", "processing.false", "completion.cancelled"])
        XCTAssertEqual(cancellationCount.withLock { $0 }, 1)
    }

    func testCompletionBeforeDirectCancelerInstallationCompletesImmediatelyAndDiscardsCanceler() {
        typealias Completion = BlockTaskBoard<TestBlockIO>.ExecutorCompletion
        let executorEntered = DispatchSemaphore(value: 0)
        let allowCancelerReturn = DispatchSemaphore(value: 0)
        let completionStore = Locked<Completion?>(nil)
        let cancellationCount = Locked(0)
        let activationReturned = expectation(description: "activation returned")
        let events = BlockTaskEventRecorder()

        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: { _, _, completion in
            completionStore.withLock { $0 = completion }
            executorEntered.signal()
            XCTAssertEqual(allowCancelerReturn.wait(timeout: .now() + hangGuardTimeout), .success)
            return .default { cancellationCount.withLock { $0 += 1 } }
        })
        motherboard.installBoard(board)
        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete")
        }
        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onSuccess { _, output in events.append("success.\(output)") }
            .onProcessing { processing in events.append("processing.\(processing)") }
            .onCompletion { status in
                events.append(status == .done ? "completion.done" : "completion.cancelled")
            }

        DispatchQueue.global().async {
            board.activate(with: parameter)
            activationReturned.fulfill()
        }
        XCTAssertEqual(executorEntered.wait(timeout: .now() + hangGuardTimeout), .success)

        let completionDelivered = expectation(description: "completion delivered on main")
        DispatchQueue.main.async {
            completionStore.withLock { $0 }?(.success("input"))
            completionDelivered.fulfill()
        }
        wait(for: [completionDelivered], timeout: hangGuardTimeout)

        XCTAssertEqual(events.values, [
            "processing.true",
            "success.input",
            "processing.false",
            "completion.done",
            "board.complete",
        ])
        XCTAssertEqual(cancellationCount.withLock { $0 }, 0)

        allowCancelerReturn.signal()
        wait(for: [activationReturned], timeout: hangGuardTimeout)
        XCTAssertEqual(cancellationCount.withLock { $0 }, 0)
        XCTAssertEqual(events.values.last, "board.complete")
    }

    func testOperationCancellationBeforeCancelerInstallationInvokesCancelerAndFinishesOnce() {
        let enteredExecutor = DispatchSemaphore(value: 0)
        let allowCancelerReturn = DispatchSemaphore(value: 0)
        let cancellationCount = Locked(0)
        let startReturned = expectation(description: "operation start returned")
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: { _, _, _ in
            enteredExecutor.signal()
            XCTAssertEqual(allowCancelerReturn.wait(timeout: .now() + hangGuardTimeout), .success)
            return .default { cancellationCount.withLock { $0 += 1 } }
        })
        let operation = BlockTaskExecutionOperation(taskID: "task", input: "input", taskBoard: board)

        DispatchQueue.global().async {
            operation.start()
            startReturned.fulfill()
        }
        XCTAssertEqual(enteredExecutor.wait(timeout: .now() + hangGuardTimeout), .success)

        operation.cancel()
        operation.cancel()
        XCTAssertTrue(operation.isCancelled)
        XCTAssertTrue(operation.isFinished)
        XCTAssertEqual(cancellationCount.withLock { $0 }, 0)

        allowCancelerReturn.signal()
        wait(for: [startReturned], timeout: hangGuardTimeout)
        XCTAssertEqual(cancellationCount.withLock { $0 }, 1)
        XCTAssertTrue(operation.isFinished)
    }

    func testBlockTaskPortUsesControlledExecutor() {
        let executor = ControlledBlockTaskExecutor()
        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: executor.executor)
        motherboard.installBoard(board)
        let result = Locked<String?>(nil)
        let completionCount = Locked(0)

        motherboard.io(testBlockPort).flow.handle { value in
            result.withLock { $0 = value }
        }
        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            completionCount.withLock { $0 += 1 }
        }

        motherboard.io(testBlockPort).activation.activate(with: .init(input: "input"))
        XCTAssertEqual(executor.startedInputs, ["input"])
        XCTAssertTrue(executor.complete("input", with: .success("output")))

        XCTAssertEqual(result.withLock { $0 }, "output")
        XCTAssertEqual(completionCount.withLock { $0 }, 1)
    }

    func testTerminalSequenceStaysOnActivationExecutor() {
        let queue = DispatchQueue(label: "boardy.block-task.executor")
        let key = DispatchSpecificKey<String>()
        queue.setSpecific(key: key, value: "block-task-executor")
        let events = BlockTaskEventRecorder()
        let completionStore = Locked<BlockTaskBoard<TestBlockIO>.ExecutorCompletion?>(nil)
        let executorMarker = "block-task-executor"

        func marker() -> String {
            DispatchQueue.getSpecific(key: key) == executorMarker ? executorMarker : "other"
        }

        let board = BlockTaskBoard<TestBlockIO>(identifier: boardID, executingType: .default, executor: { _, _, completion in
            events.append("executor.\(marker())")
            completionStore.withLock { $0 = completion }
            return .default {}
        })
        motherboard.installBoard(board)

        motherboard.io(testBlockPort).flow.handle { output in
            events.append("output.\(output).\(marker())")
        }
        PortDestination(port: testBlockPort, mainboard: motherboard).completion.handle { _ in
            events.append("board.complete.\(marker())")
        }

        let parameter = BlockTaskParameter<String, String>(input: "input")
            .onSuccess { _, output in events.append("success.\(output).\(marker())") }
            .onProcessing { _, processing in events.append("processing.\(processing).\(marker())") }
            .onCompletion { _, status in
                let value = status == .done ? "done" : "cancelled"
                events.append("completion.\(value).\(marker())")
            }

        queue.sync {
            motherboard.io(testBlockPort).activation.activate(with: parameter)
            completionStore.withLock { $0 }?(.success("output"))
        }

        XCTAssertEqual(events.values, [
            "processing.true.block-task-executor",
            "executor.block-task-executor",
            "success.output.block-task-executor",
            "output.output.block-task-executor",
            "processing.false.block-task-executor",
            "completion.done.block-task-executor",
            "board.complete.block-task-executor",
        ])
    }
}

private enum TestBlockIO: BlockTaskIO {
    typealias Input = BlockTaskParameter<String, String>
    typealias Payload = String
    typealias Output = String
}

private let testBlockPort = BoardPort<TestBlockIO>("block-task")

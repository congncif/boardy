//
//  BarrierBoard.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 8/28/21.
//

import Foundation

public enum BarrierRequest<Value> {
    case wait((Value) -> Void)
    case overcome(Value)
    case cancel
}

public final class BarrierBoard<IO: BoardIO>: Board, TypedBoard
    where IO.Input == BarrierRequest<IO.Output>, IO.Command == Never, IO.Action == BoardFlowNoneAction {
    public typealias Process = (IO.Output) -> Void

    public func activate(with input: IO.Input) {
        switch input {
        case let .wait(process):
            appendProcess(process)
        case .cancel:
            clearProcesses()
            complete(false)
        case let .overcome(value):
            getProcesses().forEach { process in
                process(value)
            }
            sendOutput(value)
            clearProcesses()
            complete(true)
        }
    }

    // MARK: Processes holding

    private var processes: [Process] = []

    private let queue = DispatchQueue(label: "boardy.barrier-board.queue", attributes: .concurrent)

    private func appendProcess(_ process: @escaping Process) {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            self.processes.append(process)
        }
    }

    private func clearProcesses() {
        queue.async(flags: .barrier) { [weak self] in
            guard let self = self else { return }
            self.processes.removeAll()
        }
    }

    private func getProcesses() -> [Process] {
        queue.sync { processes }
    }

    public func shouldBypassGatewayBarrier() -> Bool {
        true
    }
}

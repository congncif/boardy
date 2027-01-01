//
//  MotherboardType+Activate.swift
//  Boardy
//
//  Created by FOLY on 10/24/20.
//

import Foundation

public extension MotherboardType {
    internal func activateBoard(identifier: BoardID, withOption option: Any?) {
        guard identifier.contract == nil, let board = getOrProduceBoard(identifier: identifier) else {
            DebugLog.logWarning(source: self, message: "Không thể phân giải board \(identifier) đúng hợp đồng")
            return
        }

        route(board, identifier: identifier, option: option)
    }

    internal func activatePort(_ id: BoardID, value: Any?, onDecision: ((Bool) -> Void)? = nil) {
        guard let contract = id.contract, contract.acceptsInput(value),
              let board = contract.resolve(id, on: self), id.acceptsBoard(board),
              board.delegate === self, boards.contains(where: { $0 === board }) else {
            onDecision?(false)
            return
        }
        route(board, identifier: id, option: value, onDecision: onDecision)
    }

    private func stillInstalled(_ board: any ActivatableBoard, at id: BoardID,
                                since installation: PortFlowStore.Installation?) -> Bool {
        guard id.contract != nil else { return true }
        guard board.delegate === self, id.acceptsBoard(board) else { return false }
        if let main = self as? Motherboard {
            return installation != nil && installation === main.portFlows.installation(of: board)
                && installation?.matches(id) == true
        }
        return boards.contains { $0 === board }
    }

    private func route(_ board: any ActivatableBoard, identifier: BoardID, option: Any?, onDecision: ((Bool) -> Void)? = nil) {
        let contract = board.identifier.contract ?? identifier.contract
        guard identifier.acceptsBoard(board),
              contract?.acceptsInput(option) != false else {
            DebugLog.logWarning(source: board, message: "BoardPort từ chối input không khớp hợp đồng")
            onDecision?(false)
            return
        }

        guard !board.identifier.isGateway else {
            performActivation(of: board, withOption: option, onDecision: onDecision)
            return
        }

        let installation = (self as? Motherboard)?.portFlows.installation(of: board)
        let gatewayBoard = getGatewayBoard(identifier: identifier)
        guard stillInstalled(board, at: identifier, since: installation), !(gatewayBoard is RejectedGateway) else {
            onDecision?(false)
            return
        }
        if board.shouldBypassGatewayBarrier() || gatewayBoard == nil {
            performActivation(of: board, withOption: option, onDecision: onDecision)
        } else {
            guard
                let gatewayBarrierBoard = gatewayBoard as? ActivatableBarrierBoard,
                let owner = self as? BarrierOwningMotherboard
            else {
                assertionFailure("‼️ A gateway barrier owner must conform to MotherboardType, BoardDelegate and FlowManageable")
                onDecision?(false)
                return
            }

            // Must not capture `self` or `board` strongly: a gateway that never completes keeps this
            // task queued forever, which would retain the whole motherboard graph.
            let pendingActivation: (Bool) -> Void = { [weak self, weak board] allowed in
                guard allowed, let self, let board, stillInstalled(board, at: identifier, since: installation) else {
                    onDecision?(false)
                    return
                }
                performActivation(of: board, withOption: option, onDecision: onDecision)
            }

            let boardInputModel = GatewayInputModel(identifier: identifier, option: option)
            if identifier.contract != nil {
                // A typed gateway can decide based on the input. Re-open it for
                // the next request only after this request has been resolved.
                let key = identifier.gateway
                owner.portFlows.enqueueGate(owner: owner, id: key, begin: { [weak owner, weak board] resolve in
                    guard let owner, let board, owner.stillInstalled(board, at: identifier, since: installation),
                          let gate = owner.getGatewayBoard(identifier: identifier) as? ActivatableBarrierBoard else { return resolve(false) }
                    let task = BarrierPendingTask(resolve: resolve, barrierOptionValue: boardInputModel,
                                                  ownerToken: gate.ownerToken(for: owner))
                    gate.activate(withOption: task)
                }, finish: pendingActivation)
                return
            }
            let pendingTask = BarrierPendingTask(
                resolve: pendingActivation,
                barrierOptionValue: boardInputModel,
                ownerToken: gatewayBarrierBoard.ownerToken(for: owner)
            )
            gatewayBarrierBoard.activate(withOption: pendingTask)
        }
    }

    internal func activateBoard(model: BoardInputModel) {
        activateBoard(identifier: model.identifier, withOption: model.option)
    }

    package func activateBoard(_ input: BoardInput<some Any>) {
        activateBoard(model: input)
    }

    /// Alias for the removeBoard(withIdentifier:) method. The board with identifier will be removed from active list.
    func deactivateBoard(identifier: BoardID) {
        removeBoard(withIdentifier: identifier)
    }
}

extension MotherboardType {
    /// Activates `board`, routing through its own activation barrier when it declares one.
    ///
    /// `board` is passed in rather than captured so that deferred callers (gateway barriers) can
    /// hold it weakly. See `activateBoard(identifier:withOption:)`.
    func performActivation(of board: ActivatableBoard, withOption option: Any?, onDecision: ((Bool) -> Void)? = nil) {
        let identifier = board.identifier
        let installation = (self as? Motherboard)?.portFlows.installation(of: board)
        guard stillInstalled(board, at: identifier, since: installation) else {
            onDecision?(false)
            return
        }
        let check: ActivationBarrier?
        if let typed = board as? any TypedBoard {
            check = typed.portBarrier(option)
        } else {
            check = board.activationBarrier(withOption: option)
        }
        guard stillInstalled(board, at: identifier, since: installation) else {
            onDecision?(false)
            return
        }
        guard let barrier = check else {
            DebugLog.logActivation(source: self, destination: board, data: option)
            onDecision?(true)
            board.activate(withOption: option)
            return
        }

        let barrierBoard = getBarrierBoard(barrier)

        DebugLog.logActivation(source: self, destination: barrierBoard, data: option)

        guard let owner = self as? BarrierOwningMotherboard else {
            assertionFailure("‼️ A barrier owner must conform to MotherboardType, BoardDelegate and FlowManageable")
            onDecision?(false)
            return
        }

        let pendingActivation: (Bool) -> Void = { [weak self, weak board] allowed in
            guard allowed, let self, let board, stillInstalled(board, at: identifier, since: installation) else {
                onDecision?(false)
                return
            }
            DebugLog.logActivation(source: self, destination: board, data: option)
            onDecision?(true)
            board.activate(withOption: option)
        }

        let pendingTask = BarrierPendingTask(
            resolve: pendingActivation,
            barrierOptionValue: barrier.option.value,
            ownerToken: barrierBoard.ownerToken(for: owner)
        )

        barrierBoard.activate(withOption: pendingTask)
    }

    func getBarrierBoard(_ barrierActivation: ActivationBarrier) -> ActivatableBarrierBoard {
        let identifier = barrierActivation.barrierIdentifier
        if let installedBoard = boards.first(where: { $0.identifier == identifier }) {
            guard let barrierBoard = installedBoard as? ActivatableBarrierBoard else {
                preconditionFailure("A non-barrier board is installed with barrier identifier \(identifier)")
            }
            return barrierBoard
        }

        return ActivationBarrierFactory.makeBarrierBoard(
            barrierActivation,
            identifier: identifier
        )
    }
}

// Only Boardy's gateway adapter may unwrap a typed request. Custom raw
// gateway boards receive the address without the payload or binding.
protocol PortGatewayReceiver: ActivatableBoard {}

struct GatewayInputModel: BoardInputModel {
    var identifier: BoardID
    var option: Any?
}

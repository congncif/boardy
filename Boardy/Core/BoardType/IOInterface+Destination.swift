import Foundation

// MARK: - Detached stand-ins

/// Answers every identifier with a board that does nothing.
///
/// A detached motherboard must not fall back to `NoBoardProducer`: that answers with a ``NoBoard``,
/// which presents a "feature not found" alert and traps in DEBUG when it has no context. Sending
/// through a dead destination should be silent, not fatal.
private final class InertBoard: Board, ActivatableBoard {
    func receiveActivation(_: BoardDelivery) {}
}

private final class InertBoardProducer: ActivatableBoardProducer {
    func produceBoard(identifier: BoardID) -> ActivatableBoard? {
        InertBoard(identifier: identifier)
    }

    func produceGatewayBoard(identifier _: BoardID) -> ActivatableBoard? {
        nil
    }

    func matchBoard(withIdentifier _: BoardID, to anotherIdentifier: BoardID) -> ActivatableBoard? {
        InertBoard(identifier: anotherIdentifier)
    }
}

package enum DetachedDestination {
    static let boardIdentifier: BoardID = "boardy.detached-destination-source"

    /// Stand-in source for a destination whose board is gone. It has no motherboard, so anything
    /// sent through it goes nowhere.
    package static func makeBoard() -> ActivatableBoard {
        InertBoard(identifier: boardIdentifier)
    }

    /// Stand-in for a destination whose motherboard is gone.
    package static func makeMotherboard() -> FlowMotherboard {
        Motherboard(identifier: boardIdentifier, boardProducer: InertBoardProducer())
    }
}

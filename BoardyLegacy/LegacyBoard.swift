import Boardy

/// Adapter cho board v1 tự xử lý payload. Client mới dùng GuaranteedBoard.
public protocol LegacyActivatableBoard: ActivatableBoard {
    func activate(withOption option: Any?)
}

public extension LegacyActivatableBoard {
    func receiveActivation(_ delivery: BoardDelivery) {
        guard let option = delivery.legacyActivation(for: self) else { return }
        activate(withOption: option)
    }
}

public protocol LegacyInteractableBoard: LegacyActivatableBoard, InteractableBoard {
    func interact(command: Any?)
}

public extension LegacyInteractableBoard {
    func receiveCommand(_ delivery: BoardDelivery) {
        guard let command = delivery.legacyCommand(for: self) else { return }
        interact(command: command)
    }
}

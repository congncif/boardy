import Boardy
import ___MODULE___
import UIKit

final class ___FEATURE___Board: ModernContinuableBoard, TypedBoard {
    typealias IO = ___FEATURE___IO

    private let builder: ___FEATURE___Buildable
    private let dismissBus = Bus<(source: UIViewController, value: Void)>()

    init(identifier: BoardID, builder: ___FEATURE___Buildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
    }

    func activate(with input: IO.Input) {
        let screen = builder.build(withDelegate: self, input: input)
        dismissBus.connectDismissal(of: screen) { [weak self] _ in
            self?.sendOutput(())
            self?.complete(true)
        }
        motherboard.putIntoContext(screen)
        rootViewController.present(screen, animated: true)
    }
}

extension ___FEATURE___Board: ___FEATURE___ActionDelegate {
    func close(from source: ___FEATURE___UserInterface) {
        dismissBus.transport(input: (source, ()))
    }
}

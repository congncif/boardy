//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Boardy v2
//

import Boardy
import Foundation
import UIKit
import ___VARIABLE_interfaceModuleName___

final class ___VARIABLE_moduleName___Board: ModernContinuableBoard, TypedBoard {
    typealias IO = ___VARIABLE_moduleName___IO

    // MARK: Dependencies

    private let builder: ___VARIABLE_moduleName___Buildable

    init(identifier: BoardID, builder: ___VARIABLE_moduleName___Buildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with input: IO.Input) {
        let component = builder.build(withDelegate: self, input: input)
        let viewController = component.userInterface
        dismissBus.connect(target: viewController) { [weak self] target, event in
            guard target === event.source else { return }
            let isDone = event.isDone
            target.dismiss(animated: true) { [weak self] in
                self?.complete(isDone)
            }
        }
        motherboard.putIntoContext(viewController)
        rootViewController.present(viewController, animated: true)
    }

    // MARK: Private properties

    private let dismissBus = Bus<(source: ___VARIABLE_moduleName___UserInterface, isDone: Bool)>()
}

extension ___VARIABLE_moduleName___Board: ___VARIABLE_moduleName___Delegate {
    func loadData() {}

    func close(from source: ___VARIABLE_moduleName___UserInterface, isDone: Bool) {
        dismissBus.transport(input: (source, isDone))
    }

    func performCompletion(_ output: ___VARIABLE_moduleName___Output) {
        sendOutput(output)
    }
}

private extension ___VARIABLE_moduleName___Board {
    func registerFlows() {}
}

enum ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID, producer: ActivatableBoardProducer) -> ___VARIABLE_moduleName___Board {
        ___VARIABLE_moduleName___Board(identifier: identifier, builder: ___VARIABLE_moduleName___Builder(), producer: producer)
    }
}

extension ___VARIABLE_moduleName___BoardFactory {
    static func registration(producer: any ActivatableBoardProducer) -> BoardRegistration {
        BoardRegistration(port: .___VARIABLE_portName___) { id in
            make(identifier: id, producer: producer)
        }
    }
}

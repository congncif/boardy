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
        watch(content: component.controller)
        motherboard.putIntoContext(viewController)
        
        // Show content
        rootViewController.present(viewController, animated: true)

        // Connect event buses
        completeBus.connect(target: self) { target, isDone in
            target.rootViewController.dismiss(animated: true) { [weak target] in
                target?.complete(isDone)
            }
        }
    }

    // MARK: Private properties

    private let completeBus = Bus<Bool>()

    private var controller: ___VARIABLE_moduleName___Controllable? {
        lastAvailableWatchedContent()
    }
}

extension ___VARIABLE_moduleName___Board: ___VARIABLE_moduleName___Delegate {
    func loadData() {}

    func close(_ isDone: Bool) {
        completeBus.transport(input: isDone)
    }

    func performCompletion(_ isDone: Bool) {
        completeBus.transport(input: isDone)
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

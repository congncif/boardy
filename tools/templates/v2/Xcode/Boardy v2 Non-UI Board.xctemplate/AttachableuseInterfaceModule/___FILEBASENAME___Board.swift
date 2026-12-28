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

    private let builder: ___VARIABLE_moduleName___Buildable

    init(identifier: BoardID, builder: ___VARIABLE_moduleName___Buildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with input: IO.Input) {
        let controller = builder.build(withDelegate: self, input: input)
        let activationID = UUID()
        startBus.connect(target: controller) { target, requestedID in
            guard activationID == requestedID else { return }
            target.becomeActive()
        }
        attachObject(controller)
        startBus.transport(input: activationID)
    }

    // MARK: Private properties

    private let startBus = Bus<UUID>()
}

extension ___VARIABLE_moduleName___Board: ___VARIABLE_moduleName___Delegate {
    func performCompletion(_ isDone: Bool) {
        complete(isDone)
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

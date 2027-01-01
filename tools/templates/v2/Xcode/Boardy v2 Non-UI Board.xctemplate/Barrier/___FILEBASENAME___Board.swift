//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Boardy v2
//

import Boardy
import Foundation

typealias ___VARIABLE_moduleName___BarrierBoard = BarrierBoard<___VARIABLE_moduleName___IO>

enum ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID) -> BarrierBoard<___VARIABLE_moduleName___IO> {
        BarrierBoard<___VARIABLE_moduleName___IO>(identifier: identifier)
    }
}

extension ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID, producer: any ActivatableBoardProducer) -> BarrierBoard<___VARIABLE_moduleName___IO> {
        make(identifier: identifier)
    }
}

extension ___VARIABLE_moduleName___BoardFactory {
    static func registration(producer: any ActivatableBoardProducer) -> BoardRegistration {
        BoardRegistration(port: .___VARIABLE_portName___) { id in
            make(identifier: id, producer: producer)
        }
    }
}

//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Boardy v2
//

import Boardy
import Foundation
import ___VARIABLE_interfaceModuleName___

enum ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID, executingType: ExecutingType = .concurrent) -> BlockTaskBoard<___VARIABLE_moduleName___IO> {
        BlockTaskBoard<___VARIABLE_moduleName___IO>(identifier: identifier, executingType: executingType, executor: { board, input, completion in
            <#completion#>
            return .none
        })
    }
}

extension ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID, producer: any ActivatableBoardProducer) -> BlockTaskBoard<___VARIABLE_moduleName___IO> {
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

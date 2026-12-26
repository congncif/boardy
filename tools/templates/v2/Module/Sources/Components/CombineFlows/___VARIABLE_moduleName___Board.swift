//
//  RootBoard.swift
//  ___VARIABLE_moduleName___
//
//  Created by BOARDY on 10/22/21.
//  
//

import Boardy
import Foundation
import __DAD__

enum ___VARIABLE_moduleName___BoardFactory {
    static func make(identifier: BoardID, producer: ActivatableBoardProducer) -> FlowBoard<___VARIABLE_moduleName___IO> {
        FlowBoard<___VARIABLE_moduleName___IO>(identifier: identifier, producer: producer) { it in
            // <#register flows#>
        } flowActivation: { it, input in
            // <#activate#>
        }
    }
}

extension ___VARIABLE_moduleName___BoardFactory {
    static func registration(producer: any ActivatableBoardProducer) -> BoardRegistration {
        BoardRegistration(port: .___VARIABLE_portName___) { id in
            make(identifier: id, producer: producer)
        }
    }
}

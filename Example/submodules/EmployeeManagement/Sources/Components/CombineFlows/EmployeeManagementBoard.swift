//
//  RootBoard.swift
//  EmployeeManagement
//
//  Created by BOARDY on 10/22/21.
//
//

import Boardy
import EmployeeManagement
import Foundation

enum EmployeeManagementBoardFactory {
    typealias EmployeeManagementFlow = FlowBoard<EmployeeManagementIO>

    static func make(identifier: BoardID, producer: ActivatableBoardProducer) -> EmployeeManagementFlow {
        EmployeeManagementFlow(identifier: identifier, producer: producer) { _ in
            // <#register flows#>
        } flowActivation: { it, _ in
            it.motherboard.io(.employeeList).activation.activate()
        }
    }
}

//
//  EmployeeManagementIOInterface.swift
//  EmployeeManagement
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubEmployeeManagement: BoardID = "pub.mod.EmployeeManagement.EmployeeManagement"
}

public extension BoardPort where IO == EmployeeManagementIO {
    static var employeeManagement: BoardPort<EmployeeManagementIO> {
        .init(.pubEmployeeManagement)
    }
}

// MARK: - Interface

public typealias EmployeeManagementMainDestination = PortDestination<EmployeeManagementIO>

extension MotherboardType where Self: FlowManageable {
    func ioEmployeeManagement() -> EmployeeManagementMainDestination {
        EmployeeManagementMainDestination(port: .employeeManagement, mainboard: self)
    }
}

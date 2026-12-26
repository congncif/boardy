//
//  EmployeeListIOInterface.swift
//  EmployeeManagementPlugins
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let modEmployeeList: BoardID = "mod.EmployeeManagementPlugins.EmployeeList"
}

extension BoardPort where IO == EmployeeListIO {
    static var employeeList: BoardPort<EmployeeListIO> {
        .init(.modEmployeeList)
    }
}

// MARK: - Interface

typealias EmployeeListMainDestination = PortDestination<EmployeeListIO>

extension MotherboardType where Self: FlowManageable {
    func ioEmployeeList() -> EmployeeListMainDestination {
        EmployeeListMainDestination(port: .employeeList, mainboard: self)
    }
}

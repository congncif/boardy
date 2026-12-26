//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Boardy v2
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pub___VARIABLE_moduleName___: BoardID = "pub.mod.___TARGETNAME___.___VARIABLE_moduleName___"
}

public extension BoardPort where IO == ___VARIABLE_moduleName___IO {
    static var ___VARIABLE_portName___: BoardPort<___VARIABLE_moduleName___IO> {
        .init(.pub___VARIABLE_moduleName___)
    }
}

// MARK: - Interface

public typealias ___VARIABLE_moduleName___MainDestination = PortDestination<___VARIABLE_moduleName___IO>

public extension MotherboardType where Self: FlowManageable {
    func io___VARIABLE_moduleName___() -> ___VARIABLE_moduleName___MainDestination {
        ___VARIABLE_moduleName___MainDestination(port: .___VARIABLE_portName___, mainboard: self)
    }
}

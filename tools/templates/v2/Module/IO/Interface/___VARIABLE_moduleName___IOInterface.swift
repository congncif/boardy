//
//  ___VARIABLE_moduleName___IOInterface.swift
//  ___VARIABLE_moduleName___
//
//  Created by Boardy on 6/1/21.
//  Boardy v2
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pub___VARIABLE_moduleName___: BoardID = "pub.mod.___VARIABLE_moduleName___.default"
}

public extension BoardPort where IO == ___VARIABLE_moduleName___IO {
    static var ___VARIABLE_portName___: BoardPort<___VARIABLE_moduleName___IO> {
        .init(.pub___VARIABLE_moduleName___)
    }
}

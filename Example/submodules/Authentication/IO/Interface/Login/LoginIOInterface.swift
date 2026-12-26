//
//  LoginIOInterface.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubLogin: BoardID = "pub.mod.Authentication.Login"
}

public extension BoardPort where IO == LoginIO {
    static var login: BoardPort<LoginIO> {
        .init(.pubLogin)
    }
}

// MARK: - Interface

public typealias LoginMainDestination = PortDestination<LoginIO>

extension MotherboardType where Self: FlowManageable {
    func ioLogin() -> LoginMainDestination {
        LoginMainDestination(port: .login, mainboard: self)
    }
}

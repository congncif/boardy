//
//  AuthenticationIOInterface.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubAuthentication: BoardID = "pub.mod.Authentication.Authentication"
}

public extension BoardPort where IO == AuthenticationIO {
    static var authentication: BoardPort<AuthenticationIO> {
        .init(.pubAuthentication)
    }
}

// MARK: - Interface

public typealias AuthenticationMainDestination = PortDestination<AuthenticationIO>

extension MotherboardType where Self: FlowManageable {
    func ioAuthentication() -> AuthenticationMainDestination {
        AuthenticationMainDestination(port: .authentication, mainboard: self)
    }
}

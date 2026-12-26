//
//  LogoutIOInterface.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubLogout: BoardID = "pub.mod.Authentication.Logout"
}

public extension BoardPort where IO == LogoutIO {
    static var logout: BoardPort<LogoutIO> {
        .init(.pubLogout)
    }
}

// MARK: - Interface

public typealias LogoutMainDestination = PortDestination<LogoutIO>

extension MotherboardType where Self: FlowManageable {
    func ioLogout() -> LogoutMainDestination {
        LogoutMainDestination(port: .logout, mainboard: self)
    }
}

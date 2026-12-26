//
//  CurrentUserIOInterface.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 23/8/24.
//  Boardy 2.0
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubCurrentUser: BoardID = "pub.mod.Authentication.CurrentUser"
}

public extension BoardPort where IO == CurrentUserIO {
    static var currentUser: BoardPort<CurrentUserIO> {
        .init(.pubCurrentUser)
    }
}

// MARK: - Interface

public typealias CurrentUserMainDestination = PortDestination<CurrentUserIO>

extension MotherboardType where Self: FlowManageable {
    func ioCurrentUser() -> CurrentUserMainDestination {
        CurrentUserMainDestination(port: .currentUser, mainboard: self)
    }
}

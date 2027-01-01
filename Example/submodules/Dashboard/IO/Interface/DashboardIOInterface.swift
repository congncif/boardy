//
//  DashboardIOInterface.swift
//  Dashboard
//
//  Created by Boardy on 6/1/21.
//
//

@_spi(BoardPortDeclaration) import Boardy
import Foundation

// MARK: - ID

extension BoardID {
    static let pubDashboard: BoardID = "pub.mod.DashboardIO.default"
}

public extension BoardPort where IO == DashboardIO {
    static var dashboard: BoardPort<DashboardIO> {
        .init(.pubDashboard)
    }
}

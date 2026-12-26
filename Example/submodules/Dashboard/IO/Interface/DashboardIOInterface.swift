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

// MARK: - Interface

public typealias DashboardMainDestination = PortDestination<DashboardIO>

extension MotherboardType where Self: FlowManageable {
    func ioDashboard() -> DashboardMainDestination {
        DashboardMainDestination(port: .dashboard, mainboard: self)
    }
}

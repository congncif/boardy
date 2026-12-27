//
//  DashboardInOut.swift
//  Dashboard
//
//  Created by BOARDY on 6/1/21.
//
//

import Boardy
import Authentication
import Foundation

public enum DashboardIntent {
    case currentUserRequested(CurrentUserObserver?)
    case loginRequested
    case logoutRequested
    case employeeManagementRequested
}

public enum DashboardIO: BoardIO {
    public typealias Output = DashboardIntent
}

public typealias DashboardInput = DashboardIO.Input
public typealias DashboardOutput = DashboardIO.Output
public typealias DashboardParameter = DashboardInput

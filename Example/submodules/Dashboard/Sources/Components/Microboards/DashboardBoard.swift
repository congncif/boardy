//
//  DashboardBoard.swift
//  DashboardPlugins
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Authentication
import Boardy
import Dashboard
import Foundation
import UIKit

final class DashboardBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = DashboardIO

    // MARK: Dependencies

    private let builder: DashboardBuildable

    init(identifier: BoardID, builder: DashboardBuildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with _: IO.Input) {
        let component = builder.build(withDelegate: self)
        let viewController = component.userInterface
        motherboard.putIntoContext(viewController)

        let navigationController = UINavigationController(rootViewController: viewController)
        window.rootViewController = navigationController
    }
}

extension DashboardBoard: DashboardDelegate {
    func loadData(with listener: CurrentUserObserver?) {
        sendOutput(.currentUserRequested(listener))
    }

    func openLogin() {
        sendOutput(.loginRequested)
    }

    func doLogout() {
        sendOutput(.logoutRequested)
    }

    func openEmployeeManagement() {
        sendOutput(.employeeManagementRequested)
    }
}

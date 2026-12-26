//
//  EmployeeListBoard.swift
//  EmployeeManagementPlugins
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Authentication
import Boardy
import Foundation
import UIKit

final class EmployeeListBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = EmployeeListIO

    // MARK: Dependencies

    private let builder: EmployeeListBuildable

    init(identifier: BoardID, builder: EmployeeListBuildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with _: IO.Input) {
        let component = builder.build(withDelegate: self)
        let viewController = component.userInterface
        motherboard.putIntoContext(viewController)
        rootViewController.show(viewController, sender: self)
    }

    // MARK: Private properties
}

extension EmployeeListBoard: EmployeeListDelegate {
    func loadData() {}
}

private extension EmployeeListBoard {
    func registerFlows() {}
}

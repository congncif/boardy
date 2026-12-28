//
//  LoginBoard.swift
//  AuthenticationPlugins
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Authentication
import Boardy
import Foundation
import UIKit

final class LoginBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = LoginIO

    // MARK: Dependencies

    private let builder: LoginBuildable
    private let dismissBus = Bus<(source: LoginUserInterface, user: LoginOutput)>()

    init(identifier: BoardID, builder: LoginBuildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with _: IO.Input) {
        let component = builder.build(withDelegate: self)
        let viewController = component.userInterface
        dismissBus.connect(target: viewController) { [weak self] target, event in
            guard target === event.source else { return }
            let user = event.user
            target.dismiss(animated: true) { [weak self] in
                self?.sendOutput(user)
            }
        }
        motherboard.putIntoContext(viewController)
        rootViewController.present(viewController, animated: true)
    }

}

extension LoginBoard: LoginDelegate {
    func userDidLogin(_ user: LoginOutput, from source: LoginUserInterface) {
        dismissBus.transport(input: (source, user))
    }

    func loadData() {}
}

private extension LoginBoard {
    func registerFlows() {}
}

//
//  LogoutBoard.swift
//  AuthenticationPlugins
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Authentication
import Boardy
import Foundation
import UIKit

final class LogoutBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = LogoutIO

    private let authStateProvider: AuthStateUpdater

    init(identifier: BoardID, producer: ActivatableBoardProducer, authStateProvider: AuthStateUpdater) {
        self.authStateProvider = authStateProvider
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with _: IO.Input) {
        let alert = UIAlertController(title: nil, message: "Are you sure logout?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Log out", style: .destructive) { [weak self] _ in
            self?.authStateProvider.update(user: nil)
            self?.sendOutput(nil)
        })
        var presenter = rootViewController
        while let presented = presenter.presentedViewController { presenter = presented }
        presenter.present(alert, animated: true)
    }
}

private extension LogoutBoard {
    func registerFlows() {}
}

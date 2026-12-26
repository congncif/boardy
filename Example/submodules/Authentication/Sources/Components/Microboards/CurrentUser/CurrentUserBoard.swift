//
//  CurrentUserBoard.swift
//  AuthenticationPlugins
//
//  Created by NGUYEN CHI CONG on 29/6/24.
//  Boardy 2.0
//

import Authentication
import Boardy
import Foundation
import UIKit

final class CurrentUserBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = CurrentUserIO

    private let authStateProvider: AuthStateObservable

    init(identifier: BoardID, producer: ActivatableBoardProducer, authStateProvider: AuthStateObservable) {
        self.authStateProvider = authStateProvider
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(with input: IO.Input) {
        authStateProvider.addObserver(input)
    }
}

private extension CurrentUserBoard {
    func registerFlows() {}
}

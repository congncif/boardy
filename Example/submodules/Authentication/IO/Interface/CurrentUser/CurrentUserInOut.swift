//
//  CurrentUserInOut.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Boardy
import Foundation

public struct CurrentUserInput {
    public private(set) weak var observer: CurrentUserObserver?

    public init(observer: CurrentUserObserver?) {
        self.observer = observer
    }
}

public protocol CurrentUserObserver: AnyObject {
    func update(currentUser: User?)
}

public enum CurrentUserIO: BoardIO {
    public typealias Input = CurrentUserInput
}

public typealias CurrentUserOutput = CurrentUserIO.Output
public typealias CurrentUserParameter = CurrentUserInput

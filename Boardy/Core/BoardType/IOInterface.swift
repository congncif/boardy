//
//  IOInterface.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 6/9/21.
//

import Foundation

public protocol Completable {
    func complete(_ isDone: Bool)
}

// MARK: - Activate

public protocol BoardActivating {
    associatedtype Input

    func activate(with input: Input)
}

public extension BoardActivating where Input: ExpressibleByNilLiteral {
    func activate() {
        activate(with: nil)
    }
}

public extension BoardActivating where Input == Void {
    func activate() {
        activate(with: ())
    }
}

// MARK: - Interaction

public protocol BoardInteracting {
    associatedtype IncomeCommand

    func send(command: IncomeCommand)
}

public extension BoardInteracting where IncomeCommand == Void {
    func send() {
        send(command: ())
    }
}

public extension BoardInteracting where IncomeCommand: ExpressibleByNilLiteral {
    func send() {
        send(command: nil)
    }
}

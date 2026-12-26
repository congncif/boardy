//
//  ActivableBoardProducer.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 6/13/21.
//

import Foundation

public protocol ActivatableBoardProducer {
    func produceBoard<IO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)?
    func matchBoard<IO>(from source: BoardPort<IO>, to destination: BoardPort<IO>) -> (any TypedBoard<IO>)?
    func produceBoard(identifier: BoardID) -> ActivatableBoard?
    func produceGatewayBoard(identifier: BoardID) -> ActivatableBoard?
    func matchBoard(withIdentifier identifier: BoardID, to anotherIdentifier: BoardID) -> ActivatableBoard?
}

public extension ActivatableBoardProducer {
    func matchBoard(withIdentifier _: BoardID, to anotherIdentifier: BoardID) -> ActivatableBoard? {
        produceBoard(identifier: anotherIdentifier)
    }

    func produceGatewayBoard(identifier _: BoardID) -> ActivatableBoard? { nil }
}

@available(*, deprecated, renamed: "ActivatableBoardProducer", message: "The protocol was renamed to ActivatableBoardProducer to fix typo")
public typealias ActivableBoardProducer = ActivatableBoardProducer

public extension ActivatableBoardProducer {
    func produceBoard<IO>(for _: BoardPort<IO>) -> (any TypedBoard<IO>)? { nil }
    func matchBoard<IO>(from _: BoardPort<IO>, to _: BoardPort<IO>) -> (any TypedBoard<IO>)? { nil }
}

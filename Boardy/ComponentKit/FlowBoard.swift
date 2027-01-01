//
//  FlowBoard.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 6/20/21.
//

import Foundation

public protocol FlowingBoard: NormalBoard {
    var motherboard: FlowMotherboard { get }
}

open class FlowBoard<IO: BoardIO>: ModernContinuableBoard, TypedBoard, FlowingBoard {
    public typealias FlowRegistration = (FlowBoard<IO>) -> Void
    public typealias FlowActivation = (FlowBoard<IO>, IO.Input) -> Void
    public typealias FlowInteraction = (FlowBoard<IO>, IO.Command) -> Void

    private let flowActivation: FlowActivation
    private let flowRegistration: FlowRegistration
    private let flowInteraction: FlowInteraction
    private let allowBypassGatewayBarrier: Bool

    public init(identifier: BoardID,
                producer: ActivatableBoardProducer,
                allowBypassGatewayBarrier: Bool = true,
                flowRegistration: @escaping FlowRegistration,
                flowActivation: @escaping FlowActivation,
                flowInteraction: @escaping FlowInteraction) {
        self.flowActivation = flowActivation
        self.flowRegistration = flowRegistration
        self.flowInteraction = flowInteraction
        self.allowBypassGatewayBarrier = allowBypassGatewayBarrier
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    open func activate(with input: IO.Input) {
        flowActivation(self, input)
    }

    open func handle(command: IO.Command) {
        flowInteraction(self, command)
    }

    open func registerFlows() {
        flowRegistration(self)
    }

    open func shouldBypassGatewayBarrier() -> Bool {
        allowBypassGatewayBarrier
    }
}

public extension FlowBoard where IO.Command == Never {
    convenience init(identifier: BoardID, producer: ActivatableBoardProducer,
                     allowBypassGatewayBarrier: Bool = true,
                     flowRegistration: @escaping FlowRegistration,
                     flowActivation: @escaping FlowActivation) {
        self.init(identifier: identifier, producer: producer,
                  allowBypassGatewayBarrier: allowBypassGatewayBarrier,
                  flowRegistration: flowRegistration, flowActivation: flowActivation,
                  flowInteraction: { _, _ in })
    }
}

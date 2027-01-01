//
//  GatewayBarrierRegistration.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 23/12/24.
//

import Foundation

public final class GatewayBarrierRegistration {
    init(activation: @escaping (GatewayBarrierBoard, Any?) -> Void,
         flowRegistration: @escaping (GatewayBarrierBoard) -> Void) {
        self.activation = activation
        self.flowRegistration = flowRegistration
    }

    private(set) var route: BoardID?

    public static func register<IO>(for port: BoardPort<IO>,
                                    activation: @escaping (GatewayBarrierBoard, IO.Input) -> Void) -> GatewayBarrierRegistration {
        let registration = registerWithActivation { barrier, value in
            guard let request = value as? GatewayInputModel, port.id == request.identifier,
                  port.id.accepts(request.identifier), let input = request.option as? IO.Input else {
                barrier.complete(false)
                return
            }
            activation(barrier, input)
        }
        registration.route = port.id
        return registration
    }

    var activation: (GatewayBarrierBoard, Any?) -> Void
    var flowRegistration: (GatewayBarrierBoard) -> Void

    public static func registerWithActivation(_ activation: @escaping (_ barrier: GatewayBarrierBoard, _ option: Any?) -> Void) -> GatewayBarrierRegistration {
        GatewayBarrierRegistration(activation: activation, flowRegistration: { _ in })
    }

    public func withFlowRegistration(_ flowRegistration: @escaping (_ barrier: GatewayBarrierBoard) -> Void) -> Self {
        self.flowRegistration = flowRegistration
        return self
    }

    private static func makeExemptRegistration() -> GatewayBarrierRegistration {
        GatewayBarrierRegistration(activation: { barrier, _ in
            #if DEBUG
                print("⏩ [GatewayBarrierProxy] GatewayBarrier has been bypassed by \(barrier.identifier)")
            #endif
            barrier.complete(true)
        }, flowRegistration: { _ in })
    }

    public static var exempt: GatewayBarrierRegistration {
        makeExemptRegistration()
    }

    // `renamed:` is useless here: the fix-it it offers is this same identifier, which renders
    // identically to `exempt`. Spell out what is actually wrong instead.
    @available(*, deprecated, message: "This spelling contains a zero-width space (U+200B) and renders identically to `exempt`. Retype the call site as `exempt` — copying the text reproduces the invisible character.")
    public static var ​exempt: GatewayBarrierRegistration {
        exempt
    }
}

final class GatewayBarrierProxy: ContinuousBoard, PortGatewayReceiver, Completable {
    init(identifier: BoardID, boardProducer: any ActivatableBoardProducer, registration: GatewayBarrierRegistration) {
        self.registration = registration
        super.init(identifier: identifier, boardProducer: boardProducer)

        registration.flowRegistration(self)
    }

    let registration: GatewayBarrierRegistration

    func receiveActivation(_ delivery: BoardDelivery) {
        guard let option = delivery.take(self, .activation) else { return }
        if registration.route == nil, let request = option as? GatewayInputModel, request.identifier.contract != nil {
            // Legacy wildcard gates may decide by address, never inspect typed data.
            registration.activation(self, GatewayInputModel(identifier: BoardID(request.identifier.rawValue), option: nil))
        } else {
            registration.activation(self, option)
        }
    }
}

public typealias GatewayBarrierBoard = Completable & ContinuableBoard

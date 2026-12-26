//
//  BoardContainer.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 12/23/20.
//

import Foundation

extension BoardID {
    static let wildcard: BoardID = "*"

    var gateway: BoardID {
        appending("___GATEWAY___", separator: ".")
    }

    var isGateway: Bool {
        rawValue.hasSuffix(".___GATEWAY___")
    }
}

/// A dictionary-backed board producer, with bulk registration.
///
/// Prefer this over ``BoardProducer`` when many identifiers share one factory:
///
/// ```swift
/// container.registerBoards(.settings, .about, .help) { id in StaticPageBoard(identifier: id) }
/// ```
///
/// - Note: registering the same identifier twice **replaces** the existing factory — the opposite
///   of ``BoardProducer``, and of this type's own gateway registration. When a duplicate is
///   deliberate, use ``BoardDynamicProducer/registerBoard(_:replacingExisting:factory:)``.
public final class BoardContainer: BoardDynamicProducer {
    private var externalProducer: ActivatableBoardProducer?
    private var container: [BoardID: BoardRegistration] = [:]
    private var gatewayContainer: [BoardID: BoardConstructor] = [:]

    public init(externalProducer: ActivatableBoardProducer? = nil) {
        self.externalProducer = externalProducer
    }

    /// Registers `factory`, replacing any existing registration for `identifier`.
    ///
    /// This container has always replaced on duplicate registration, which is the opposite of
    /// `BoardProducer` and of this type's own gateway registration below. Neither is being
    /// changed; use `registerBoard(_:replacingExisting:factory:)` when the choice matters.
    public func registerBoard(_ identifier: BoardID, factory: @escaping BoardConstructor) {
        #if DEBUG
            if let index = container.index(forKey: identifier), container.keys[index].permitsReplacement {
                print("⚠️ [BoardContainer] Board with identifier \(identifier) is already registered. The existing factory is replaced. Use registerBoard(_:replacingExisting:factory:) to state which one you want.")
            }
        #endif

        registerBoard(identifier, replacingExisting: true, factory: factory)
    }

    public func registerBoard(_ identifier: BoardID, replacingExisting: Bool, factory: @escaping BoardConstructor) {
        guard identifier.contract == nil else { return }
        if let index = container.index(forKey: identifier) {
            guard replacingExisting, container.keys[index].permitsReplacement else { return }
            // Dictionary giữ key cũ khi chỉ thay value. Lưu cả hợp đồng mới khi nâng v1 lên v2.
            container.remove(at: index)
        }

        container[identifier] = BoardRegistration(identifier, constructor: factory)
    }

    public func registerBoards(_ identifiers: [BoardID], factory: @escaping BoardConstructor) {
        identifiers.forEach { identifier in
            registerBoard(identifier, factory: factory)
        }
    }

    public func registerBoards(_ identifiers: BoardID..., factory: @escaping BoardConstructor) {
        registerBoards(identifiers, factory: factory)
    }

    public func registerGatewayBoard(_ identifier: BoardID, factory: @escaping (BoardID) -> any ActivatableBoard) {
        let id = identifier.gateway

        if gatewayContainer[id] == nil {
            gatewayContainer[id] = factory
        } else {
            #if DEBUG
                if identifier == .wildcard {
                    print("⚠️ [GatewayBarrier] is already registered. The registration will be ignored.")
                } else {
                    print("⚠️ [GatewayBarrier] with identifier \(identifier) is already registered. The registration will be ignored.")
                }
            #endif
        }
    }

    @discardableResult
    public func register(_ registration: BoardRegistration) -> Bool {
        let id = registration.identifier
        if let existing = container[id] {
            guard existing.identifier.permitsReplacement, id.contract != nil else { return false }
            container.removeValue(forKey: id)
        }
        container[id] = registration
        return true
    }

    public func produceBoard<IO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        if let entry = container[port.id] { return entry.make(for: port) }
        guard let board = externalProducer?.produceBoard(for: port), port.id.acceptsBoard(board) else { return nil }
        return board
    }

    public func matchBoard<IO>(from source: BoardPort<IO>, to destination: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        if let target = container[destination.id], !target.matches(destination) { return nil }
        if let entry = container[source.id] { return entry.make(from: source, to: destination) }
        guard let board = externalProducer?.matchBoard(from: source, to: destination),
              destination.id.acceptsBoard(board) else { return nil }
        return board
    }

    public func produceBoard(identifier: BoardID) -> ActivatableBoard? {
        guard identifier.contract == nil else { return nil }
        if let index = container.index(forKey: identifier) {
            let stored = container.keys[index]
            guard stored.accepts(identifier) else { return nil }
            return identifier.validated(container.values[index].constructor(stored), registered: stored)
        }
        return identifier.validated(externalProducer?.produceBoard(identifier: identifier))
    }

    public func produceGatewayBoard(identifier: BoardID) -> (any ActivatableBoard)? {
        let id = identifier.gateway
        return if let boardFactory = gatewayContainer[id] {
            boardFactory(id)
        } else if let boardFactory = gatewayContainer[.wildcard.gateway] {
            boardFactory(id)
        } else if let board = externalProducer?.produceGatewayBoard(identifier: identifier) {
            board
        } else {
            nil
        }
    }

    public func matchBoard(withIdentifier identifier: BoardID, to anotherIdentifier: BoardID) -> ActivatableBoard? {
        guard identifier.contract == nil, anotherIdentifier.contract == nil,
              container[anotherIdentifier]?.identifier.contract == nil else { return nil }
        if let index = container.index(forKey: identifier) {
            let stored = container.keys[index]
            guard stored.accepts(identifier), stored.accepts(anotherIdentifier) else { return nil }
            return anotherIdentifier.validated(container.values[index].constructor(anotherIdentifier), registered: stored)
        }
        return anotherIdentifier.validated(externalProducer?.matchBoard(withIdentifier: identifier, to: anotherIdentifier), registered: identifier)
    }
}

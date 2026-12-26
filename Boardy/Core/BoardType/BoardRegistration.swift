//
//  BoardRegistration.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 6/13/21.
//

import Foundation

public typealias BoardConstructor = (BoardID) -> ActivatableBoard

/// A factory paired with the identifier it answers to.
///
/// - Important: equality and hashing use ``identifier`` alone, ignoring the constructor. Two
///   registrations for the same identifier are the same element to a `Set`, which is what makes
///   duplicate registration detectable — and what makes `Set.insert` keep the existing factory
///   rather than replace it.
public struct BoardRegistration: Hashable {
    public init(_ identifier: BoardID, constructor: @escaping (BoardID) -> ActivatableBoard?) {
        self.identifier = BoardID(identifier.rawValue)
        self.constructor = { requested in
            guard requested.contract == nil else { return nil }
            return constructor(requested)
        }
        typedFactory = nil
    }

    private let typedFactory: ((BoardID) -> (any ActivatableBoard)?)?

    init<B: TypedBoard>(instance: B, port: BoardPort<B.IO>) {
        identifier = port.id
        constructor = { _ in nil }
        typedFactory = { id in id == port.id ? instance : nil }
    }

    public init<IO, B: TypedBoard>(port: BoardPort<IO>, constructor: @escaping (BoardID) -> B) where B.IO == IO {
        identifier = port.id
        self.constructor = { _ in nil }
        typedFactory = { requested in BoardPort<IO>(requested).makeBoard(constructor) }
    }

    public func matches<IO>(_ port: BoardPort<IO>) -> Bool {
        identifier == port.id && identifier.accepts(port.id)
    }

    public func make<IO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        make(from: port, to: port)
    }

    public func make<IO>(from source: BoardPort<IO>, to destination: BoardPort<IO>) -> (any TypedBoard<IO>)? {
        guard matches(source), let board = typedFactory?(destination.id),
              destination.id.acceptsBoard(board) else { return nil }
        return destination.checked(board)
    }

    // Chỉ chính registration đã thêm (hoặc bản sao) mới gỡ được một port.
    private final class Key {}
    private let key = Key()

    func canRemove(_ stored: BoardRegistration) -> Bool {
        stored.identifier.contract == nil || key === stored.key
    }

    public let identifier: BoardID
    public let constructor: (BoardID) -> ActivatableBoard?

    public func hash(into hasher: inout Hasher) {
        hasher.combine(identifier)
    }

    public static func == (lhs: BoardRegistration, rhs: BoardRegistration) -> Bool {
        lhs.identifier == rhs.identifier
    }
}

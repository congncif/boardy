//
//  ActivatableBoard.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 3/18/20.
//

import Foundation
import UIKit

/// A board that can be started with an untyped option.
///
/// The motherboard delivers activation to this boundary. Use ``TypedBoard`` for a port.
/// ID-only boards can still adopt ``GuaranteedBoard`` or ``DedicatedBoard``.
public protocol ActivatableBoard: IdentifiableBoard, OriginalBoard, BoardRegistrationsConvertible {
    @_spi(BoardyBridge) func activationBarrier(withOption option: Any?) -> ActivationBarrier?
    func receiveActivation(_ delivery: BoardDelivery)
    func shouldBypassGatewayBarrier() -> Bool
}

public extension ActivatableBoard {
    func asBoardRegistrations() -> [BoardRegistration] {
        [BoardRegistration(identifier) { _ in self }]
    }

    func shouldBypassGatewayBarrier() -> Bool {
        false
    }
}

public extension ActivatableBoard {
    internal func activate(withOption option: Any?) {
        receiveActivation(BoardDelivery(value: option, recipient: self, channel: .activation))
    }

    internal func activate() {
        activate(withOption: nil)
    }

    func activationBarrier(withOption _: Any?) -> ActivationBarrier? {
        nil
    }
}

public typealias NormalBoard = ActivatableBoard & InstallableBoard

/// A gate that must complete before a board is activated.
///
/// Declare one from a board's `activationBarrier(withOption:)` and the motherboard installs a
/// barrier board in front of it: the activation is queued, the gate runs, and the queued work
/// proceeds only once the gate completes successfully.
///
/// ``ActivationBarrierScope`` decides whether the gate is shared across the whole app or only the
/// current motherboard; ``ActivationBarrierOption`` decides whether repeated activations share one
/// gate or each get their own.
public struct ActivationBarrier {
    let identifier: BoardID
    public let scope: ActivationBarrierScope
    public let option: ActivationBarrierOption

    private let unidentifiedIdentifier: BoardID?
    private let uniqueToken: BarrierValueToken?

    package init(
        identifier: BoardID,
        scope: ActivationBarrierScope,
        option: ActivationBarrierOption
    ) {
        self.identifier = identifier
        self.scope = scope
        self.option = option
        if case let .unique(value) = option {
            uniqueToken = BarrierValueToken.resolve(value)
        } else {
            uniqueToken = nil
        }

        if case let .unidentified(value) = option,
           value != nil,
           !(value is Void) {
            unidentifiedIdentifier = .random()
        } else {
            unidentifiedIdentifier = nil
        }
    }
}

/// Control lifecycle of Activation Barrier
public enum ActivationBarrierScope {
    /// Activation Barrier is created and lives on the current Mainboard
    case mainboard

    /// Activation Barrier is unique by identifier in whole the application
    case application
}

public extension ActivationBarrierScope {
    @available(*, deprecated, renamed: "mainboard", message: "Use .mainboard instead")
    static var inMain: ActivationBarrierScope { .mainboard }
    @available(*, deprecated, renamed: "application", message: "Use .application instead")
    static var global: ActivationBarrierScope { .application }
}

/// Enable identity Activation Barrier with the input option
public enum ActivationBarrierOption {
    /// Activation Barrier without input. This is default value.
    case void

    /// Reuse a barrier only for equal inputs, including when different inputs have the same hash.
    case unique(AnyHashable)

    /// Activation Barrier is always created with any input. When the input is `nil`, this option works similarly to `.none` option.
    case unidentified(Any?)

    var value: Any? {
        switch self {
        case .void:
            return ()
        case let .unique(value):
            return value
        case let .unidentified(value):
            return value
        }
    }
}

public extension ActivationBarrier {
    /// Identifier of the barrier board that guards this activation.
    ///
    /// Repeated reads of one barrier always agree, because the identity is fixed at `init`.
    ///
    /// Note that `.unidentified` gets one identity per `ActivationBarrier` *instance*, not per
    /// input value: two barriers built from the same input still differ, which is what "always
    /// created with any input" means. `.unique` and nil/void values can reuse application-scoped
    /// barriers.
    var barrierIdentifier: BoardID {
        var privateID = identifier.appending("___PRIVATE_BARRIER___")

        if let contract = identifier.contract { privateID = privateID.appending(String(describing: ObjectIdentifier(contract))) }

        switch option {
        case .void:
            break
        case .unique:
            if let uniqueToken {
                privateID = privateID.appending(uniqueToken.suffix)
                privateID.barrierToken = uniqueToken
            }
        case let .unidentified(value):
            if value == nil {
                privateID = privateID.appending("none")
            } else if value is Void {
                break
            } else if let unidentifiedIdentifier {
                privateID = privateID.appending(unidentifiedIdentifier.rawValue)
            }
        }

        return privateID
    }
}

/// Hashable values need not have unique hashes. Keep the identifier stable
/// across equivalent live barriers without retaining arbitrary inputs forever.
final class BarrierValueToken {
    let suffix = UUID().uuidString
    private let value: AnyHashable
    private init(_ value: AnyHashable) { self.value = value }

    private struct Reference {
        weak var token: BarrierValueToken?
    }

    private struct CachedBoard {
        weak var board: ActivatableBarrierBoard?
    }

    private let boards = Locked<[String: CachedBoard]>([:])

    func sharedBoard(for id: BoardID, make: () -> ActivatableBarrierBoard) -> ActivatableBarrierBoard {
        let candidate = make()
        return boards.withLock { entries in
            if let existing = entries[id.rawValue]?.board { return existing }
            entries[id.rawValue] = CachedBoard(board: candidate)
            return candidate
        }
    }

    private struct Tokens {
        var buckets = [Int: [Reference]]()
        var insertions = 0
    }

    private static let tokens = Locked(Tokens())

    static func resolve(_ value: AnyHashable) -> BarrierValueToken {
        let hash = value.hashValue
        // Run client equality outside the lock. Retry if another caller
        // inserted a token between taking the snapshot and publishing ours.
        while true {
            let live = tokens.withLock { $0.buckets[hash]?.compactMap(\.token) ?? [] }
            if let token = live.first(where: { $0.value == value }) { return token }
            let candidate = BarrierValueToken(value)
            let inserted = tokens.withLock { table -> Bool in
                let current = table.buckets[hash]?.compactMap(\.token) ?? []
                guard current.count == live.count else { return false }
                table.insertions += 1
                if table.insertions == 128 {
                    table.buckets = table.buckets.filter { $0.value.contains { $0.token != nil } }
                    table.insertions = 0
                }
                table.buckets[hash] = (live + [candidate]).map { Reference(token: $0) }
                return true
            }
            if inserted { return candidate }
        }
    }
}

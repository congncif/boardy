//
//  BoardID.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 2/26/21.
//

import Foundation

/// A board's address, as a string with a type around it.
///
/// Every route in the framework is keyed on a `BoardID`: which board to activate, which board a
/// flow listens to, which registration a producer answers with. The wrapper exists so those keys
/// cannot be confused with arbitrary strings, and so identifiers can be declared once and shared:
///
/// ```swift
/// extension BoardID {
///     static let checkout: BoardID = "checkout"
/// }
///
/// motherboard.activateBoard(identifier: .checkout, withOption: cart)
/// ```
///
/// String literals work directly (`let id: BoardID = "checkout"`), which is convenient in tests and
/// a typo risk in production code — prefer declared constants.
///
/// The framework reserves two suffixes and composes them onto your identifiers: `.___GATEWAY___`
/// for a board's gateway barrier and `___PRIVATE_BARRIER___` for an activation barrier. Do not
/// build identifiers containing them.
public struct BoardID: LosslessStringConvertible, ExpressibleByStringLiteral, Hashable, RawRepresentable {
    public typealias StringLiteralType = String

    public let rawValue: String

    // Hợp đồng đi cùng đường định tuyến. Hash và equality v1 vẫn theo rawValue.
    // Keep a unique barrier token alive while a pending task or its cached
    // board still uses this address. Public IDs still compare by rawValue.
    var barrierToken: BarrierValueToken?

    internal private(set) var contract: (any PortContract.Type)?

    func bound(to type: any PortContract.Type) -> BoardID {
        var copy = self
        copy.contract = type
        return copy
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }

    package var hasPortContract: Bool { contract != nil }

    // Một ID lấy từ board đã cài không trao quyền thay factory typed.
    var permitsReplacement: Bool { !hasPortContract }

    func acceptsBoard(_ board: any ActivatableBoard) -> Bool {
        let actual = board.identifier
        return (contract != nil || !(board is any TypedBoard)) && self == actual && accepts(actual)
            && (contract ?? actual.contract)?.acceptsBoard(board) != false
    }

    func validated(_ board: (any ActivatableBoard)?, registered: BoardID? = nil) -> (any ActivatableBoard)? {
        guard let board else { return nil }
        // Chỉ lookup v1 thuần mới hỗ trợ factory trả ID khác.
        guard let type = registered?.contract ?? contract ?? board.identifier.contract else { return board is any TypedBoard ? nil : board }
        guard acceptsBoard(board), board.identifier.accepts(bound(to: type)),
              type.acceptsBoard(board) else { return nil }
        return board
    }

    func matches(_ output: BoardOutputModel) -> Bool {
        self == output.identifier && accepts(output.identifier)
            && contract?.acceptsOutput(output.data) != false
    }

    func accepts(_ request: BoardID) -> Bool {
        contract == request.contract
    }

    public init(stringLiteral value: StringLiteralType) {
        rawValue = value
    }

    public init(_ description: String) {
        rawValue = description
    }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public var description: String {
        rawValue
    }

    public static func random() -> BoardID {
        BoardID(UUID().uuidString)
    }
}

extension BoardID: Equatable {
    public static func == (lhs: BoardID, rhs: BoardID) -> Bool {
        lhs.rawValue == rhs.rawValue
    }
}

// Overload the ~= operator to match a BoardID with a string.
public func ~= (pattern: BoardID, value: String) -> Bool {
    pattern.rawValue == value
}

public extension BoardID {
    func appending(_ tail: String, separator: String = ".") -> BoardID {
        BoardID(rawValue + separator + tail)
    }
}

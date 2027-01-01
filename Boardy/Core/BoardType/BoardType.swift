//
//  BoardType.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 10/26/20.
//

import Foundation
import UIKit

/// The receiving end of everything a board emits.
///
/// A board never talks to another board directly. It hands data to its delegate — in practice a
/// ``Motherboard`` — which matches the message against its registered flows and decides what
/// happens next. That indirection is what lets boards be composed without knowing about each other.
///
/// The delegate is held weakly by the board, and the motherboard sets itself as delegate when the
/// board is installed.
public protocol BoardDelegate: AnyObject {
    /// Nhận gói dữ liệu do runtime chuyển từ board phát.
    func receiveOutput(from board: IdentifiableBoard, delivery: BoardDelivery)
}

/// Nội dung được đóng gói bởi runtime. Client typed không có initializer hay quyền đọc payload.
public struct BoardDelivery {
    enum Channel { case activation, command, output, action, completion }

    private weak var recipient: AnyObject?
    private weak var source: AnyObject?
    let channel: Channel
    private let payload: Locked<Any??>
    private let installation: PortFlowStore.Installation?

    private static func binding(of board: AnyObject?) -> PortFlowStore.Installation? {
        guard let board = board as? any IdentifiableBoard, board.identifier.contract != nil,
              let main = board.delegate as? Motherboard else { return nil }
        return main.portFlows.installation(of: board)
    }

    init(value: Any?, recipient: AnyObject, channel: Channel, source: AnyObject? = nil) {
        self.recipient = recipient
        self.source = source
        self.channel = channel
        installation = Self.binding(of: source ?? recipient)
        payload = Locked(.some(value))
    }

    // Optional ngoài thể hiện quyền nhận. Optional trong giữ nguyên payload nil hợp lệ.
    func take(_ receiver: AnyObject, _ kind: Channel, from sender: AnyObject? = nil) -> Any?? {
        guard receiver === recipient, channel == kind else { return nil }
        switch kind {
        case .activation, .command:
            guard sender == nil else { return nil }
        case .output, .action, .completion:
            guard let sender, sender === source else { return nil }
        }
        if let installation {
            guard let board = (sender ?? receiver) as? any IdentifiableBoard,
                  installation.matches(board.identifier), installation === Self.binding(of: board) else { return nil }
        }
        return payload.withLock { slot in
            defer { slot = nil }
            return slot
        }
    }

    package func legacyActivation(for board: any ActivatableBoard) -> Any?? {
        guard board.identifier.contract == nil else { return nil }
        return take(board, .activation)
    }

    package func legacyCommand(for board: any InteractableBoard) -> Any?? {
        guard board.identifier.contract == nil else { return nil }
        return take(board, .command)
    }
}

internal extension BoardDelegate {
    func board(_ board: IdentifiableBoard, didSendData data: Any?) {
        receiveOutput(from: board, delivery: BoardDelivery(value: data, recipient: self, channel: .output, source: board))
    }
}

// MARK: - Board

/// A board's link to the object it was installed into.
///
/// The context is usually the `UIViewController` or `UIWindow` the board presents from. It is set
/// once, by whoever installs the board, and is what lets an otherwise stateless board reach UIKit.
public protocol OriginalBoard {
    /// System context which helps this Board access current state of system.
    var context: AnyObject? { get }

    /// Set context for this Board
    func putIntoContext(_ context: AnyObject)
}

/// The minimum a board must provide: a name to be addressed by, and somewhere to send output.
///
/// Everything the framework routes — activation, interaction, completion, flows — is keyed on
/// ``identifier``. Two boards with the same identifier cannot be installed in the same motherboard.
public protocol IdentifiableBoard: AnyObject, CustomDebugStringConvertible {
    /// Set by the motherboard when the board is installed. Held weakly.
    var delegate: BoardDelegate? { get set }

    /// The board's address within its motherboard. Stable for the board's lifetime.
    var identifier: BoardID { get }
}

public extension IdentifiableBoard {
    internal func emit(_ value: Any?, channel: BoardDelivery.Channel) {
        guard let delegate, let board = self as? any ActivatableBoard, identifier.contract?.acceptsBoard(board) == true else { return }
        delegate.receiveOutput(from: self, delivery: BoardDelivery(value: value, recipient: delegate, channel: channel, source: self))
    }

    /// Send a message with data attached (if available) to the motherboard.
    internal func sendToMotherboard(data: Any? = nil) {
        guard identifier.contract == nil else { return }
        DebugLog.logActivity(source: self, data: data)

        #if DEBUG
            if delegate == nil, !(self is MotherboardType) {
                print("⚠️ [\(String(describing: type(of: self)))] [\(#function)] [\(identifier)] sent a message with data \(String(describing: data)) to its Motherboard but it seems to have no Motherboards.")
            }
        #endif

        delegate?.board(self, didSendData: data)
    }

    /// Request the motherboard to activate another board.
    internal func nextToBoard(model: BoardInputModel) {
        sendToMotherboard(data: model)
    }

    package func nextToBoard<Input>(_ input: BoardInput<Input>) {
        nextToBoard(model: input)
    }

    /// Send a Broadcast action to all older motherboards in chain.
    internal func sendFlowAction(_ action: BoardFlowAction) {
        sendToMotherboard(data: action)
    }

    /// Interact with a brotherhood relationship board in same Motherboard.
    internal func interactWithOtherBoard(command: BoardCommandModel) {
        sendToMotherboard(data: command)
    }

    package func interactWithOtherBoard<Input>(_ input: BoardCommand<Input>) {
        interactWithOtherBoard(command: input)
    }

    /// Complete this board & ask to be removed.
    func complete(_ isDone: Bool = true) {
        if identifier.contract != nil { return emit(isDone, channel: .completion) }
        sendToMotherboard(data: CompleteAction(identifier: identifier, isDone: isDone))
    }

    var debugDescription: String {
        var desc = ""
        desc += "    🏝 [\(String(describing: type(of: self)))] ➤ \(identifier.rawValue)"
        if let motherboard = delegate as? IdentifiableBoard {
            desc += "    🌏 [\(String(describing: type(of: motherboard)))] ➤ \(motherboard.identifier.rawValue)"
        }
        return desc
    }
}

// MARK: - CompleteAction

package extension ActivatableBoard {
    func completeLegacyBoard(_ id: BoardID, isDone: Bool) {
        sendToMotherboard(data: CompleteAction(identifier: id, isDone: isDone))
    }
}

// Special action to indicate the board completed & should be removed.
package struct CompleteAction {
    package let identifier: BoardID
    package let isDone: Bool
}

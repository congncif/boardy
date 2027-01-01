// Chạy từng vi phạm hợp đồng trong một tiến trình Simulator riêng.
@_spi(BoardPortDeclaration) import Boardy
import BoardyLegacy
import UIKit

private final class RequiredTextBoard: Board, GuaranteedBoard, GuaranteedCommandBoard {
    typealias InputType = String
    typealias CommandType = Int
    private(set) var lastCommand: Int?
    func activate(withGuaranteedInput input: String) {}
    func interact(guaranteedCommand: Int) { lastCommand = guaranteedCommand }
}

private struct Output: BoardOutputModel {
    let identifier: BoardID = "probe"
    let data: Any? = 42
}

private enum ErasedIO: BoardIO {
    typealias Input = Any??
}

private enum ProbeIO: BoardIO {}
private enum AlternateIO: BoardIO {}
private final class ProbeBoard: Board, TypedBoard {
    typealias IO = ProbeIO
    func activate(with _: Void) {}
}

private let board = RequiredTextBoard(identifier: "probe")
switch CommandLine.arguments.last {
case "control":
    let port = BoardPort<ProbeIO>("checkout")
    let service = port.makeBoard { ProbeBoard(identifier: $0) }
    precondition(BoardPort<ProbeIO>(service.identifier) == port)
    let main = Motherboard(boards: [board])
    main.activation(board.identifier, with: String.self).activate(with: "valid")
    main.ioDestination(board.identifier).interaction(with: Int.self).send(command: 7)
    precondition(board.lastCommand == 7)
    precondition(board.serviceMap.mainboard === main) // expected-warning {{'serviceMap' is deprecated}}
    print("control passed")
    exit(0)
case "erased":
    _ = BoardPort<ErasedIO>("erased")
case "factory":
    _ = BoardPort<ProbeIO>("valid").makeBoard { _ in ProbeBoard(identifier: "other") }
case "reboundID":
    let service = BoardPort<ProbeIO>("checkout").makeBoard { ProbeBoard(identifier: $0) }
    _ = BoardPort<AlternateIO>(service.identifier)
case "wildcardID":
    _ = BoardPort<ProbeIO>("*")
case "gatewayID":
    _ = BoardPort<ProbeIO>("checkout.___GATEWAY___")
case "barrierID":
    _ = BoardPort<ProbeIO>("checkout.___PRIVATE_BARRIER___.session")
case "context":
    _ = board.rootViewController
case "releasedContext":
    autoreleasepool {
        let screen = UIViewController()
        board.putIntoContext(screen)
        precondition(board.rootViewController === screen)
    }
    precondition(board.context == nil)
    _ = board.rootViewController
case "rootlessWindow":
    let window = UIWindow()
    board.putIntoContext(window)
    withExtendedLifetime(window) { _ = board.rootViewController }
case "detachedView":
    let view = UIView()
    board.putIntoContext(view)
    withExtendedLifetime(view) { _ = board.window }
case "missingNavigation", "missingTabBar":
    let screen = UIViewController()
    board.putIntoContext(screen)
    withExtendedLifetime(screen) {
        if CommandLine.arguments.last == "missingNavigation" {
            _ = board.navigationController
        } else {
            _ = board.tabBarController
        }
    }
case "serviceMap":
    _ = board.serviceMap // expected-warning {{'serviceMap' is deprecated}}
case "input":
    let main = Motherboard(boards: [board])
    main.activation(board.identifier, with: Int.self).activate(with: 42)
case "legacyCommand":
    let main = Motherboard(boards: [board])
    main.ioDestination(board.identifier).interaction(with: String.self).send(command: "wrong")
case "flow":
    let flow = IDGenericBoardFlow<String>(matchedBoardIDs: ["probe"]) { _ in }
    flow.doNext(with: Output())
case "guaranteedFlow":
    let flow = BoardActivateFlow(matchedIdentifiers: ["probe"], guaranteedNextHandler: { (_: String) in })
    flow.doNext(with: Output())
default:
    exit(2)
}
exit(3)

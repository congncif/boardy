//
//  IOInterface+ComponentKit.swift
//  Boardy
//
//  Created by CONGNC7 on 18/05/2022.
//

import Boardy
import Foundation

public struct BlockTaskBoardActivation<In, Out>: BoardActivating {
    public typealias Input = BlockTaskParameter<In, Out>

    let destinationID: BoardID
    let source: ActivatableBoard

    public func activate(with input: BlockTaskParameter<In, Out>) {
        source.activation(destinationID, with: Input.self).activate(with: input)
    }

    public func activate(with input: In) {
        source.activation(destinationID, with: In.self).activate(with: input)
    }
}

public struct BlockTaskMainboardActivation<In, Out>: BoardActivating {
    public typealias Input = BlockTaskParameter<In, Out>

    let destinationID: BoardID
    let mainboard: MotherboardType

    /// Activate a board from its Motherboard
    public func activate(with input: Input) {
        mainboard.activation(destinationID, with: Input.self).activate(with: input)
    }

    public func activate(with input: In) {
        mainboard.activation(destinationID, with: In.self).activate(with: input)
    }
}

public extension ActivatableBoard {
    func blockActivation<Input, Output>(_ destinationID: BoardID, with _: BlockTaskParameter<Input, Output>.Type) -> BlockTaskBoardActivation<Input, Output> {
        BlockTaskBoardActivation(destinationID: destinationID, source: self)
    }
}

public extension MotherboardType {
    func blockActivation<Input, Output>(_ destinationID: BoardID, with _: BlockTaskParameter<Input, Output>.Type) -> BlockTaskMainboardActivation<Input, Output> {
        BlockTaskMainboardActivation(destinationID: destinationID, mainboard: self)
    }
}

public extension MainboardGenericDestination {
    var blockActivation: BlockTaskMainboardActivation<Input, Output> {
        mainboard.blockActivation(destinationID, with: BlockTaskParameter<Input, Output>.self)
    }
}

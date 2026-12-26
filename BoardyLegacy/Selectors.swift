import Boardy

public extension ActivatableBoard {
    func activation<Input>(_ destinationID: BoardID, with _: Input.Type) -> BoardActivation<Input> {
        BoardActivation(destinationID: destinationID, source: self)
    }

    func activation(_ destinationID: BoardID) -> BoardActivation<Any?> {
        activation(destinationID, with: Any?.self)
    }
}

public extension MotherboardType {
    func activation<Input>(_ destinationID: BoardID, with _: Input.Type) -> MainboardActivation<Input> {
        MainboardActivation(destinationID: destinationID, mainboard: self)
    }

    func activation(_ destinationID: BoardID) -> MainboardActivation<Any?> {
        activation(destinationID, with: Any?.self)
    }
}

public extension FlowManageable {
    func matchedFlow<Output>(_ identifier: BoardID, with _: Output.Type) -> FlowHandler<Output> {
        FlowHandler(matchedIdentifier: identifier, manager: self)
    }

    func matchedFlow(_ identifier: BoardID) -> FlowHandler<Any?> {
        matchedFlow(identifier, with: Any?.self)
    }

    func actionFlow<Action: BoardFlowAction>(_ identifier: BoardID, with _: Action.Type) -> ActionFlowHandler<Action> {
        ActionFlowHandler(matchedIdentifier: identifier, manager: self)
    }
}

public extension ActivatableBoard {
    func interaction<Input>(_ destinationID: BoardID, with _: Input.Type) -> BoardInteraction<Input> {
        BoardInteraction(destinationID: destinationID, source: self)
    }

    func interaction(_ destinationID: BoardID) -> BoardInteraction<Any?> {
        interaction(destinationID, with: Any?.self)
    }
}

public extension MotherboardType {
    func interaction<Input>(_ destinationID: BoardID, with _: Input.Type) -> MainboardInteraction<Input> {
        MainboardInteraction(destinationID: destinationID, mainboard: self)
    }

    func interaction(_ destinationID: BoardID) -> MainboardInteraction<Any?> {
        interaction(destinationID, with: Any?.self)
    }
}

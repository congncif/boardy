# Flows and board lifetime

[Feature index](../README.md) · [Create a board](../getting-started/adding-a-feature.md) · [Register a plugin](../getting-started/modules-and-plugins.md)

## Choose a connection

- Use `flow.handle` to inspect a result or choose a branch. Use `flow.addTarget` when the handler needs a receiving object.
- Use `flow.activate(_:where:)` to forward matching output to a compatible destination.
- Use `registerFlowSteps` for a fixed sequence and `registerCombinedFlow` to collect multiple sources.
- Use `flow.bind(to:)` with `Bus<Output>` to update a component. Use `flow.sendOutput(through:)` to forward a result through a parent board with the same output type.

## Sequential steps

These excerpts use the ports and factories in [PortChainTests](../../Example/Tests/PortChainTests.swift). The transformations follow `Int → String → Bool → Double`. Choose one wiring approach to avoid duplicate activations.

```swift
let chain = BoardPort.formatCount ->> .validateCount ->> .scoreCount
main.registerFlowSteps(chain)
main.io(.scoreCount).flow.handle { print($0) }
main.io(.formatCount).activation.activate(with: 42)
```

The result is `1.5`. Swift checks every edge. Registering the chain does not start the first step. To score only valid results, replace the chain with these two connections.

```swift
main.io(.formatCount).flow.activate(main.io(.validateCount).activation)
main.io(.validateCount).flow.activate(main.io(.scoreCount).activation, where: { $0 })
main.io(.formatCount).activation.activate(with: 42)
```

## Combining outputs

Subscribe before either source emits. In the same example, the handler receives `String` and `Bool` in argument order. Collecting values neither connects nor activates the sources.

```swift
main.registerCombinedFlow(BoardPort.formatCount.outputSpecification,
                          BoardPort.validateCount.outputSpecification) { text, valid in
    print(text, valid)
}
```

Preserve the collection strategy during migration. Test repeated values from one source before the next source emits. [CombinedFlowSpecificationTests](../../Example/Tests/CombinedFlowSpecificationTests.swift) covers ordering, latest values and different nominal services. Use port specifications together. Legacy specifications have separate overloads.

## Commands and actions

In [testActivationAndCommandReachDistinctOutputAndActionChannels](../../Example/Tests/PortTypeSafetyTests.swift), activation produces a string and a command produces an action. Register separate observers.

```swift
let io = main.io(.probe)
io.flow.handle { print($0) }
io.actionFlow.handle { print($0) }
io.activation.activate(with: 42)
io.interaction.send(command: true)
```

Send commands to an active board. Typed actions are scoped to the source ID. Review any observer that previously relied on legacy broadcasts.

## Lifetime and UI

- Retain the Motherboard for the duration of the workflow. Destinations hold weak references and become inert when their owner is released.
- Keep screen state in the controller. Register flows once per intended scope to avoid accumulating handlers on repeated activations.
- For a stateful board, send any final output before `complete()`. Removed boards can no longer deliver output to the Motherboard. See [LifecycleTests](../../Example/Tests/LifecycleTests.swift).
- Install the UI context at launch. [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift) places its controller in context before presentation. Perform UI updates and board or flow mutations on the main thread. See [execution rules](../reference/compatibility.md).

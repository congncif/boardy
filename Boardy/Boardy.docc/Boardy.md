# ``Boardy``

Coordinate workflows across iOS modules using typed contracts.

## Overview

A ``Board`` performs a step and emits a result. A ``Motherboard`` manages boards and connects their flows. Each feature declares a ``BoardPort`` with four channel types. Clients call through ``PortIO``. The registry resolves ``BoardID`` values at runtime.

This client receives a registered port and subscribes before activation.

```swift
import Boardy

func format<IO: BoardIO>(_ main: any FlowMotherboard, port: BoardPort<IO>) where IO.Input == Int, IO.Output == String {
    let io = main.io(port)
    io.flow.handle { print($0) }
    io.activation.activate(with: 42)
}
```

Retain the Motherboard for the lifetime of the flow. Change board and flow collections on the main thread. Output can arrive on the executor that completed the work. Move UIKit updates to the main thread.

## Topics

### Contracts and channels

- ``BoardPort``
- ``BoardIO``
- ``TypedBoard``
- ``PortIO``
- ``PortDestination``
- ``GuaranteedBoard``
- ``GuaranteedOutputSendingBoard``
- ``GuaranteedCommandBoard``
- ``GuaranteedActionSendingBoard``

### Orchestration and lifetime

- ``Board``
- ``Motherboard``
- ``BoardID``
- ``FlowManageable``
- ``PortFlow``
- ``BoardPortChain``
- ``Bus``
- ``BusCable``
- ``ModernContinuableBoard``
- ``ContinuableBoard``
- ``ContinuousBoard``

### Board creation and module assembly

- ``BoardProducer``
- ``BoardContainer``
- ``BoardDynamicProducer``
- ``BoardRegistration``
- ``NoBoard``
- ``TypedModuleBuilderPlugin``
- ``PluginLauncher``
- ``LauncherPlugin``
- ``ServiceMap``

### Tasks and activation checks

- ``TaskBoard``
- ``ResultTaskBoard``
- ``BlockTaskBoard``
- ``BarrierBoard``
- ``ActivationBarrier``
- ``GatewayBarrierRegistration``

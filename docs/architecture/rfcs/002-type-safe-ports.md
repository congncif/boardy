# RFC 002 · Type checking at the BoardPort boundary

> Historical design. [RFC 003](003-typed-board.md) replaces the four-argument port and structural factory checks with nominal service contracts.

**Decision.** Accept a source break in 2.0 to check callers and factories against one shared contract. Ordinary clients import Boardy and the IO module. See the [audit](../../reference/type-safety-audit.md) and [migration guide](../../migrations/2.0.md).

## Evidence behind the design

The initial prototype used Swift 6.4.4, Boardy 1.63.1 and Authentication built for the simulator. The proposed 2.0 declarations lived in a temporary file.

| Login experiment | Observation |
|---|---|
| Activate with `()` and then `42` | Void compiled. Int failed |
| Reselect Int through `MainboardGenericDestination` | Inherited generic activation allowed the incorrect call |
| Expose four properties via `some PortIO` | Reselection failed while valid calls compiled |
| Match input and output but use String and BoardFlowNoneAction for the other channels | The initial draft accepted the mismatch. Four generic equality constraints rejected it |
| Use an unlabeled overload | Swift reported a missing BoardID member. The `port:` label exposed the relevant type mismatch |

## Public interface

[BoardPort.swift](../../../Boardy/Core/BoardType/BoardPort.swift) defines the contract. Only IO declarations use `@_spi(BoardPortDeclaration) import Boardy`. The opaque result of `io(_:)` exposes the four channels of a `PortDestination` that holds the ID and references its owner weakly. PortActivation and PortFlow constrain payloads and forwarding. Migrated ServiceMap accessors use the same wrappers. See [LoginIOInterface](../../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift).

## Composition

[Flow.swift](../../../Boardy/Core/BoardType/Flow.swift) checks every adjacent output and input in `BoardPortChain<Input, Output>`. Registration converts the chain into IDFlowStep values. Silent control data retains its existing behavior.

[CombinedFlow.swift](../../../Boardy/Core/BoardType/CombinedFlow.swift) derives `GuaranteedOutputSpecifications<Output>` from `port.outputSpecification`. Existing overloads manage source order, collection strategy and runtime checks. Same-type steps can still be reversed. Use distinct domain types when their meanings differ.

## Registration before type erasure

[TypedModuleBuilderPlugin](../../../Boardy/ModulePlugin/ModulePlugin.swift) checks all four types before storing a closure returning `any ActivatableBoard`. Heterogeneous services can share one adapter type. Existing `apply(for:)` behavior preserves pluginDidLoad, component retention and the local producer.

[BoardRegistration](../../../Boardy/Core/BoardType/BoardRegistration.swift) applies the same constraints to children. A result builder may mix typed and legacy registrations. Typed factories return concrete boards. Keep the compatible initializer when a nil result must delegate to an external producer.

All three typed registration paths require the factory to preserve the requested ID, including aliases. A mismatch triggers a precondition in normal Debug and Release builds. The producer and container reject contract downgrades. Independent registries can still reuse strings. See [runtime rules](../../reference/runtime-contract.md#registry-and-delivery).

## Source checks

[Gate 5](../../reference/lint.md) checks migrated clients and imports. SwiftLint provides additional warnings based on the ID and port names visible to a module. Compiler constraints remain necessary.

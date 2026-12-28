# Adding a feature

[Bài thực hành thêm Review vào Checkout](workflow.md)

Start with the [standalone example](../README.md#quick-start) for a single board. For a UI module, define the contract before wiring the screen.

1. **Identify the data.** List the initial input, output, commands and events. [CurrentUserInput](../../Example/submodules/Authentication/IO/Interface/CurrentUser/CurrentUserInOut.swift) holds a weak observer. The caller must retain it to keep receiving updates.
2. **Create the IO interface.** Use a [v2 template](../reference/templates.md). Declare a unique internal ID beside the port. Expose every type in a public signature. Use `BoardPort<FeatureIO>` with a distinct `BoardIO` enum.
3. **Implement the board.** Adopt `TypedBoard` and set `typealias IO = FeatureIO`. In `activate(with:)`, call the builder and connect the delegate. Translate result callbacks into `sendOutput`. See [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift).
4. **Register the feature.** Choose a scope below. Connect [flows](../guides/flows-and-lifetime.md) before activation.
5. **Verify behavior.** Check the factory ID, recipient and delivery count. Add a [negative fixture](../../Example/Tests/CompileFailures/README.md) for likely mistakes.

## Choosing a producer

| Need | Assembly |
|---|---|
| Existing instance or test double | `Motherboard(boards: [board])` with runtime checks |
| Lazy creation in one scope | `BoardProducer()` and `registerBoard(port:factory:)` |
| Application with multiple modules | One `TypedModuleBuilderPlugin` per service |
| Child visible only to the parent | `BoardRegistration(port:constructor:)` inside `registrations` |
| Task or barrier with a wrapper input | [ComponentKit guidance](../guides/component-kit.md) |

For a custom producer, test wrong IDs, conflicting ownership and reentrant requests. See the [registry contract](../reference/runtime-contract.md) and [ProducerTests](../../Example/Tests/ProducerTests.swift).

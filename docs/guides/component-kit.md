# ComponentKit

Use `import Boardy` with the SwiftPM product or default pod. Choose a board according to how callers receive results.

| Type | Input → output | Example |
|---|---|---|
| `TaskBoard<IO>` | `I → O`, board-level task handling | [TaskBoardTests](../../Example/Tests/TaskBoardTests.swift) |
| `ResultTaskBoard<IO>` | `I → BoardResult<S, F>` | [ResultBoardTests](../../Example/Tests/ResultBoardTests.swift) |
| `BlockTaskBoard<IO>` | `BlockTaskParameter<I, O> → O`, per-call callbacks | [BlockTaskTests](../../Example/Tests/BlockTaskTests.swift) |
| `BarrierBoard<IO>` | `BarrierRequest<T> → T`, wait for a value | [BarrierTests](../../Example/Tests/BarrierTests.swift) |
| `FlowBoard<IO>` | Four channels with closure-based orchestration | [Module template](../reference/templates.md) |
| `AdapterBoard` | Map an existing board's input and output | [AdapterTests](../../Example/Tests/AdapterTests.swift) |

## Registering tasks and barriers

Every ComponentKit factory returns a concrete typed board. Register it through its port, including when the IO target is separate. Task and barrier contracts have no command or action. For ResultTaskBoard, conform to `ResultTaskIO` with `Success`, `Failure` and `Output = BoardResult<Success, Failure>`. For FlowBoard, supply `flowInteraction` unless `IO.Command == Never`. An AdapterBoard maps input and output explicitly and requires equal command and action types on both sides.

This example combines an internal IO declaration and its caller. `.wait` queues a callback, `.overcome` supplies a value and `.cancel` discards pending callbacks.

```swift
@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let readyValue: BoardID = "demo.readyValue"
}

enum ReadyIO: BoardIO {
    typealias Output = String
    typealias Input = BarrierRequest<Output>
}

extension BoardPort where IO == ReadyIO {
    static var readyValue: BoardPort<ReadyIO> { .init(.readyValue) }
}

func runBarrierDemo() {
    let producer = BoardProducer()
    producer.registerBoard(port: .readyValue) { BarrierBoard<ReadyIO>(identifier: $0) }
    let main = Motherboard(boardProducer: producer)
    let activation = main.io(.readyValue).activation
    activation.activate(with: .wait { print($0) })
    activation.activate(with: .overcome("OK"))
}
```

Completion removes the board. Reinstall a statically supplied board for a new cycle. In production, separate the caller from the declaration. For checks that govern another board's activation, see [Activation barriers](activation-barriers.md).

## BlockTaskBoard

The port takes the entire parameter object, even when the business input is a single integer.

```swift
import Boardy

enum LoadIO: BlockTaskIO {
    typealias Payload = Int
    typealias Output = String
    typealias Input = BlockTaskParameter<Payload, Output>
}

func load(_ main: any FlowMotherboard, port: BoardPort<LoadIO>) {
    let request = BlockTaskParameter<Int, String>(input: 42)
        .onSuccess { value in print(value) }
        .onError { error in print(error) }
    main.io(port).activation.activate(with: request)
}
```

Use `.latest` to cancel older tasks, `.queue` for serial execution or `.concurrent(max:)` to bound parallelism. Test cancellation and late completion. Callbacks may run off the main thread. Preserve the [executor contract](../reference/compatibility.md) when replacing `blockActivation`.

# Designing a workflow with Boardy

[Overview](../README.md) · [Feature index](../README.md) · [Migration](../migrations/2.0.md)

## Where should a decision live?

Consider an order form. The form knows whether an order is ready. A checkout feature knows how to collect payment. The product team decides whether a review step belongs between them. Each decision has a different owner.

If the form constructs the checkout controller, changing the sequence requires editing the form. If both screens expose contracts, the application can register the sequence once. It can later insert a review board whose input and output are both `Order`. The original screens stay unchanged. A test must still check that review actually occurs.

This separation also applies to a headless workflow. The following example turns an integer into text and checks that text. It uses the same connections as a UI flow and can run without a view controller.

## Two steps, one composition point

Place the declarations in `CountIOInterface.swift` in an iOS target linked to Boardy.

```swift
@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let renderCount: BoardID = "guide.renderCount"
    static let checkCount: BoardID = "guide.checkCount"
}

enum RenderCountIO: BoardIO {
    typealias Input = Int
    typealias Output = String
}

extension BoardPort where IO == RenderCountIO {
    static var renderCount: BoardPort<RenderCountIO> { .init(.renderCount) }
}

enum CheckCountIO: BoardIO {
    typealias Input = String
    typealias Output = Bool
}

extension BoardPort where IO == CheckCountIO {
    static var checkCount: BoardPort<CheckCountIO> { .init(.checkCount) }
}
```

Put the implementation and assembly in a second file. Each instance performs one transformation. Only `runCountFlow()` knows their order.

```swift
import Boardy

final class CountStep<IO: BoardIO>: Board, TypedBoard where IO.Command == Never {
    private let transform: (IO.Input) -> IO.Output

    init(_ id: BoardID, transform: @escaping (IO.Input) -> IO.Output) {
        self.transform = transform
        super.init(identifier: id)
    }

    func activate(with input: IO.Input) { sendOutput(transform(input)) }
}

func runCountFlow() {
    let producer = BoardProducer()
    producer.registerBoard(port: .renderCount) { id in
        CountStep<RenderCountIO>(id) { String($0) }
    }
    producer.registerBoard(port: .checkCount) { id in
        CountStep<CheckCountIO>(id) { $0 == "42" }
    }
    let main = Motherboard(boardProducer: producer)
    main.registerFlowSteps(BoardPort.renderCount ->> .checkCount)
    main.io(.checkCount).flow.handle { print($0) }
    main.io(.renderCount).activation.activate(with: 42)
}
```

Run on the main thread. The result is `true`. Change the first transformation to produce `"042"` and the result becomes `false`. The types still match. Reverse the two ports and Swift rejects the `Bool → Int` connection. [PortChainTests](../../Example/Tests/PortChainTests.swift) extends the example to three steps.

## Applying the same design to UI

In Example, [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift) handles a delegate event and starts Login through the mainboard. [LoginIOInterface](../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift) takes `Void` because the screen collects credentials. Its output is `User`. [AuthenticationLauncherPlugin](../../Example/submodules/Authentication/Sources/Integration/AuthenticationModulePlugin.swift) injects the authentication state provider at construction time.

This separates what a caller knows from how a feature is built. The caller still depends on the public IO contract. Changing `User` can affect consumers. Replacing the controller behind that contract can remain local.

## Choosing the scope

Keep view state in the controller or view model. Use a board when a step has an independent outcome. Use a nested Motherboard when several steps form one public operation. [EmployeeManagement](../../Example/submodules/EmployeeManagement/README.md) exposes the parent while keeping the list private.

A shared registry introduces runtime obligations. Choose stable IDs, install each service in the intended scope and test missing registrations. Keep a strong owner for asynchronous work. See [runtime guarantees](../reference/runtime-contract.md) and [flow lifetime](../guides/flows-and-lifetime.md).

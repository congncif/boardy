# Boardy 2.0

**A Swift framework for coordinating workflows across iOS modules.** Each feature owns its behavior. The application decides how features fit together.

[Installation](#installation) · [Quick start](#quick-start) · [Design](#design-principles) · [Migration from 1.x](docs/migrations/2.0.md) · [Examples by feature](docs/README.md)

## Installation

[Boardy 2.0.0](https://github.com/congncif/boardy/releases/tag/2.0.0) requires iOS 15 or later, UIKit, Xcode 27 or later, and Swift tools 6.4. Your app can use Swift 5 or Swift 6 language mode.

**Swift Package Manager (recommended).** In Xcode, choose **File → Add Package Dependencies…** and enter `https://github.com/congncif/boardy.git`. Select **Exact Version**, enter `2.0.0`, and add the `Boardy` product to your app target. SwiftPM resolves UIComposable automatically.

If you use `Package.swift`, add the following entry to the package’s `dependencies` array.

```swift
.package(url: "https://github.com/congncif/boardy.git", exact: "2.0.0")
```

Add `.product(name: "Boardy", package: "boardy")` to the `dependencies` array of [the target that uses Boardy](docs/getting-started/installation.md#packageswift).

**CocoaPods.** [CocoaPods Trunk is read-only](https://blog.cocoapods.org/CocoaPods-Specs-Repo/), so `pod 'Boardy'` resolves to a 1.x release. To install 2.0.0, add both lines below to your app target in the `Podfile`, run `pod install`, and open the resulting `.xcworkspace`.

```ruby
pod 'UIComposable/Core', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
pod 'Boardy', :git => 'https://github.com/congncif/boardy.git', :tag => '2.0.0'
```

You can also [install from the JSON podspecs attached to the release](docs/getting-started/installation.md#podspec-json).

**[Migrating from 1.x](docs/migrations/2.0.md).** Boardy 2.0 breaks source and binary compatibility. Update your code and rebuild all affected modules. Add `BoardyLegacy` 2.0.0 only to targets that still use the old API.

## Why Boardy?

Where should a user go after signing in? From a shopping cart, the next step might be checkout. From a protected link, it might be an employee record. Both paths need the same login screen. If that screen imports every possible destination, each new entry point changes the authentication module.

Boardy gives the decision a home. A **Board** performs one step and reports its outcome. A **flow** defines what follows. A **Motherboard** owns the participating boards, manages their lifetimes and dispatches their outputs to registered flows.

## Design principles

### Separate decisions that change independently

The way a user authenticates and the destination after authentication can change for different reasons. Draw the module boundary around the decision a feature owns. Login can replace its form with a different implementation while callers continue to receive a `User`. The application can change the route after login without editing that form.

This is an application of information hiding. David Parnas discusses how the choice of what to hide affects the flexibility of a system in [On the Criteria To Be Used in Decomposing Systems into Modules](https://doi.org/10.1145/361598.361623).

### Make dependencies explicit

Boardy takes two ideas from service-oriented design. Isolate implementation dependencies and agree on a common communication protocol. The hardware analogy gives the framework its name. A board connects through a defined interface, and the motherboard provides the connections. In Swift, a feature publishes a port, a plugin supplies an implementation and the application wires the flow.

These are **in-process modules**. They share an address space, a failure domain and an application release. Independent deployment, a defining property of [microservices as described by James Lewis and Martin Fowler](https://martinfowler.com/articles/microservices.html), lies outside Boardy's scope.

### Check both ends of the connection

In 1.x, a generated IOInterface could give a caller a typed destination while a factory registered by ID still supplied a board with a different contract. Boardy 2.0 binds each port to a named `BoardIO` contract. Two services with identical payload types still have distinct contracts. Swift checks the caller and the concrete factory against the same declaration. It also checks each output-to-input connection in a typed chain.

| Channel | Direction | Purpose |
|---|---|---|
| Input | Caller → board | Start the step |
| Output | Board → flow | Report a result |
| Command | Caller → active board | Request an operation during the step |
| Action | Board → observers | Report an event associated with the source port |

See [RFC 003](docs/architecture/rfcs/003-typed-board.md) for the contract and [verification results](docs/reference/type-safety-audit.md) for the checks. The registry still resolves IDs at runtime. Two steps that both accept `Void` can appear in the wrong business order and still compile. Test the route as well as the types.

## How the pieces fit together

```text
Entry point          Shared feature       Result       Continuation
Cart             ──► Login            ──► User     ──► Resume checkout
Protected link   ──► Login            ──► User     ──► Open employee record
```

Each row describes a separate journey. Register only the continuation that belongs to the active journey. Login has no dependency on either destination.

Keep boards stateless where possible. A board can build a controller, wire its delegate and translate events into outputs. The controller can use MVC, VIP, MVVM or SwiftUI. A nested Motherboard can coordinate several private steps behind a single public port.

The extra contract and registration code pays off when features are reused, workflows change independently or teams need to test routing without presenting UI. A purely local view update can stay in the controller. [Explore the design with a two-board example](docs/getting-started/introducing-boardy.md).

## Quick start

Create these two files in the same iOS target. This example uses the framework directly and requires no templates or Example modules.

**FormatIOInterface.swift** defines a service and its address. Only this file imports the declaration SPI. The default input and output are Void. The default command is Never and the default action is BoardFlowNoneAction.

```swift
@_spi(BoardPortDeclaration) import Boardy

enum FormatIO: BoardIO {
    typealias Input = Int
    typealias Output = String
}

extension BoardID {
    static var formatNumber: BoardID { "demo.formatNumber" }
}

extension BoardPort where IO == FormatIO {
    static var formatNumber: BoardPort<FormatIO> { .init(.formatNumber) }
}
```

**FormatBoard.swift** implements the contract and registers a concrete factory. Subscribe before activation because the board can emit synchronously.

```swift
import Boardy

final class FormatBoard: Board, TypedBoard {
    typealias IO = FormatIO

    func activate(with input: IO.Input) {
        sendOutput(String(input))
    }
}

func runFormatDemo() {
    let producer = BoardProducer()
    producer.registerBoard(port: .formatNumber) { id in FormatBoard(identifier: id) }
    let main = Motherboard(boardProducer: producer)
    let io = main.io(.formatNumber)
    io.flow.handle { print($0) }
    io.activation.activate(with: 42)
}
```

Call `runFormatDemo()` on the main thread. It prints `42`. Passing `"42"` fails at the call site. Changing the board's output type alone breaks the factory registration. For asynchronous work, retain the Motherboard for the lifetime of the flow. A destination holds a weak reference to it.

Use a typed `ComposableMotherboard` plugin to [display the output of `FormatBoard` in a UIComposable 2.0 feed](docs/guides/uicomposable.md).

## Calling a feature

In Example, install `AuthenticationLauncherPlugin` and provide a UI context before calling Login. The caller imports the IO module.

```swift
import Boardy
import Authentication

func startLogin(on main: any FlowMotherboard) {
    main.io(.login).flow.handle { user in print(user.username) }
    main.io(.login).activation.activate()
}
```

`main.io(port)` returns `some PortIO<IO>`. See [testActivationAndCommandReachDistinctOutputAndActionChannels](Example/Tests/PortTypeSafetyTests.swift) for `interaction.send(command:)` and `actionFlow.handle` alongside activation and output.

- [Create an iOS app with SwiftPM or CocoaPods](docs/getting-started/bootstrap.md) or [browse the tools reference](docs/reference/tools.md).
- [Create a module](docs/getting-started/modules-and-plugins.md) or [generate a scaffold](docs/reference/templates.md).
- [Dismiss a context or keep the source screen](docs/getting-started/workflow.md#quay-về-context-trước-hoặc-giữ-lại-màn-nguồn) or [run the `formSheet` sample on iPad](docs/getting-started/dismissal-sample.md).
- [Chain steps and combine outputs](docs/guides/flows-and-lifetime.md) or [access a workflow through BoardPort](docs/guides/board-port.md).
- [Review threading and runtime guarantees](docs/reference/compatibility.md).

## Example and verification

Open [BoardyExample.xcodeproj](Example/SwiftPM/BoardyExample.xcodeproj) and select **Boardy-Example-SPM**. The app resolves the local [Boardy package](Package.swift) and [feature package](Example/submodules/Package.swift) through SwiftPM. Run the default checks from the repository root with Xcode, Python 3, Git and an iPhone 17 simulator. Install SwiftLint for the lint suite.

```bash
bash tools/verify-boardy-v2.sh
python3 tools/verify-templates.py
```

[Testing guide](docs/reference/testing.md) · [CocoaPods compatibility](docs/reference/testing.md#cocoapods)

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)

Author: congncif · congnc.if@gmail.com

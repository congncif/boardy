# Boardy 2.0 compatibility

| Area | Contract |
|---|---|
| Platform | iOS 15+, UIKit, Xcode 27+, Swift tools 6.4 compiler, Swift 5 and Swift 6 language modes |
| SwiftPM | [Package.swift](../../Package.swift) exposes Boardy and BoardyLegacy. Boardy uses UIComposableCore from UIComposable 1.1.0 |
| CocoaPods | [Boardy](../../Boardy.podspec) and [BoardyLegacy](../../BoardyLegacy.podspec) are separate pods. Match their versions |
| Distribution | Build from source. A public swiftinterface alone omits package and SPI declarations |
| 1.x clients | Source and ABI changes require a rebuild. See [migration](../migrations/2.0.md) |

## Execution and lifetime

Call `addBoard`, `removeBoard`, `clearActiveBoards`, `registerFlow`, `removeFlow` and `resetFlows` on the main thread. Debug builds assert this requirement. Boardy leaves executor selection to callers and adds no automatic queue hop or framework-wide MainActor isolation.

Output may arrive on the executor that finished the work. Flow dispatch reads a snapshot. Move UIKit updates and board or flow mutations to the main thread. Preserve [BlockTaskBoard](../../Example/Tests/BlockTaskTests.swift) callback order and completion executor when migrating.

## Verification scope

The [verification script](../../tools/verify-boardy-v2.sh) runs the SwiftPM library and hosted Example tests on an iPhone 17 simulator. The deployment target is iOS 15.0. The SwiftPM smoke client builds in both Swift 5 and Swift 6 language modes. The [feature tests](../../Example/submodules/Tests/ExampleFeatureTests.swift) exercise six example modules and their resources. The CocoaPods workspace reuses both suites as a compatibility check. See [testing](testing.md).

[Release status](../../SUPPORT.md) · [Runtime contract](runtime-contract.md) · [Historical 1.x policy](api-stability-1x.md)

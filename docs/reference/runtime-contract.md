# Boardy 2.0 distribution and runtime contract

Boardy 2.0.0 and BoardyLegacy 2.0.0 target iOS 15 or later. Xcode 27 supplies the Swift 6.4 compiler. SwiftPM builds the framework in Swift 5 language mode and accepts clients in both Swift 5 and Swift 6 language modes.

| Module | Dependency | Scope |
|---|---|---|
| `Boardy` | [UIComposable 2.x, Core](compatibility.md#uicomposable-2x) | Ports, typed IO, flows, producers, plugins and runtime |
| `BoardyLegacy` | Matching Boardy version | `ServiceMap`, `link()`, selector và destination theo ID, completion, flow handler và callback v1 |

Boardy has no dependency on BoardyLegacy. The SwiftPM Example imports only the core product. The root test target and the secondary CocoaPods test target also exercise BoardyLegacy. Authentication, Dashboard and EmployeeManagement use Boardy directly.

Với [plugin UIComposable](../guides/uicomposable.md), `makePlugin` tạo liên kết tới một port. UIComposable gọi `activate(context:)` để bắt đầu nhận output và `deactivate()` để hủy observer. Chỉ plugin chuyển output từ background về MainActor. Các handler khác của cùng port vẫn chạy trên executor phát output.

## Installation from source

With SwiftPM, add this checkout as a local package. Select `Boardy` for ordinary targets and both products for transitional targets. Once published, resolve both products from the same package.

With CocoaPods, point both podspecs at the same checkout. The separate pod provides an independent import boundary.

```ruby
target 'App' do
  pod 'Boardy', :path => '../boardy'
  pod 'UIComposable/Core', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
end

target 'OldFeatureIO' do
  pod 'Boardy', :path => '../boardy'
  pod 'BoardyLegacy', :path => '../boardy'
end
```

## Migration boundary

New clients import Boardy and the feature IO module. Only port declarations need `@_spi(BoardPortDeclaration) import Boardy`. Keep IDs internal and access services through `main.io(.port)`.

The following transitional client explicitly imports both modules.

```swift
import Boardy
import BoardyLegacy

func runOldFeature(_ main: any FlowMotherboard, id: BoardID) {
    main.matchedFlow(id, with: String.self).handle { print($0) }
    main.activation(id).activate(with: "v1")
}
```

Use `LegacyActivatableBoard` for custom `activate(withOption:)` implementations and `LegacyInteractableBoard` for additional `interact(command:)` support. Follow the [migration checklist](../migrations/2.0.md) before removing the dependency.

## Source and ABI changes

Rebuild consumers. Raw protocol callbacks now use `BoardDelivery` through `receiveActivation`, `receiveCommand` and `receiveOutput`. Ordinary clients cannot construct or inspect the payload. BoardyLegacy accesses it through Swift package visibility. SwiftPM provides this boundary. The two podspecs set `-package-name BoardyRuntime` for library targets only.

Keep that flag out of applications. Do not import `BoardyBridge` or use `@testable` in production. Use `sendOutput` and typed activation in place of raw transport. A binary containing only the public swiftinterface lacks the package and SPI declarations required by this arrangement. The supported distribution model uses source.

## Service identity

A `BoardIO` enum defines one service. `BoardPort<IO>` binds its routing ID. A `TypedBoard` names the same IO through its associated type, and each typed factory must satisfy `B.IO == IO`. An alias uses the same IO with another address. Two independent services need distinct enums even if their payloads are identical. Ordinary callers use `main.io(.port)`. Port and `PortDestination` constructors stay behind `BoardPortDeclaration` SPI. See [RFC 003](../architecture/rfcs/003-typed-board.md).

## Registry and delivery

- A typed request never falls back to a raw factory. Legacy selectors and general flows cannot drive or observe a typed route. If both generations must interoperate, expose a separate adapter address and map the data explicitly.
- The built-in registry favors typed registrations over legacy registrations for the same ID in either order. A raw ID cannot replace a typed contract. To remove a registration, use the original registration or a copy. Equality and hashing still use the ID. Registry access exposes registrations, so these rules do not enforce authorization.
- A custom producer must return a compatible board with the requested identifier and no conflicting owner. The Motherboard validates the result before installation and rechecks the cache after the factory runs. A later valid request can retry. Alias targets must preserve the contract.
- PortFlowStore separates output, action and completion events. Owners reset their typed and raw handlers together. Typed actions reach observers of the matching ID and IO. Legacy broadcast remains available on the legacy path.
- A delivery can be consumed once by the intended object on the intended channel. Output also checks source identity. Copying a delivery does not grant another consumption. A nil payload remains valid.

The built-in Motherboard snapshots the address at installation. Removing and reinstalling a board starts a new lifetime. Keep custom identifiers stable. An activation waiting for a gate belongs to the original installation. Distinct typed checks on the same gate run one at a time. Resolve each request with completion. Removing an active checking board cancels its pending decision. Only a gateway registered for a typed port receives that input. Overlapping typed requests each wait for a separate gateway decision. Raw gateways receive address metadata.

Khi gateway hoặc activation barrier của Board kiểm tra từ chối, yêu cầu đang chờ nhận kết quả từ chối ngay cả khi Board chưa chạy. Chỉ chấp nhận kết quả thành công sau khi Board bắt đầu lượt kiểm tra tương ứng. Nếu lượt cũ hoàn tất và gỡ Board trong lúc gateway còn xét lượt mới, lượt mới bị hủy. Quyết định muộn chỉ áp dụng cho yêu cầu đã tạo ra nó. Xem [activation barriers](../guides/activation-barriers.md).

Runtime checks cannot prevent side effects inside a custom producer, direct calls to application code or collisions across independent registries. Test application behavior separately.

## Verification

Run `bash tools/verify-boardy-v2.sh` and `python3 tools/verify-templates.py`. Gate 3 excludes BoardyLegacy from framework search paths and checks import isolation and expected compiler diagnostics. [LegacyModuleTests](../../Example/Tests/LegacyModuleTests.swift) verifies the reverse direction. [ExampleFeatureTests](../../Example/submodules/Tests/ExampleFeatureTests.swift) runs against six feature modules in the SwiftPM app and the secondary CocoaPods workspace.

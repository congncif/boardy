# Boardy 2.0 compatibility

| Area | Contract |
|---|---|
| Platform | iOS 15+, UIKit, Xcode 27+, Swift tools 6.4 compiler, Swift 5 and Swift 6 language modes |
| SwiftPM (ưu tiên) | [Cài từ tag 2.0.0](../getting-started/installation.md#swift-package-manager). [Package.swift](../../Package.swift) cung cấp Boardy và BoardyLegacy. Boardy dùng `UIComposableCore` từ 2.0.1 đến dưới 3.0.0 |
| CocoaPods | [Cài qua Git tag hoặc podspec JSON](../getting-started/installation.md#cocoapods). [BoardyLegacy](../../BoardyLegacy.podspec) yêu cầu đúng phiên bản [Boardy](../../Boardy.podspec). Boardy/Core dùng `UIComposable/Core` với `~> 2.0` |
| Distribution | Build from source. A public swiftinterface alone omits package and SPI declarations |
| 1.x clients | Source and ABI changes require a rebuild. See [migration](../migrations/2.0.md) |

## UIComposable 2.x

Cả hai kênh dùng module `UIComposable` và yêu cầu iOS 15. [UIComposable 2.0.1](https://github.com/congncif/UIComposable/tree/2.0.1) sửa cảnh báo `TaskLocal.withValue` của Swift 6.4. Khi nâng từ 1.x, cập nhật ràng buộc trực tiếp của app và các module dùng chung thư viện trước khi resolve lại.

SwiftPM tự lấy Core từ 2.0.1. Nếu app dùng `ComposableListViewController`, thêm product `UIComposableUIKit` và `import UIComposableUIKit`.

[CocoaPods Trunk](https://cocoapods.org/pods/UIComposable) chỉ cung cấp đến 2.0.0. Podspec của Boardy giữ `~> 2.0` để app cũ vẫn resolve được. Để nhận bản sửa, thêm dòng Core vào Podfile của app và dùng cùng nguồn Git cho mọi subspec của UIComposable.

```ruby
pod 'UIComposable/Core', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
# Chỉ thêm dòng dưới khi app cần renderer UIKit.
pod 'UIComposable/UIKit', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
```

Giữ `import UIComposable`. Chạy `pod update UIComposable` trong thư mục chứa Podfile khi lock còn giữ bản cũ rồi commit Podfile và Podfile.lock. Xem [hướng dẫn thay DiffUI và RxUI](https://github.com/congncif/UIComposable/blob/2.0.1/docs/migration-guide-2.0.md).

### Ranh giới an toàn kiểu

- Với feature mới, [tạo plugin từ typed port](../guides/uicomposable.md). `makePlugin` nhận `IO.Output: Sendable` và cung cấp revision cùng `UIPluginContext` cho closure tạo snapshot trên `MainActor`. Host gọi `setPlugins` trước khi kích hoạt Board.
- [ComposablePluginTests](../../Example/Tests/PortTypeSafetyTests.swift) chuyển `SelectItem.itemID` thành input `Int` của `.probe` và dùng output `String` tạo controller. Sau khi gỡ plugin, context cũ trả về `.pluginRemoved`.
- [ComposableMotherboard](../../Boardy/Composable/ComposableMotherboard.swift) chỉ nhận `UIElementAction` khi host gọi `connect(to:)`. Kênh tương thích giữ `UIElement.configuration: Any?` cho màn hình cũ. Dùng `MainActor` khi kết nối và cập nhật giao diện.

## Execution and lifetime

Call `addBoard`, `removeBoard`, `clearActiveBoards`, `registerFlow`, `removeFlow` and `resetFlows` on the main thread. Debug builds assert this requirement. Boardy leaves executor selection to callers and adds no automatic queue hop or framework-wide MainActor isolation.

Output may arrive on the executor that finished the work. Flow dispatch reads a snapshot. Move UIKit updates and board or flow mutations to the main thread. Preserve [BlockTaskBoard](../../Example/Tests/BlockTaskTests.swift) callback order and completion executor when migrating.

## Verification scope

[Script kiểm chứng](../../tools/verify-boardy-v2.sh) chạy test thư viện và [test tích hợp](../../Example/submodules/Tests/ExampleFeatureTests.swift) trên iPhone 17 Simulator. Boardy, BoardyLegacy và ứng dụng Example hỗ trợ iOS 15. Các [target kiểm thử](testing.md#deployment-target) dùng iOS 17 trở lên theo yêu cầu của XCTest. Client SwiftPM được build ở cả Swift 5 và Swift 6 language mode. Test tích hợp kiểm tra sáu module mẫu và tài nguyên đi kèm. Workspace CocoaPods chạy lại cả hai bộ test để kiểm tra tương thích.

[Release status](../../SUPPORT.md) · [Runtime contract](runtime-contract.md) · [Historical 1.x policy](api-stability-1x.md)

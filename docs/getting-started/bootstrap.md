# Tạo và chạy Starter từ đầu

Nếu đã có app, [cài Boardy 2.0.0 từ bản phát hành](installation.md). Starter dùng checkout local để sinh project và liên kết các module mẫu.

Chọn **một** cách quản lý dependency cho mỗi app. Hai đường dưới dùng chung [AppDelegate.swift](../../tools/templates/Starter/AppDelegate.swift), [UI test](../../tools/templates/Starter/StarterUITests.swift) và [scaffold module](../../tools/templates/v2/Module). App chạy UIKit, dựng giao diện bằng Swift.

## Chuẩn bị

Dùng macOS, Xcode 27+, Swift tools 6.4 và simulator iPhone 17. Target app và module dùng iOS 15+, Swift language mode 5. Target UI test dùng iOS 17+ để khớp các thư viện XCTest. CocoaPods cần thêm lệnh `pod`. Chạy từ gốc checkout Boardy v2 có `tools/init-project.sh`.

```bash
xcodebuild -version
xcrun swiftc --version
xcrun simctl list devices available
export BOARDY_PATH="$PWD"
```

Nếu dùng wizard Xcode, cài thêm bằng `bash tools/install-template.sh`. [CLI cho agent](../reference/tools.md#sổ-lệnh-sinh-file-cho-agent) và script tạo app đọc template ngay trong checkout.

Trình sinh dùng dữ liệu trong repo. Lần build đầu có thể cần mạng để lấy UIComposable. Đặt thư mục app bên cạnh checkout để giữ đường dẫn tương đối ổn định khi chia sẻ. Script yêu cầu đường dẫn đích chưa tồn tại.

## SwiftPM

```bash
bash "$BOARDY_PATH/tools/init-project.sh" --spm ../StarterSPM
cd ../StarterSPM
xcodebuild -resolvePackageDependencies -project Starter.xcodeproj -scheme Starter
xcodebuild build -project Starter.xcodeproj -scheme Starter \
  -destination 'platform=iOS Simulator,name=iPhone 17'
xcodebuild test -project Starter.xcodeproj -scheme Starter \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:StarterUITests/StarterUITests/testCheckoutThenReceipt
open Starter.xcodeproj
```

Project đã tham chiếu ba package local. App link product `Boardy`, `Checkout`, `CheckoutPlugins`, `Receipt`, `ReceiptPlugins`. Mỗi [Package.swift của feature](../../tools/templates/v2/Module/Package.swift) trỏ về cùng checkout Boardy. Khi di chuyển repo, kiểm tra cả project và manifest của từng feature.

## CocoaPods

Từ gốc checkout đã đặt `BOARDY_PATH` ở bước chuẩn bị, chạy các lệnh sau.

```bash
pod --version
bash "$BOARDY_PATH/tools/init-project.sh" --cocoapods ../StarterPods
cd ../StarterPods
pod install
xcodebuild build -workspace Starter.xcworkspace -scheme Starter \
  -destination 'platform=iOS Simulator,name=iPhone 17'
xcodebuild test -workspace Starter.xcworkspace -scheme Starter \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:StarterUITests/StarterUITests/testCheckoutThenReceipt
open Starter.xcworkspace
```

[Podfile](../../tools/templates/Starter/Podfile) nhận đường dẫn Boardy khi sinh project và lấy [UIComposable/Core từ Git tag 2.0.1](../reference/compatibility.md#uicomposable-2x). Hai pod của mỗi feature dùng cùng một thư mục. Boardy và UIComposable cùng yêu cầu iOS 15. Chạy lại `pod install` sau khi thêm file Swift, resource hoặc dependency. Commit Podfile và Podfile.lock của app.

## Build và chạy

Chọn scheme **Starter**, simulator **iPhone 17**, nhấn **⌘R**. Chạm lần lượt **Start → Checkout · Continue → Receipt · Continue**. Khi màn cuối đóng, Home hiển thị **Done**. Chạm **Done** để chạy lại. UI test thực hiện hai vòng trong cùng một phiên app. Log kiểm thử phải có `TEST SUCCEEDED` và một test qua. Nếu dùng simulator khác, thay tên trong lệnh. Dùng **⌘B** để kiểm tra build độc lập.

## Tạo thủ công trong Xcode

Nếu đã có app, có thể dùng thư mục Starter vừa sinh làm mẫu. Để tự tạo project tương đương, làm theo các bước dưới đây.

1. Chọn **File → New → Project → iOS → App**. Đặt tên `Starter`, chọn UIKit với Storyboard, Swift và UI Tests. Đặt iOS 15 cho app, iOS 17 cho UI Tests, Swift 5 cho cả hai.
2. Chuyển app sang UI bằng code. Gỡ Main.storyboard khỏi target, xóa tên storyboard ở **Main Interface**, `UIMainStoryboardFile` và `UISceneStoryboardFile`. Dùng **Generate Info.plist File** và **Application Scene Manifest (Generation)**. Tắt hỗ trợ nhiều cửa sổ cho ví dụ này. Giữ launch screen.
3. Thay AppDelegate và SceneDelegate mặc định bằng [AppDelegate.swift](../../tools/templates/Starter/AppDelegate.swift). Thêm [HomeBoard.swift](../../tools/templates/Starter/HomeBoard.swift) vào cùng app target. Chỉ giữ một `@main`. Thêm [StarterUITests.swift](../../tools/templates/Starter/StarterUITests.swift) vào UI test target. Chọn Starter làm Target Application.
4. Từ thư mục chứa `Starter.xcodeproj`, tạo hai module bằng lệnh dưới đây. Không thêm trực tiếp các file trong Modules vào Compile Sources của app.

```bash
for name in Checkout Receipt; do
  mkdir -p "Modules/$name"
  (cd "Modules/$name" && bash "$BOARDY_PATH/tools/init-module.sh" "$name")
done
```

5. **SwiftPM** dùng **File → Add Package Dependencies → Add Local** cho checkout Boardy và hai thư mục `Modules/Checkout`, `Modules/Receipt`. Thêm năm product đã nêu vào app target. **CocoaPods** sao chép [Podfile](../../tools/templates/Starter/Podfile), thay `___BOARDY_PATH___` bằng đường dẫn tương đối đến Boardy, chạy `pod install` và mở workspace.
6. Trong **Edit Scheme → Test**, kiểm tra target StarterUITests được chọn. Chạy lại lệnh build và test của cách quản lý dependency đã chọn.

## Composition root

**Đăng ký flow một lần khi tạo Motherboard. Mỗi lần launch chỉ kích hoạt entry point.** [AppDelegate.swift](../../tools/templates/Starter/AppDelegate.swift) tách hai việc này theo vòng đời của app và scene. [HomeBoard.swift](../../tools/templates/Starter/HomeBoard.swift) chứa màn hình đầu tiên của Starter.

### 1. Đăng ký plugin và flow trong launchSettings

Với một launcher dùng chung, gọi `initialize` trong `application(_:didFinishLaunchingWithOptions:)` của AppDelegate. Trailing closure của `initialize` chính là `launchSettings`. Đặt các handler nối module tại đây.

```swift
PluginLauncher.with(options: .default)
    .install(plugin: TypedModuleBuilderPlugin(port: .home) { id, _, _ in
        HomeBoard(identifier: id)
    })
    .install(launcherPlugin: CheckoutLauncherPlugin())
    .install(launcherPlugin: ReceiptLauncherPlugin())
    .initialize { main in
        let home = main.io(.home)
        let checkout = main.io(.checkout)
        let receipt = main.io(.receipt)
        home.flow.handle {
            checkout.activation.activate()
        }
        checkout.flow.handle {
            receipt.activation.activate()
        }
        receipt.flow.handle {
            home.activation.activate(with: .finished)
        }
    }
```

Home phát tín hiệu bắt đầu, Checkout chuyển sang Receipt, Receipt đưa Home về trạng thái `.finished`. Các handler chỉ biết hợp đồng IO. Nếu một module tự sở hữu một nhóm flow, khai báo chúng trong `ModuleComponent.launchSettings` của module đó, như [DashboardModulePlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift). Mỗi chuyển tiếp chỉ có một nơi đăng ký.

### 2. Gắn context và kích hoạt entry point

Trong `scene(_:willConnectTo:options:)`, SceneDelegate giữ window và đặt một `UINavigationController` làm root. Sau `window.makeKeyAndVisible()`, kích hoạt Home bằng đoạn sau.

```swift
PluginLauncher.shared.launch(in: root) { main in
    main.io(.home).activation.activate(with: .ready)
}
```

`launch` gắn context vào Motherboard rồi gọi closure **mỗi lần chạy**. Nếu đăng ký handler ở đây, lần launch thứ hai sẽ thêm handler vào cùng Motherboard. Một output có thể mở màn tiếp theo hai lần. Đặt handler trong `activate(with:)` cũng gặp lỗi tương tự khi người dùng chạy lại workflow.

`HomeBoard` nhận `.ready` hoặc `.finished` và hiển thị màn Home. `HomeViewController` tự bố trí nút, đặt tiêu đề và xử lý thao tác chạm qua delegate. Khi chạy lại từ nút Done, Home phát output như lúc chạm Start. Không cần launch lại hay cài thêm handler.

### 3. Khi cần nhiều launcher

Mỗi scene hoặc workflow độc lập có thể giữ một launcher riêng. Dùng `instantiate` với cùng cách đăng ký trong `launchSettings`. Ví dụ dưới đây thay cho cách dùng singleton ở trên. `registerFlows` là hàm chứa phần thân closure ở bước 1, có chữ ký `static func registerFlows(_ main: any FlowMotherboard)`.

```swift
// Thuộc tính của SceneDelegate, khởi tạo một lần cho scene này.
private lazy var launcher = PluginLauncher.with(options: .default)
    .install(plugin: TypedModuleBuilderPlugin(port: .home) { id, _, _ in
        HomeBoard(identifier: id)
    })
    .install(launcherPlugin: CheckoutLauncherPlugin())
    .install(launcherPlugin: ReceiptLauncherPlugin())
    .instantiate(Self.registerFlows)
```

Trong callback kết nối scene, dùng `launcher.launch(in: root)` với cùng closure kích hoạt Home ở bước 2. Giữ launcher trong suốt vòng đời scene. [PluginLauncher](../../Boardy/ModulePlugin/PluginLauncher.swift) tạo Motherboard mới cho mỗi lần `instantiate`. `initialize` dùng cơ chế đó rồi lưu instance dùng chung và chỉ cho phép khởi tạo một lần trong tiến trình.

[Test gọi launch ba lần](../../Example/Tests/LauncherTests.swift) kiểm tra mỗi lần kích hoạt chỉ nhận một kết quả. Xem [cách chọn kiểu nối](../guides/flows-and-lifetime.md) khi cần rẽ nhánh hoặc chuyển đổi dữ liệu.

## Chẩn đoán nhanh

| Triệu chứng | Kiểm tra |
|---|---|
| Không tìm thấy CheckoutPlugins | Target app đã link cả hai product hay đã mở đúng workspace sau pod install? |
| SwiftPM báo trùng Boardy | Dùng chung một checkout cho app và tất cả feature. Kiểm tra `path` trong Package.swift. |
| Màn hình trống hoặc không present được | Kiểm tra scene manifest, window được giữ mạnh, context là root controller và root đã xuất hiện. |
| Nhấn Continue chưa sang Receipt | Kiểm tra factory, thứ tự đăng ký flow và `sendOutput` sau khi dismiss. |
| Xcode còn Service Map | Cài lại `bash "$BOARDY_PATH/tools/install-template.sh"` và mở lại Xcode. Các file đã sinh trong app cần migrate riêng. |

Tiếp theo, [thêm module và Board thứ ba](workflow.md).

# Tạo và chạy Starter từ đầu

Chọn **một** cách quản lý dependency cho mỗi app. Hai đường dưới dùng chung [AppDelegate.swift](../../tools/templates/Starter/AppDelegate.swift), [UI test](../../tools/templates/Starter/StarterUITests.swift) và [scaffold module](../../tools/templates/v2/Module). App chạy UIKit, dựng giao diện bằng Swift.

## Chuẩn bị

Dùng macOS, Xcode 27+, Swift tools 6.4 và simulator iPhone 17. Target app và module dùng iOS 15+, Swift language mode 5. Target UI test dùng iOS 17+ để khớp các thư viện XCTest. CocoaPods cần thêm lệnh `pod`. Chạy từ gốc checkout Boardy v2 có `tools/init-project.sh`.

```bash
xcodebuild -version
xcrun swiftc --version
xcrun simctl list devices available
export BOARDY_PATH="$PWD"
bash tools/install-template.sh
```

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

[Podfile](../../tools/templates/Starter/Podfile) nhận đường dẫn Boardy khi sinh project. Hai pod của mỗi feature dùng cùng một thư mục. `post_install` nâng deployment target dưới 15 lên 15 vì UIComposable 1.0.1 khai báo iOS 10. Chạy lại `pod install` sau khi thêm file Swift, resource hoặc dependency. Commit Podfile và Podfile.lock của app.

## Build và chạy

Chọn scheme **Starter**, simulator **iPhone 17**, nhấn **⌘R**. Chạm lần lượt **Start → Checkout · Continue → Receipt · Continue**. Khi màn cuối đóng, nút trên màn gốc đổi thành **Done**. Log kiểm thử phải có `TEST SUCCEEDED` và một test qua. Nếu dùng simulator khác, thay tên trong lệnh. Dùng **⌘B** để kiểm tra build độc lập.

## Tạo thủ công trong Xcode

Nếu đã có app, có thể dùng thư mục Starter vừa sinh làm mẫu. Để tự tạo project tương đương, làm theo các bước dưới đây.

1. Chọn **File → New → Project → iOS → App**. Đặt tên `Starter`, chọn UIKit với Storyboard, Swift và UI Tests. Đặt iOS 15 cho app, iOS 17 cho UI Tests, Swift 5 cho cả hai.
2. Chuyển app sang UI bằng code. Gỡ Main.storyboard khỏi target, xóa tên storyboard ở **Main Interface**, `UIMainStoryboardFile` và `UISceneStoryboardFile`. Dùng **Generate Info.plist File** và **Application Scene Manifest (Generation)**. Tắt hỗ trợ nhiều cửa sổ cho ví dụ này. Giữ launch screen.
3. Thay AppDelegate và SceneDelegate mặc định bằng [file duy nhất này](../../tools/templates/Starter/AppDelegate.swift) trong app target. Chỉ giữ một `@main`. Thêm [StarterUITests.swift](../../tools/templates/Starter/StarterUITests.swift) vào UI test target. Chọn Starter làm Target Application.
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

[SceneDelegate](../../tools/templates/Starter/AppDelegate.swift) là nơi duy nhất trong Starter biết cả hai implementation. Nó giữ `UIWindow`, đặt root controller và gọi `makeKeyAndVisible()` trước khi cài plugin.

```swift
PluginLauncher.with(options: .default)
    .install(launcherPlugin: CheckoutLauncherPlugin())
    .install(launcherPlugin: ReceiptLauncherPlugin())
    .initialize()
    .launch(in: root) { main in
        main.registerFlowSteps(.checkout ->> .receipt)
        main.io(.receipt).flow.handle { [weak start] in
            start?.setTitle("Done", for: .normal)
        }
        start.addAction(UIAction { [weak main] _ in
            main?.io(.checkout).activation.activate()
        }, for: .touchUpInside)
    }
```

- `install` gom launcher của từng module. Mỗi launcher trả `ModuleComponent` chứa `TypedModuleBuilderPlugin` cho từng port.
- `initialize()` tạo launcher dùng chung **một lần trong tiến trình**. Với nhiều scene, đưa khởi tạo lên AppDelegate và lập kế hoạch tách context cho từng scene. [PluginLauncher](../../Boardy/ModulePlugin/PluginLauncher.swift) kiểm tra việc khởi tạo lặp.
- `launch(in: root)` gắn context. Hai Board của Starter dùng `rootViewController.present` nên cần một UIViewController đã hiện. [Example](../../Example/Sources/AppDelegate+Launcher.swift) dùng UIWindow vì Dashboard chịu trách nhiệm tạo màn gốc.
- Đăng ký flow và observer trước khi kích hoạt. UI test kiểm tra thứ tự thực tế, điều compiler không thể phân biệt khi cả hai contract đều dùng Void.

## Chẩn đoán nhanh

| Triệu chứng | Kiểm tra |
|---|---|
| Không tìm thấy CheckoutPlugins | Target app đã link cả hai product hay đã mở đúng workspace sau pod install? |
| SwiftPM báo trùng Boardy | Dùng chung một checkout cho app và tất cả feature. Kiểm tra `path` trong Package.swift. |
| Màn hình trống hoặc không present được | Kiểm tra scene manifest, window được giữ mạnh, context là root controller và root đã xuất hiện. |
| Nhấn Continue chưa sang Receipt | Kiểm tra factory, thứ tự đăng ký flow và `sendOutput` sau khi dismiss. |
| Xcode còn Service Map | Cài lại `bash "$BOARDY_PATH/tools/install-template.sh"` và mở lại Xcode. Các file đã sinh trong app cần migrate riêng. |

Tiếp theo, [thêm module và Board thứ ba](workflow.md).

# Kiểm thử Boardy 2.0

**SwiftPM là đường kiểm chứng mặc định.** Từ thư mục gốc, mở [Package.swift](../../Package.swift) để phát triển thư viện hoặc [BoardyExample.xcodeproj](../../Example/SwiftPM/BoardyExample.xcodeproj) với scheme `Boardy-Example-SPM` để chạy ứng dụng. Xcode cần iOS Simulator vì Boardy sử dụng UIKit.

## Chạy từ checkout sạch

Cài Xcode 27 trở lên với compiler Swift 6.4, iPhone 17 Simulator, Python 3 và SwiftLint. Bộ kiểm thử chạy client ở cả Swift 5 và Swift 6 language mode. SwiftPM tự tải UIComposable theo phiên bản trong Package.resolved. Có thể đặt `BOARDY_SIMULATOR` nếu simulator có tên khác. Chạy hai lệnh sau từ thư mục gốc.

```bash
bash tools/verify-boardy-v2.sh
python3 tools/verify-templates.py
```

G1 build ứng dụng. G2 chạy XCTest thư viện và tích hợp Example có coverage. Tiếp theo G2 chạy XCUITest trên ứng dụng SwiftPM và kiểm tra từng lỗi runtime trong tiến trình riêng. G3 dùng sản phẩm của app SwiftPM để kiểm tra ranh giới import và diagnostic. G4 kiểm tra tên port. G5 kiểm tra alias, cast, import và đường gọi raw. Script in vị trí log ngay khi bắt đầu. Nếu thiếu SwiftLint, script cảnh báo và bỏ qua phần SwiftLint. CI cài SwiftLint trước khi chạy.

### Deployment target

Boardy, BoardyLegacy, ứng dụng Example và `ContractProbe` giữ deployment target iOS 15. Các thư viện XCTest và XCUIAutomation của Xcode 27.3 yêu cầu iOS Simulator 17 trở lên. Vì vậy, đặt iOS 17 cho `ExampleIntegrationTests`, `ExampleUITests` và `Boardy_Tests` ở cả Debug và Release. Xcode tự chọn mức phù hợp cho test bundle của SwiftPM.

Khi chạy test, giữ deployment target riêng của từng target. Ép `IPHONEOS_DEPLOYMENT_TARGET` trên dòng lệnh sẽ ghi đè cả cấu hình test. Có thể kiểm tra trường `minos` của từng binary bằng `xcrun vtool -show-build <binary>`.

### App Intents

Các target Example và test hiện không khai báo App Intents. `LM_SKIP_METADATA_EXTRACTION=YES` bỏ qua bước trích xuất metadata cho các target này. [Podfile](../../Example/Podfile) liệt kê riêng các pod áp dụng trong workspace mẫu. Các lệnh test `Boardy-Package` đặt cờ cho lần build đó. Cấu hình này không đi vào podspec hay `Package.swift` của thư viện.

Khi thêm App Intents, bỏ cờ ở target cần trích xuất, gỡ tên pod tương ứng khỏi `pods_without_app_intents` và kiểm tra các lệnh build có ghi đè cờ. Đây là [thiết lập nội bộ của Swift Build](https://github.com/swiftlang/swift-build/blob/main/Sources/SWBApplePlatform/AppIntentsMetadataTaskProducer.swift). Kiểm tra lại khi nâng Xcode.

### Kiểm tra một hành vi

```bash
xcodebuild test -scheme Boardy-Package LM_SKIP_METADATA_EXTRACTION=YES \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:BoardyTests/TaskBoardTests/testDuplicateCompletionCannotFinishTheNextActivation
```

### Kiểm tra dismissal

Chạy [DismissalContextTests](../../Example/submodules/Tests/ExampleFeatureTests.swift) trong target tích hợp của Example. Nhóm này cần cửa sổ UIKit thật trên simulator.

```bash
xcodebuild test -project Example/SwiftPM/BoardyExample.xcodeproj \
  -scheme Boardy-Example-SPM -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:ExampleIntegrationTests/DismissalContextTests
```

| Tình huống | Điều cần kiểm tra |
| --- | --- |
| Một modal hoặc `pageSheet` | Dùng transition gốc, không chụp snapshot. |
| Nhiều màn được push | Pop một lần về đúng màn ngay trước nguồn. |
| Nhiều modal hoặc modal phủ lên stack cần pop | Lớp che nằm trên cùng, phủ `window.bounds` trong lúc màn trung gian nhận lifecycle. Sau khi về đích, lớp che mờ một lần rồi được gỡ. Với `animated: false`, số lần mờ bằng 0. |
| Custom interactive dismissal và pop | Hủy lần gửi `1`, bỏ qua `99` gửi trong lúc chuyển cảnh, thử lại với `2`. Mảng kết quả lần lượt là `[]` và `[2]`. |

`bash tools/verify-boardy-v2.sh` kiểm tra cả log `G2-example.log`. Cảnh báo `Unbalanced calls to begin/end appearance transitions` làm bộ kiểm tra thất bại dù XCTest đã qua. Với `formSheet`, xem [cách chạy trên iPad và xuất ba ảnh từ xcresult](../getting-started/dismissal-sample.md#xem-ảnh-trong-test-artifact). Báo cáo của `tools/report-coverage.py` loại các file trong `Sources/Samples/` khỏi phép tính coverage production.

### Kiểm tra Logout trên ứng dụng

[LogoutTests](../../Example/SwiftPM/ExampleUITests/LogoutTests.swift) chạy bằng XCUITest trong scheme SwiftPM. Test nhập username `alice`, hủy đăng xuất rồi xác nhận đăng xuất. [LoginInteractor](../../Example/submodules/Authentication/Sources/Components/Microboards/Login/LoginInteractor.swift) của Example chỉ dùng username. Test để trống mật khẩu để tránh hộp thoại lưu mật khẩu của iOS. Test kiểm tra lời chào, nút phiên và quyền truy cập danh sách nhân viên trên Dashboard.

```bash
xcodebuild test -project Example/SwiftPM/BoardyExample.xcodeproj \
  -scheme Boardy-Example-SPM -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO \
  -only-testing:ExampleUITests/LogoutTests/testCancelPreservesTheSessionAndConfirmationReturnsToGuestMode
```

### Kiểm tra client Swift 5 và Swift 6

Chạy trong thư mục [SwiftPMSmoke](../../Examples/SwiftPMSmoke). Cùng một client được build hai lần với Swift 5 và Swift 6 language mode. Boardy và BoardyLegacy dùng Swift 5 language mode trên compiler Swift 6.4. Kiểm tra này xác nhận client biên dịch và liên kết ở cả hai mode.

```bash
xcodebuild build -scheme BoardySmokeSwift5 -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
xcodebuild build -scheme BoardySmoke -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
```

### Kiểm tra Release

```bash
xcodebuild test -scheme Boardy-Package -configuration Release \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO ENABLE_TESTABILITY=YES LM_SKIP_METADATA_EXTRACTION=YES
```

`ENABLE_TESTABILITY` cho phép test kiểm tra phần nội bộ trên bản tối ưu. Kiểm tra assertion chỉ chạy với sản phẩm Debug.

## Bản đồ hành vi

| Mục tiêu | Test đại diện | Kết quả phải quan sát được |
|---|---|---|
| Hợp đồng nominal | [PortTypeSafetyTests](../../Example/Tests/PortTypeSafetyTests.swift), [CompileFailures](../../Example/Tests/CompileFailures) | Cùng payload nhưng sai IO bị từ chối. Lỗi kênh và handler có diagnostic đúng. |
| Đăng ký và phân giải | PortRegistryTests, TypedModulePluginTests, [ProducerTests](../../Example/Tests/ProducerTests.swift) | Đúng ID, alias, factory, ownership và phạm vi. Không hạ cấp route typed. |
| Vòng đời và vận chuyển | PortDeliveryTests, [LifecycleTests](../../Example/Tests/LifecycleTests.swift), [ContextTests](../../Example/Tests/ContextTests.swift) | Giao đúng một lần trên instance hiện hành. Giải phóng context và target theo hợp đồng. |
| Điều phối | [FlowTests](../../Example/Tests/FlowTests.swift), [PortChainTests](../../Example/Tests/PortChainTests.swift), [CombinedFlowSpecificationTests](../../Example/Tests/CombinedFlowSpecificationTests.swift) | Nối đúng cạnh, thứ tự, batch, optional nil, reset và gọi tái nhập. |
| Gateway và barrier | PortBarrierTests, [ActivatableBarrierBoardTests](../../Example/Tests/ActivatableBarrierBoardTests.swift), [GatewayBarrierTests](../../Example/Tests/GatewayBarrierTests.swift) | Mở hoặc từ chối đúng yêu cầu. Không giải phóng yêu cầu cũ khi thay Board. |
| Tác vụ | [TaskBoardTests](../../Example/Tests/TaskBoardTests.swift), [ResultBoardTests](../../Example/Tests/ResultBoardTests.swift), [BlockTaskTests](../../Example/Tests/BlockTaskTests.swift) | Progress, thành công, lỗi, hủy, callback lặp hoặc trễ, hàng đợi và executor. |
| UIComposable 2.0 | [ComposablePluginTests](../../Example/Tests/PortTypeSafetyTests.swift), [PluginActionWrongInput](../../Example/Tests/CompileFailures/PluginActionWrongInput.swift.fixture) | Kiểm tra action, command, snapshot, output đến muộn và hủy observer khi thay plugin. Compiler từ chối sai Input và Output. |
| Plugin, URL và UI | [LauncherTests](../../Example/Tests/LauncherTests.swift), [ComponentKitTests](../../Example/Tests/ComponentKitTests.swift), [ComposableTests](../../Example/Tests/ComposableTests.swift) | Chọn đúng handler, giữ tham số, kiểm tra chặn URL, hiển thị UI và kết nối Board con. |
| Tích hợp ứng dụng | [ExampleFeatureTests](../../Example/submodules/Tests/ExampleFeatureTests.swift) | Nhấn nút trên storyboard, quan sát đăng nhập và thời điểm phát output, xác nhận yêu cầu đăng xuất, kiểm tra BoardPort và phạm vi EmployeeList. |
| [Đóng context](#kiểm-tra-dismissal) | DismissalContextTests, [sample formSheet](../getting-started/dismissal-sample.md) | Đúng đích, tối đa một animation, hủy rồi thử lại chỉ trả một kết quả. |
| Tương thích v1 | [LegacyModuleTests](../../Example/Tests/LegacyModuleTests.swift), [InteractableTests](../../Example/Tests/InteractableTests.swift) | Selector, command và adapter cũ hoạt động ở route raw. |

## Quy ước viết test

- Dùng `final class <Feature>Tests: XCTestCase`, tên hàm `test` theo sau là hành vi bằng lowerCamelCase, ví dụ `testCommandDoesNotCreateABoardAndReachesItOnlyWhileActive`.
- Tách bước dựng dữ liệu, gọi API và kiểm tra bằng dòng trống. Một test mô tả một hợp đồng. Dùng tên miền nghiệp vụ thay cho số thứ tự khi có thể.
- Ưu tiên import public và kiểm tra kết quả qua port. Dùng `@testable` khi cần kiểm tra trạng thái nội bộ, lifetime hoặc cơ chế bảo vệ. Chỉ import BoardyLegacy trong test tương thích.
- Dùng `XCTUnwrap` để chỉ ra dependency bị thiếu, `XCTAssertEqual` cho giá trị và `===` cho danh tính. Dùng callback điều khiển được để kiểm tra thứ tự. Chỉ đặt timeout để phát hiện treo.
- Mỗi lỗi hồi quy cần ca thất bại trước khi sửa và đối chứng hợp lệ. Kiểm tra nhánh phủ định phải chứng minh rằng đường hợp lệ vẫn hoạt động.

## Thay thế CwlPreconditionTesting

Năm ca cũ phụ thuộc việc bắt lỗi trong chính tiến trình XCTest. [ContractProbe.swift](../../Example/Tests/ContractFailures/ContractProbe.swift) chạy từng ca trên một tiến trình simulator riêng với sản phẩm Debug của SwiftPM. [verify-contracts.py](../../tools/verify-contracts.py) chạy đối chứng dương trước, sau đó kiểm tra mã kết thúc do trap, file nguồn và diagnostic của từng ca. Một lỗi khởi động hoặc crash ở vị trí khác làm gate thất bại.

Khi biên dịch probe, G2 dùng `swiftc -Xfrontend -verify`. Hai ca `control` và `serviceMap` đều truy cập `board.serviceMap` để kiểm tra hành vi legacy. Mỗi dòng đó khai báo `// expected-warning {{'serviceMap' is deprecated}}`. Compiler báo lỗi nếu thiếu cảnh báo trên dòng đã đánh dấu hoặc có chẩn đoán ngoài dự kiến. Khi thay đổi trạng thái deprecated của API, rà soát cả hai ca trước khi cập nhật kỳ vọng.

Bộ kiểm tra giữ năm tình huống cũ gồm thiếu UI context, ServiceMap chưa có owner, input legacy sai kiểu, output sai kiểu trong DataMatchBoardFlow và BoardActivateFlow. Hai ca mới kiểm tra port xóa kiểu và factory trả sai ID. Năm ca context kiểm tra controller đã giải phóng, cửa sổ thiếu root, view chưa gắn vào cửa sổ, thiếu navigation controller và thiếu tab bar controller. Mỗi ca yêu cầu đúng tên accessor trong diagnostic. [ContextTests](../../Example/Tests/ContextTests.swift) kiểm tra chiều hợp lệ khi chuyển tab và chuyển view giữa các cửa sổ.

G2 còn kiểm tra việc đổi hợp đồng của ID đã gắn kiểu, dùng địa chỉ dành cho wildcard, gateway hoặc barrier, và truyền sai command qua BoardyLegacy. Đối chứng dương dùng lại đúng hợp đồng của ID và giao command Int đến Board legacy.

Các lỗi có thể biểu diễn bằng kiểu Swift được kiểm tra riêng ở G3. Xem [phân loại các nhánh phòng vệ Core](type-safety-audit.md#core-defenses) trước khi chọn giữa XCTest, kiểm tra tiến trình và fixture compiler.

## CocoaPods

Dùng workspace cũ làm đường kiểm tra tương thích thứ hai. Workspace dùng chung mã ứng dụng, test thư viện và test tích hợp với SwiftPM. Target ExampleUITests chỉ chạy trên project SwiftPM.

```bash
pod install --project-directory=Example --deployment
xcodebuild test -workspace Example/Boardy.xcworkspace -scheme Boardy-Example \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO
```

`pod lib lint` tự resolve dependency độc lập với Podfile của Example. Dùng checkout theo Package.resolved để lint cả hai podspec với [UIComposable 2.0.1](compatibility.md#uicomposable-2x). Chạy từ gốc repo. CI giữ nguyên deployment target iOS 15 và dừng khi CocoaPods báo warning.

```bash
swift package --force-resolved-versions resolve
ui_spec=.build/checkouts/UIComposable/UIComposable.podspec
test -f "$ui_spec"
pod lib lint Boardy.podspec --include-podspecs="$ui_spec"
pod lib lint BoardyLegacy.podspec --include-podspecs="{Boardy.podspec,$ui_spec}"
```

## Đọc kết quả

Xem coverage trong Test Report của Xcode hoặc dùng `xcrun xccov view --report <result.xcresult>`. G2 in đường dẫn qua log riêng cho thư viện và Example. Đọc từng target theo đúng suite. Boardy/Core là phần nằm trong target Boardy, được báo cáo riêng để theo dõi các hành vi điều phối. Không cộng số test CocoaPods với SwiftPM vì cùng mã test. Coverage theo dòng không đo được tính đúng của generic constraint. Đối chiếu riêng [báo cáo audit](type-safety-audit.md) và các fixture compiler.

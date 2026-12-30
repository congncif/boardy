# Boardy Project

## Định vị sản phẩm

Boardy là framework Swift cho iOS dùng để điều phối workflow giữa các module trong cùng một ứng dụng. Mỗi feature sở hữu hành vi của mình, còn application composition quyết định các feature nối với nhau thế nào.

Boardy cung cấp ba lớp trách nhiệm rõ ràng:

- **Board** thực hiện một bước và phát ra kết quả. Board nên stateless và không biết bước tiếp theo.
- **Motherboard** sở hữu vòng đời, registry và việc điều phối workflow.
- **Typed ports** là hợp đồng giữa caller, implementation và flow. `BoardIO` xác định các kênh Input, Output, Command và Action.

Boardy là mô-đun in-process. Các feature dùng chung address space, failure domain và phiên bản ứng dụng. Independent deployment nằm ngoài phạm vi của framework.

## Quy tắc thay đổi mã

- Thay đổi Board, Motherboard, `IOInterface`, typed port, flow, producer, plugin hoặc template phải tuân theo [Boardy development workspace](https://github.com/congncif/boardy-develop). Khi checkout sibling, dùng `../boardy-develop/02-design/`.
- Tài liệu phát triển v2 thuộc repository riêng [congncif/boardy-develop](https://github.com/congncif/boardy-develop); Boardy public repo không chứa các tài liệu này.
- Trước khi tạo mã, tra [feature index](docs/README.md) và chọn ví dụ gần nhất. Truy ngược declaration, registration, caller, target membership và test trước khi sửa.
- Khi sinh file từ template, dùng [sổ lệnh cho agent](docs/reference/tools.md#sổ-lệnh-sinh-file-cho-agent). Tra `python3 tools/generate.py list --json`, thay tên feature, target và đường dẫn, kiểm tra bằng `--dry-run --json` rồi sinh thật. Hoàn thiện `tasks`, kiểm tra target membership và đăng ký đúng một lần.
- Giữ tương thích cho module chưa migrate theo [migration guide](docs/migrations/2.0.md). Chỉ dùng `BoardyLegacy` ở ranh giới chuyển tiếp được chỉ định.
- Không dùng cast, `Any`, SPI cầu nối, raw registration hoặc package flag để che mismatch. Sửa contract, factory hoặc flow tại nguồn.
- Mọi public behavior mới phải có tài liệu, test phù hợp và changelog khi cần.

## Mô hình triển khai v2

- Mỗi service có một enum riêng conform `BoardIO` và một `BoardPort<IO>` với ID ổn định.
- Board triển khai `TypedBoard`, đặt `typealias IO` đúng contract và forward ID do registry cung cấp.
- Composition root đăng ký bằng `registerBoard(port:factory:)`, `BoardRegistration(port:constructor:)` hoặc `TypedModuleBuilderPlugin`.
- Ưu tiên IO Interface để nối workflow. Nhận output bằng `flow.handle` hoặc `flow.addTarget`, rồi chọn bước và gọi `activation.activate`. Dùng `->>` cho chuỗi tuyến tính khi mọi output đều chuyển nguyên vẹn sang input kế tiếp. Kiểm tra thứ tự nghiệp vụ và số lần kích hoạt kể cả khi kiểu đã khớp.
- Đăng ký flow một lần cho mỗi Motherboard trong `launchSettings` của `initialize` hoặc `instantiate`, hoặc trong `ModuleComponent.launchSettings` nếu module sở hữu flow. Closure `launch` chỉ kích hoạt entry point. Không đăng ký lại flow trong `activate`.
- Giữ view state và business logic trong controller hoặc view model. Board chỉ làm glue cho lifecycle, delegate và output.
- Dùng nested Motherboard khi một workflow nhiều bước cần xuất hiện như một board duy nhất với parent.

## Nền tảng và cấu trúc

- Swift tools 6.4, Xcode 27+, Swift 5 language mode.
- iOS 15+ và UIKit.
- `Boardy/Core` chứa runtime, board, motherboard và typed contracts.
- `Boardy/ComponentKit` chứa task, barrier, adapter và flow primitives.
- `Boardy/ModulePlugin` chứa plugin, launcher và service registration.
- `Example` chứa app, feature modules và test contracts.
- `tools/templates` chứa template Xcode và module.
- Workspace phát triển nội bộ được quản lý trong repository `congncif/boardy-develop`.
- `tools` chứa verification scripts và checker có thể tái lập cho contributor.

## Kiểm thử và xác minh

Boardy là iOS/UIKit framework. Không dùng `swift build` trên host để thay cho kiểm tra chính thức.

- Giữ Boardy, BoardyLegacy và app Example ở iOS 15. Các target XCTest và XCUITest dùng iOS 17 trở lên. Không ép `IPHONEOS_DEPLOYMENT_TARGET` cho toàn bộ lệnh test.
- Kiểm tra tập trung dùng `xcodebuild test -scheme Boardy-Package -destination 'platform=iOS Simulator,name=iPhone 17' LM_SKIP_METADATA_EXTRACTION=YES -only-testing:BoardyTests/TestClass/testName`.
- Khi thêm App Intents hoặc nâng Xcode, rà soát [cấu hình trích xuất metadata](docs/reference/testing.md#app-intents) của các target liên quan.
- Chạy bộ v2 bằng `bash tools/verify-boardy-v2.sh`.
- Trong `ContractProbe.swift`, đặt `expected-warning` tại từng lời gọi API deprecated cần kiểm tra. G2 dùng `-verify` để phát hiện cả cảnh báo thiếu và cảnh báo ngoài dự kiến.
- Khi thay template hoặc generator, chạy thêm `python3 tools/verify-templates.py`.
- CocoaPods dùng `xcodebuild test -workspace Example/Boardy.xcworkspace -scheme Boardy-Example -destination 'platform=iOS Simulator,name=iPhone 17'`.
- Khi nâng UIComposable, đồng bộ Package.swift, bốn Package.resolved, Git tag trong Podfile của Example và Starter, cùng Example/Podfile.lock. [Lint hai podspec](docs/reference/testing.md#cocoapods) với checkout SwiftPM vì Trunk chỉ có đến 2.0.0.
- Core orchestration, activation, registration và plugin initialization cần test-first. Board cụ thể, controller và UI wiring có thể test-after. Type definition và configuration không cần test riêng nếu đã được compiler và contract test bao phủ.
- Báo cáo phải ghi command, kết quả, số lượng test, warning và khoảng trống xác minh.

## Quy ước tên

- Board: `{Feature}Board`
- Input, Output, Action, Command: `{Feature}{Input|Output|Action|Command}`
- ID và port phải ổn định, duy nhất trong scope registry.

## Quy trình công việc

1. Xác định contract và boundary của feature.
2. Tìm case study hoặc implementation tương tự.
3. Sửa declaration, implementation, registration và caller theo cùng một contract.
4. Viết hoặc cập nhật test trước khi đổi core behavior.
5. Chạy verification phù hợp, kiểm tra import isolation và compatibility.
6. Cập nhật tài liệu và changelog nếu public contract thay đổi.

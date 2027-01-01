# Boardy 2.0 type-safety audit

This record separates prototype findings from verification after the BoardyLegacy split. It documents specific compiler and runtime checks. Application behavior still requires integration tests.

## Post-RFC 003 review

The public API enforces nominal equality at registration and checks the payload of every typed connection. These guarantees cover well-formed contracts at ordinary Swift call sites. They do not imply that every Swift program is type-safe or that every request has an installed destination. The percentage of invalid programs rejected is not measurable from a finite fixture suite.

| Boundary | Checks and evidence |
|---|---|
| [MainOptionKey](../getting-started/modules-and-plugins.md#mainoptionkey) | [MainOptionWrongValue](../../Example/Tests/CompileFailures/MainOptionWrongValue.swift.fixture) và [MainOptionWrongRead](../../Example/Tests/CompileFailures/MainOptionWrongRead.swift.fixture) kiểm tra kiểu khi ghi và đọc. [MainOptionsTests](../../Example/Tests/LauncherTests.swift) kiểm tra khóa trùng tên, bản sao, `nil` tường minh, tương thích API cũ và cấu hình qua launcher đến factory. |
| Swift compiler | The [negative suite](../../Example/Tests/CompileFailures) checks service identity, factories, handlers, delivery access, wrappers and visibility. [NominalRouting](../../Example/Tests/CompileFailures/NominalRouting.swift.fixture) also checks alias and gateway types. |
| Declaration | A port rejects direct Any and AnyObject payloads through arbitrary Optional layers. Lint checks aliases across files in the same module and conformance in extensions. These checks do not prove the contents of arbitrary containers or user-defined type erasers. |
| Registry | The installed route is captured per instance. A raw lookup cannot run a factory for a typed slot or activate a candidate rejected after a reentrant call. Built-in registries reject raw aliases to local typed entries. Typed plugins take precedence over raw duplicates. |
| Delivery | A typed delivery on the built-in Motherboard is tied to its installation. Removing and reinstalling the same object invalidates pending activation and input deliveries. A changed identifier cannot redirect an existing instance's output or completion. An input delivered to an output receiver does not consume it. |
| Gateways | A gateway owned by another motherboard is rejected. Raw gateways receive address metadata without the typed input. Each typed gateway input gets its own decision, including requests queued before the previous decision returns. |
| Barriers | Unique barriers use equality even when hashes collide. Distinct checks on one service are serialized so one completion cannot release both. Explicit removal denies a pending decision. A released owner cannot leave observers on a reused flow store. |
| [UIComposable 2.x](compatibility.md#uicomposable-2x) | [ComposablePluginTests](../../Example/Tests/PortTypeSafetyTests.swift) kiểm tra output đúng port, action và command có kiểu, gỡ và thay plugin, cùng thứ tự cập nhật trên MainActor. [ComposableTests](../../Example/Tests/ComposableTests.swift) kiểm tra interface kiểu giá trị và tham chiếu yếu tới màn hình. Kênh cũ `UIElement.configuration` vẫn nhận `Any?`. |

Three regression runs before fixes produced 16, 12 and 5 failed assertions respectively across 16 new test cases. Two more cases cover nested optionals and release of a unique barrier input. See [PortTypeSafetyTests](../../Example/Tests/PortTypeSafetyTests.swift). The previous 2.0 public baseline was retained for this review. G3 runs the import check separately from the negative fixtures.

## Findings and changes

| Area | Original risk | Resolution |
|---|---|---|
| PR 1 | Opaque results exposed legacy activation, IDs and arbitrary barrier options | [PortDestination, PortActivation and PortFlow](../../Boardy/Core/BoardType/BoardPort.swift) use composition. Port construction requires the declaration SPI |
| PR 2 | A valid chain could resolve to the wrong board or forward to an independently typed activation | Check the contract during dispatch and require a compatible PortActivation |
| PR 3 | Specifications exposed IDs and only the first repeated ID was checked | Restrict ID access and check every [specification](../../Boardy/Core/BoardType/CombinedFlow.swift) |
| Registration | Direct registration or replacement could lose identity or metadata | Share the checked factory path across producer, registration and plugin. Preserve aliases and prevent downgrades |
| PR 4 | Generated accessors accepted arbitrary IDs and incorrect task inputs | The [generator](../../tools/boardy_templates.py) preserves wrapper input types and internal IDs |
| PR 5 | Generated accessors added a second public route and let Login callers reselect Int | v2 exposes `BoardPort` through `main.io(.login)` and generates no ServiceMap or destination accessor |
| PR 6 | Explicit type selection bypassed earlier lint checks | [Gate 5](lint.md) checks raw calls, SPI imports and erased types |

## RFC 003

All three typed registration APIs require the same nominal IO as the implementation. [NominalFactory](../../Example/Tests/CompileFailures/NominalFactory.swift.fixture) checks the case where all four channels coincide. [NominalChannels](../../Example/Tests/CompileFailures/NominalChannels.swift.fixture) covers destination members. Never commands require no handler. [MissingHandlers](../../Example/Tests/CompileFailures/MissingHandlers.swift.fixture) checks the mandatory activation, Void signal and enum command handlers.

The SDK rejects direct dynamic casts to a constrained existential before iOS 16. The registry instead opens the TypedBoard witness and checks a private invariant generic container. The public API keeps its IO constraint. A raw lookup cannot bind a service through a reused string. A raw registration cannot claim a local typed alias through either built-in producer. Typed flow dispatch checks the source and channel independently of payload shape.

The API comparison against the earlier structural draft revealed an accidental removal of BlockTaskBoard.shouldBypassGatewayBarrier. The new [gateway regression](../../Example/Tests/BlockTaskTests.swift) failed before restoring the hook and passed afterward. The reviewed remaining removals are listed by group in [baseline provenance](../api/BASELINE_PROVENANCE.md).

## Compiler evidence

A client importing Boardy and Authentication originally compiled six invalid Login expressions. After the changes all six failed. They extracted the activation ID to send Int, supplied an arbitrary barrier option, extracted IDs from flow or port specifications, or rebound the Login ID to an integer port. The v2 caller surface has no ServiceMap input to reselect.

The original pre-split audit checked 23 expressions across [ClientBypass](../../Example/Tests/CompileFailures/ClientBypass.swift.fixture), [RawConvenience](../../Example/Tests/CompileFailures/RawConvenience.swift.fixture) and [ErasedBoardBypass](../../Example/Tests/CompileFailures/ErasedBoardBypass.swift.fixture). These historical counts describe that run.

After the split, [LegacyIsolation](../../Example/Tests/CompileFailures/LegacyIsolation.swift.fixture) verifies the import boundary. [BridgeIsolation](../../Example/Tests/CompileFailures/BridgeIsolation.swift.fixture) deliberately imports SPI to check internal and package visibility. The adapter uses package access. BoardyBridge no longer supplies payload initialization or inspection. Activation barrier dispatch still uses SPI internally.

## Runtime evidence

Four early tests reproduced ten failing assertions. The [expanded suite](../../Example/Tests/PortTypeSafetyTests.swift) covers both registration orders, replacement, invalid removal, incompatible aliases, wrong factory IDs, cache recovery, ownership, same-type actions from different ports and replay of copied deliveries including nil.

BoardID equality and hashing use the raw value. A typed ID also carries contract metadata. The built-in Motherboard checks board types, inputs and commands before dispatch and validates outputs and actions before forwarding. Internal control messages still use silent data. Invalid payloads can be dropped with Debug diagnostics. Incorrect factory identity and direct Any, AnyObject or optional equivalents in port channels violate preconditions.

No global registry proves ID uniqueness or installation across modules. Custom producers, explicit casts, aliases and business values of the same type can evade source-level reasoning. See [runtime rules](runtime-contract.md#registry-and-delivery) and [migration tests](../../Example/submodules/Tests/ExampleFeatureTests.swift).

## Recorded verification

### UIComposable 2.0.1

Ngày 2026-12-30, cả bốn `Package.resolved` trỏ tới [commit 324f935](https://github.com/congncif/UIComposable/commit/324f9357efbd2cb84438788f5c5efb7fee6dc5c9). Example và Starter dùng Git tag `2.0.1` cho CocoaPods. [Các lệnh kiểm tra](testing.md) chạy với Xcode 27.3, Swift 6.4.4 và iPhone 17 Simulator trên iOS 27.3.

- SwiftPM đạt 292/292 test thư viện ở cả Debug và Release, 21/21 test tích hợp và 2/2 UI test. G3 qua kiểm tra import và 38 fixture. CocoaPods chạy lại 313/313 test thư viện và tích hợp. Các bộ test này không còn cảnh báo `withValue`.
- Lint cả hai podspec với checkout SwiftPM thành công. CocoaPods ghi nhận thông báo AppIntents của project lint dưới dạng `NOTE`.
- Kiểm tra 50 mục template và 835 khai báo public API đều đạt. Client Swift 5 và Swift 6 build thành công. Binary Release của Example có `minos 15.0`. Chưa chạy trên thiết bị iOS 15.

### UIComposable 2.0.0

Trên Xcode 27.3 và Swift 6.4.4, SwiftPM và CocoaPods cùng resolve Core 2.0.0. Hai podspec qua lint với deployment target gốc. Đã build Starter khi chỉ dùng Core và khi thêm renderer UIKit. Các test chạy trên iPhone 17 Simulator, iOS 27.3. Chưa chạy trên iOS 15.

| [Lệnh kiểm tra](testing.md) | Kết quả khi nâng dependency |
|---|---|
| `bash tools/verify-boardy-v2.sh` | 288 test thư viện, 21 test tích hợp và 2 UI test đều đạt. G2 chạy 69/69 dòng thực thi của `BoardOutputPlugin.swift` trên simulator. G3 từ chối đúng 36 fixture và qua kiểm tra import. |
| `xcodebuild test-without-building` sau `build-for-testing` | 288/288 đạt ở Release. |
| `pod install --deployment` và `xcodebuild test` trong [workspace CocoaPods](testing.md#cocoapods) | 309/309 đạt, dùng lại test thư viện và tích hợp. Không còn cảnh báo deprecated từ mã nguồn Boardy/Composable. |
| `python3 tools/verify-templates.py` | 50 mục đạt, không có cảnh báo. |
| `tools/verify-public-api.sh` | Không phát hiện thay đổi phá vỡ API. Inventory có 830 khai báo. `makePlugin` là API mới của lần chuyển sang typed plugin. Bốn hàm Bus và UIViewController đã có trước lần chuyển này. |

[PluginActionWrongInput](../../Example/Tests/CompileFailures/PluginActionWrongInput.swift.fixture) kiểm tra hai chiều trong Swift 5 và Swift 6. Compiler chấp nhận `action.itemID` và từ chối `action` khi port yêu cầu `Int`. Ở chiều ngược lại, closure tạo snapshot chỉ nhận `String` theo `ItemIO.Output`. Ví dụ [FormatFeed](../guides/uicomposable.md) dùng các khai báo public và không cần BoardyLegacy.

[BoardOutputPlugin](../../Boardy/Composable/BoardOutputPlugin.swift) chỉ nhận output conform `Sendable`. Mỗi lần cài có một bộ đếm riêng. Test giao output từ background trước một output đồng bộ và trước khi gỡ rồi cài lại. Cả hai trường hợp đều bỏ qua dữ liệu cũ đang chờ trên main queue. Khi bỏ flow, PortFlowStore giải phóng closure sau khi nhả khóa để việc hủy observer trong `deinit` không tự chờ cùng một khóa.

### Kiểm chứng Boardy 2.0.0 trước khi nâng UIComposable

Các gate cục bộ đã đạt trên Xcode 27.3 (27C47), Swift 6.4.4. Đối chiếu ba job `swiftpm`, `cocoapods` và `api-verify` trong [GitHub Actions](https://github.com/congncif/boardy/actions/workflows/ci.yml) theo đúng SHA cần review.

| Kiểm tra bổ sung | Bằng chứng cục bộ |
|---|---|
| Checkout sạch | Bản sao chỉ chứa file ứng viên, chưa cài Pods, chạy G1–G5 và template thành công. Phải đưa thay đổi xóa symlink `_Pods.xcodeproj` vào bản phát hành để Xcode tìm đúng package. |
| G5 | Quét cả mã được Git theo dõi. Bản sao đối chứng chứa `as? CheckoutInput` bị từ chối tại đúng dòng. |
| SwiftPM | Manifest dùng Swift tools 6.4. Hai client BoardySmoke và BoardySmokeSwift5 build lần lượt ở Swift 6 và Swift 5 language mode với cả arm64 và x86_64 simulator. |
| CocoaPods | `pod install --deployment` và lint hai podspec thành công. Lint dùng deployment target 15.0 cho cả dependency UIComposable cũ. |
| Release cho thiết bị | Build Example không ký, kiểm tra bằng vtool cho kết quả platform IOS, minos 15.0, SDK 27.3. Chưa kiểm tra cài đặt trên thiết bị. |
| API | Hai graph trùng SHA-256 với target arm64-apple-ios15.0-simulator. Inventory có 825 khai báo. |

[Xcode 27 hỗ trợ Swift 6.4 và deployment target iOS từ 15](https://developer.apple.com/support/xcode/). Đây là mốc của Boardy 2.0. [Yêu cầu nộp ứng dụng](https://developer.apple.com/support/upcoming-requirements/) là chính sách riêng của Apple.

Boardy và BoardyLegacy dùng Swift 5 language mode. Client có thể dùng cả Swift 5 và Swift 6 language mode, như hai smoke target ở trên. Việc ép toàn bộ framework sang Swift 6 language mode là một hạng mục concurrency riêng vì compiler còn báo lỗi isolation ở TaskBoard, trạng thái dùng chung trong PluginLauncher và các giá trị static chưa Sendable. Không dùng `@unchecked Sendable` để bỏ qua các lỗi này.

[Gate mặc định](testing.md) chạy riêng thư viện, tích hợp Example và XCUITest trên SwiftPM. CocoaPods chạy lại hai suite đầu. Mỗi suite đều có 0 lỗi và 0 ca bị bỏ qua.

| Phạm vi | Kết quả |
|---|---|
| SwiftPM Debug | 272 test thư viện, 10 test tích hợp và 1 XCUITest |
| SwiftPM Release | 272 test thư viện với ENABLE_TESTABILITY=YES |
| Hợp đồng runtime | 1 đối chứng thành công và 17 tiến trình dừng đúng nguyên nhân |
| Compiler | Từ chối 35 fixture, kiểm tra riêng import của client |
| Port và lint | 12 tên port, 7 test lint và 0 cảnh báo BoardPort |
| CocoaPods | 282 test |
| Template | 7 biến thể có IOInterface, 19 biến thể Board và kiểm tra module CLI cùng client |
| Public API | Hai graph từ swiftinterface có cùng SHA-256 với 152 node cấp cao nhất |

### Coverage sau khi tách BoardyLegacy

G2 đo được 4.855/5.919 dòng Boardy (82,02%), 3.255/3.853 dòng Core (84,48%), 185/345 dòng BoardyLegacy (53,62%) và 416/511 dòng ExampleFeatures (81,41%). Việc chuyển file sang adapter làm thay đổi mẫu số của từng target.

### Các hành vi được bổ sung trước khi tách BoardyLegacy

| SwiftPM Debug | Trước | Sau | Dòng đã chạy |
|---|---:|---:|---:|
| Boardy | 80,38% | 80,67% | 4.942/6.126 |
| Trong đó Boardy/Core | 81,89% | 82,34% | 3.329/4.043 |
| BoardyExampleFeatures | 78,52% | 78,52% | 402/512 |
| BoardyLegacy | 70,37% | 70,37% | 95/135 |
| BoardyExample.app | 92,59% | 92,59% | 25/27 |

G2 tính riêng Core từ các file trong thư mục Boardy/Core thuộc target Boardy. Coverage theo dòng không đo số nhánh logic hoặc chứng minh an toàn kiểu tuyệt đối.

<a id="core-defenses"></a>

### Phân loại nhánh phòng vệ trong Boardy Core

Đối chiếu các dòng chưa chạy trong archive xccov của SwiftPM Debug với API mà client có thể gọi. Một dòng guard đã chạy vẫn có thể thiếu đối chứng cho nhánh từ chối. Các nhận định compile time dưới đây áp dụng cho client dùng API typed của Boardy.

| Ranh giới | Cơ chế bảo đảm | Bằng chứng và quyết định |
|---|---|---|
| Kiểu input, output, command và action | Compiler suy ra kiểu từ IO. Board phải triển khai handler tương ứng. | G3 kiểm tra PortWrongInput, TypedPayloads, MissingHandlers và PortForwarding. Không tạo payload sai bằng ép kiểu trong XCTest. |
| Nối port, Bus, relay, chuỗi và combined flow | Generic constraint kiểm tra kiểu giữa các đầu nối. Port mang hợp đồng nominal. | [PortForwarding](../../Example/Tests/CompileFailures/PortForwarding.swift.fixture) kiểm tra bốn diagnostic. ChainWrongFirstEdge, ChainWrongSecondEdge, CombinedWrongOutput và NominalRouting kiểm tra các đường còn lại. |
| Factory và registry động | Compiler buộc B.IO trùng IO. Giá trị ID, phạm vi đăng ký và owner do chương trình quyết định lúc chạy. | [PortRegistryTests](../../Example/Tests/PortTypeSafetyTests.swift) kiểm tra BoardProducer và BoardContainer khi producer ngoài trả đúng IO nhưng sai ID, alias sai đích, lần thử lại hợp lệ và xung đột cục bộ phải chặn fallback. |
| Địa chỉ dành riêng và ID đã gắn hợp đồng | BoardID có thể đến từ chuỗi hoặc instance khác. Generic không chứng minh nội dung của ID. | [ContractProbe](../../Example/Tests/ContractFailures/ContractProbe.swift) kiểm tra wildcard, hậu tố gateway, địa chỉ barrier và đổi hợp đồng của ID. Đối chứng tạo lại port cùng hợp đồng. |
| Giao sự kiện và hàng đợi | Kiểu đúng vẫn có thể đến trễ, bị phát lại hoặc thuộc lần cài đặt cũ. | PortDeliveryTests kiểm tra nguồn, đích và kênh. PortBarrierTests kiểm tra thứ tự khi callback tự tạo yêu cầu mới và khi clearActiveBoards hủy cả yêu cầu đang chạy lẫn yêu cầu chờ. |
| Combined flow | Compiler kiểm tra kiểu của specification. Thứ tự xóa batch và lifetime của target phụ thuộc runtime. | [CombinedFlowSpecificationTests](../../Example/Tests/CombinedFlowSpecificationTests.swift) kiểm tra output tái nhập thuộc batch kế tiếp và subscriber còn sống vẫn nhận dữ liệu khi target khác được nhả. |
| Vận chuyển raw và API legacy | Client v1 có thể chọn sai kiểu dù code biên dịch. Các cast bên trong CombinedFlow, BoardFlow và InteractableBoard vẫn là phòng vệ runtime. | Probe legacyCommand đối chiếu command Int hợp lệ với String sai kiểu. Giữ kiểm tra mismatch input và flow. Không nhân bản test ép sai từng vị trí tuple của mọi overload. |
| Context và vòng đời barrier | Cấu trúc UIKit và trạng thái owner có thể thay đổi sau khi đăng ký. | [ContextTests](../../Example/Tests/ContextTests.swift), probe context và [ActivatableBarrierBoardTests](../../Example/Tests/ActivatableBarrierBoardTests.swift) kiểm tra giải phóng, chuyển owner và phục hồi sau lỗi cài đặt. |

Các nhánh kiểm tra token nội bộ, trạng thái chuyển tiếp không còn hiệu lực và owner đã biến mất giữa hai lần kiểm tra vẫn cần giữ. Chúng không được compiler bảo đảm. Chưa có đường gọi ổn định để tái hiện từng thời điểm qua API công khai. Không sửa trạng thái private hoặc dựa vào thời gian chờ để kích hoạt chúng. Các nhánh chỉ in log và mô tả debug không có hợp đồng hành vi riêng.

So với lượt trước, 18 dòng Core bổ sung nằm trong MotherboardType, Motherboard, BoardProducer và BoardContainer. Hai test combined flow bổ sung kiểm tra kết quả và thứ tự trên các dòng đã từng chạy.

### Giới hạn của số đo

XCUITest và các tiến trình kiểm tra trap chạy riêng, không cộng vào coverage của hai suite XCTest. Do đó tỷ lệ của ExampleFeatures giữ nguyên dù đã kiểm tra nút xác nhận đăng xuất. Một số nhánh phòng vệ của barrier, đường xử lý payload sai kiểu của API cũ và tiện ích mẫu vẫn chưa được kiểm tra hết.

Ở lần đo ban đầu trên iPhone 17 Simulator với iOS 27.3 và Xcode 27.3, deployment target kiểm thử 15.0 gây cảnh báo linker của XCTest. Lần đo đó cũng ghi nhận cảnh báo `weak var` và API deprecated trong test tương thích v1. Xem [cấu hình kiểm thử hiện tại](testing.md#deployment-target). Hai client smoke dùng lần lượt Swift 5 và Swift 6 language mode. Chưa xác minh runtime iOS 15.

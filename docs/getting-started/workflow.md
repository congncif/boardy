# Từ module đến workflow

Bắt đầu từ [Starter đã chạy](bootstrap.md). Có hai bài tập độc lập. Thêm **Review** vào Checkout khi cùng một nhóm sở hữu hai màn hình. Tách **History** thành module riêng khi cần công khai một contract có thể tái sử dụng.

## Đọc cấu trúc một module

```text
Modules/Checkout/
├── Package.swift
├── Checkout.podspec
├── CheckoutPlugins.podspec
├── IO/Interface/
│   ├── CheckoutInOut.swift
│   └── CheckoutIOInterface.swift
└── Sources/
    ├── Integration/CheckoutModulePlugin.swift
    └── Components/Microboards/Checkout/
        ├── CheckoutBoard.swift
        ├── CheckoutBuilder.swift
        ├── CheckoutViewController.swift
        ├── CheckoutInteractor.swift
        └── CheckoutPresenter.swift
```

| Target | Sở hữu | Dependency |
|---|---|---|
| Checkout | Enum `CheckoutIO`, kiểu dữ liệu public, ID internal và public port `.checkout` | Boardy |
| CheckoutPlugins | Board, VIP, Builder, launcher và registration | Boardy, Checkout |
| Starter | Cài launcher, chọn context, nối các bước | Boardy, IO và Plugins của các feature |

Caller khác chỉ import Checkout để gọi port. Boardy dùng chung tiến trình với app. SwiftPM và CocoaPods đọc cùng cây nguồn, mỗi app chọn một hệ quản lý dependency. Nếu thêm storyboard, XIB hoặc asset vào plugin, khai báo resource ở target Plugins trong Package.swift khi cần, ví dụ `resources: [.process("Resources")]` cho `Sources/Resources`. Podspec đã có glob cho storyboard, XIB, strings và xcassets.

## Board và Component

**VIP là lựa chọn khuyến nghị** cho màn hình có nghiệp vụ. Xem [Builder](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___Builder.swift) của scaffold. ViewController giữ Interactor. Interactor nhận input và chuyển kết quả cho Presenter. Presenter giữ tham chiếu yếu về view và chuyển kết quả thành nội dung hiển thị. Board chỉ quản lý việc mở, đóng và gửi kết quả ra ngoài.

| Architecture | Dùng khi | Đường đi của sự kiện |
|---|---|---|
| VIP | Loading, validation, nhiều trạng thái hiển thị | View → Interactor → Presenter → View |
| MVC | Form hoặc danh sách ngắn | ViewController → Controller → View qua `Viewable` |
| SwiftUI | View được mô tả từ state | ContentView → Controller → Presenter → ViewState. Hosting controller nối UIKit với Board |

### Interface giữa Board và Component

Áp dụng cùng một quy ước cho VIP, MVC và SwiftUI. Builder lắp các đối tượng cụ thể rồi trả interface. View hoặc hosting controller giữ các đối tượng cần thiết để vận hành màn hình. Board chỉ dùng interface trong lúc lắp đặt, nối bus và trình bày UI. UIKit quản lý màn hình sau khi present.

| Chiều | Giao thức | Ví dụ |
|---|---|---|
| View → Board | `ActionDelegate` giữ yếu, kèm nguồn khi cần phản hồi | `actionDelegate?.close(from: self)` |
| Interactor hoặc Controller → Board | `ControlDelegate` | `delegate?.performCompletion(output)` chuyển kết quả nghiệp vụ cho Board |
| Board → View | Bus đích `UserInterface` | Đóng đúng màn hình đã gửi yêu cầu |
| Board → Controller | Bus đích `Controllable` | Chuyển lệnh refresh cho các controller đã đăng ký |
| Board → Motherboard | Typed output | `sendOutput(orderID)` kích hoạt bước đã nối |

Board không giữ controller hay tìm lại component từ danh sách theo dõi. `watch(content:)` là công cụ tracing tùy chọn khi điều tra lỗi. Scaffold và template mặc định bỏ qua bước này. Bỏ toàn bộ tracing phải giữ nguyên hành vi nghiệp vụ.

### Event Bus trả về đúng nguồn

Trong [scaffold VIP](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___Protocols.swift), Builder gán delegate yếu cho view. Khi người dùng chạm nút, [view](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___ViewController.swift) vô hiệu hóa nút và gọi `actionDelegate?.close(from: self)`. [CheckoutBoard](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___Board.swift) chuyển nguồn đó vào bus của Board.

```swift
private let dismissBus = Bus<CheckoutUserInterface>()

func activate(with input: IO.Input) {
    let screen = builder.build(withDelegate: self, input: input)
    dismissBus.connect(target: screen) { [weak self] target, source in
        guard target === source else { return }
        target.dismiss(animated: true) { [weak self] in
            self?.sendOutput(())
            self?.complete(true)
        }
    }
    motherboard.putIntoContext(screen)
    rootViewController.present(screen, animated: true)
}

func close(from source: CheckoutUserInterface) {
    dismissBus.transport(input: source)
}
```

Nối bus trong `activate` sau khi build và trước khi present. Bus giữ yếu đích nhưng mọi đích còn sống đều nhận sự kiện. Nếu A và B cùng tồn tại, A gửi yêu cầu đóng thì chỉ A được dismiss. So sánh với nguồn thật trong payload. So sánh với biến cục bộ đã bắt trong closure sẽ luôn khớp với chính đích của closure đó.

[Login](../../Example/submodules/Authentication/Sources/Components/Microboards/Login/LoginBoard.swift) dùng payload gồm màn nguồn và User. Interactor cập nhật trạng thái rồi Presenter báo thành công cho view. View gửi delegate kèm `self`. Board chỉ phát User sau khi màn nguồn đóng xong. [Test hai màn cùng tồn tại](../../Example/submodules/Tests/ExampleFeatureTests.swift) kiểm tra chọn đích, thứ tự output và giải phóng màn hình.

### Tín hiệu do Board khởi phát

Nếu một command cần refresh **mọi** controller còn sống, thêm `refresh()` vào `ReviewControllable` và triển khai trong Interactor. Khai báo `ReviewIO.Command` có case `refresh`. Nối bus trước khi hiển thị.

```swift
// Thuộc tính của ReviewBoard
private let refreshBus = Bus<Void>()

// Trong activate, ngay sau khi có component
refreshBus.connect(target: component.controller) { target, _ in
    target.refresh()
}

// Phương thức của ReviewBoard
func handle(command: IO.Command) {
    switch command {
    case .refresh: refreshBus.transport(input: ())
    }
}
```

Dùng `Bus<Void>` khi chủ đích là gửi cho tất cả hoặc chỉ có một đích sống. Khi cần chọn một đích mà sự kiện không đến từ đối tượng đó, tạo ID tại activation, truyền qua input/output của bước con và so khớp ở từng subscriber. Template **Attachable** minh họa việc chọn controller theo ID. Đăng ký flow một lần và chỉ nối bus khi đã có đích. Giữ thao tác UIKit trên main thread.

## Thêm Review vào Checkout

Mục tiêu là **Start → Checkout · Continue → Confirm → Receipt · Continue → Done**.

1. Cài template bằng `bash "$BOARDY_PATH/tools/install-template.sh"`. Trong Xcode chọn **New File from Template → Boardy v2 IO Interface**. Đặt **Module Name** là `Review`, **Port Name** là `review`, **Access Level** là `Public`. Lưu vào `Modules/Checkout/IO/Interface/Review`.
2. Tạo **Boardy v2 Full UI Board** ở `Modules/Checkout/Sources/Components/Microboards/Review`. Dùng cùng `Review` và `review`. Chọn **VIP**, bật **Use Interface Module**, điền **Interface Module Name** là `Checkout`, bỏ chọn **Generate XIB / Storyboard**. Các file này thuộc CheckoutPlugins. Đừng thêm chúng vào target Starter.
3. Trong `ReviewViewController.setupView()`, giữ màu nền rồi thêm nút xác nhận.

```swift
let button = UIButton(type: .system)
button.setTitle("Confirm", for: .normal)
button.translatesAutoresizingMaskIntoConstraints = false
view.addSubview(button)
NSLayoutConstraint.activate([
    button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
    button.centerYAnchor.constraint(equalTo: view.centerYAnchor)
])
button.addAction(UIAction { [weak self, weak button] _ in
    guard let self else { return }
    button?.isEnabled = false
    self.actionDelegate.close(from: self, isDone: true)
}, for: .touchUpInside)
```

4. Trong `ReviewBoard`, tìm completion của `dismiss` trong handler `dismissBus`. Thay dòng `self?.complete(isDone)` bằng hai dòng sau. Hủy chỉ kết thúc bước. Xác nhận mới phát output để đi tiếp.

```swift
if isDone { self?.sendOutput(()) }
self?.complete(isDone)
```

5. Trong `CheckoutModulePlugin.swift`, thêm phần tử dưới đây sau factory Checkout trong mảng `modulePlugins`. Ngăn cách hai phần tử bằng dấu phẩy. Chỉ cần một launcher cho Checkout.

```swift
TypedModuleBuilderPlugin(port: .review) { id, _, local in
    ReviewBoardFactory.make(identifier: id, producer: local)
}
```

6. Trong AppDelegate.swift, **thay** đăng ký hai bước bằng `main.registerFlowSteps(.checkout ->> .review ->> .receipt)`. Giữ observer của Receipt. Nếu giữ cả flow cũ, Checkout có thể kích hoạt hai màn cùng lúc.
7. Chèn `"Confirm"` giữa `"Checkout · Continue"` và `"Receipt · Continue"` trong StarterUITests.swift. Với CocoaPods, chạy lại `pod install`. Chạy lệnh test ở [bootstrap](bootstrap.md). Kiểm tra chạm Confirm đúng một lần và Done chỉ xuất hiện sau Receipt.

## Thêm module History

Từ thư mục chứa Starter.xcodeproj, chạy lệnh sau.

```bash
mkdir -p Modules/History
(cd Modules/History && bash "$BOARDY_PATH/tools/init-module.sh" History)
```

- **SwiftPM** thêm local package `Modules/History`, link `History` và `HistoryPlugins` vào Starter.
- **CocoaPods** đổi danh sách Podfile thành `%w[Checkout Receipt History]`, rồi chạy `pod install`.
- **App** import `History`, `HistoryPlugins` và thêm `.install(launcherPlugin: HistoryLauncherPlugin())` trước `.initialize()`.
- Nối `main.registerFlowSteps(.checkout ->> .receipt ->> .history)` thay flow cũ. Nếu đã thêm Review thì giữ `.review` trước `.receipt`. Chuyển observer Done từ `main.io(.receipt).flow` sang `main.io(.history).flow`. Chèn `"History · Continue"` trước `"Done"` trong UI test rồi chạy lại.

### Đổi màn mẫu thành tính năng thật

1. Chọn dữ liệu của feature trong `HistoryInOut.swift`. Giữ ID đã công bố trong `HistoryIOInterface.swift` khi chỉ thay giao diện.
2. Truyền dependency từ `HistoryLauncherPlugin` qua Board và Builder tới Interactor. Thực hiện truy vấn, validation và quyết định khi nào thành công trong Interactor.
3. Thay chuỗi mẫu ở Presenter bằng view state. ViewController hiển thị state và chuyển thao tác của người dùng vào Interactor. Chỉ phát sự kiện hoàn tất khi nghiệp vụ đã thành công.
4. Nếu feature cần gọi một service bên ngoài, thêm dependency vào **IO của service đó** trong target sử dụng. Với SwiftPM, khai báo package và product tương ứng. Với CocoaPods, thêm `s.dependency` trong podspec của target. Khi chỉ cần nối output sang bước khác, giữ quan hệ đó trong composition root như Checkout và Receipt.
5. Viết test cho thành công, hủy và thao tác lặp. Sau khi thay tiêu đề nút, cập nhật UI test hoặc đặt accessibility identifier ổn định.

## Giao tiếp giữa các Board

| Ý định | API | Ví dụ |
|---|---|---|
| Bắt đầu | `activation.activate(with:)` hoặc `activate()` khi Input là Void | Nút Start kích hoạt Checkout |
| Kết quả nghiệp vụ | `sendOutput`, `flow.handle`, `->>` | Receipt nhận kết quả Checkout |
| Điều khiển bước đang chạy | `interaction`, `handle(command:)` | Yêu cầu refresh |
| Sự kiện phụ | `broadcastAction`, `actionFlow` | Theo dõi thao tác riêng với output |
| Kết thúc vòng đời | `complete(isDone)` | Đóng bước khi hủy |

`->>` yêu cầu Output bên trái bằng Input bên phải. Muốn truyền mã đơn hàng, đổi `CheckoutIO.Output` và `ReceiptIO.Input` thành `String`, phát `sendOutput(orderID)` sau khi lưu, đọc `input` ở ReceiptInteractor. Nếu có Review ở giữa, cập nhật cả Input và Output của Review rồi chuyển tiếp mã đã xác nhận. Với nhiều bước cùng kiểu, UI test vẫn cần kiểm tra đúng thứ tự nghiệp vụ.

## Case study trong repo

- [Login](../guides/examples/login-port.md) cho contract public và implementation tách target.
- [Dashboard](../guides/examples/dashboard-void-port.md) cho entry point không cần input và điều phối từ root.
- [EmployeeManagement](../guides/examples/employee-management-nested-port.md) cho workflow con có registry riêng. Parent công khai một port, giữ EmployeeList nội bộ.
- [PortChainTests](../../Example/Tests/PortChainTests.swift) cho chuỗi ba bước đổi kiểu từ số sang chuỗi, Bool và điểm số. [Fixture cạnh thứ hai](../../Example/Tests/CompileFailures/ChainWrongSecondEdge.swift.fixture) kiểm tra compiler từ chối ghép sai.

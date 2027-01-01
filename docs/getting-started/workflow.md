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

Trong [scaffold VIP](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___Protocols.swift), Builder gán delegate yếu cho view. Khi người dùng chạm nút, [view](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___ViewController.swift) gọi `actionDelegate?.close(from: self)`. [CheckoutBoard](../../tools/templates/v2/Module/Sources/Components/Microboards/___FEATURE___/___FEATURE___Board.swift) chuyển nguồn đó vào bus của Board.

```swift
private let dismissBus = Bus<(source: UIViewController, value: Void)>()

func activate(with input: IO.Input) {
    let screen = builder.build(withDelegate: self, input: input)
    dismissBus.connectDismissal(of: screen) { [weak self] _ in
        self?.sendOutput(())
        self?.complete(true)
    }
    motherboard.putIntoContext(screen)
    rootViewController.present(screen, animated: true)
}

func close(from source: CheckoutUserInterface) {
    dismissBus.transport(input: (source, ()))
}
```

Nối bus một lần cho mỗi màn hình trước khi present. Gửi sự kiện UI trên main thread. Bus giữ yếu màn hình và so sánh nguồn bằng `===`. Chỉ handler của A nhận tín hiệu từ A, nhưng phạm vi miễn nhiệm gồm **A và mọi màn hình phía sau A**. B và C không nhận thêm tín hiệu completion từ bus.

Đoạn trên dùng scaffold của `init-module.sh`. [Full UI Board trong Xcode](../reference/templates.md#đóng-màn-hình-từ-full-ui-board) dùng `Bool` để phân biệt xác nhận và hủy nghiệp vụ. ViewController gọi `requestClose(isDone:)`. Trong SwiftUI, `interoperator` chuyển yêu cầu từ ContentView tới hosting controller.

### Quay về context trước hoặc giữ lại màn nguồn

Với luồng `Home → Giỏ hàng → Đơn hàng → Thanh toán`, hãy chọn màn làm mốc theo đích cần quay về. Khi người dùng bấm **Xong**, hai cách sau đều đưa họ về Home. Chỉ gọi một trong hai.

```swift
cart.dismissContext()       // Miễn nhiệm Giỏ hàng và mọi bước sau nó.
home.dismissChildContexts() // Giữ Home và miễn nhiệm mọi bước sau Home.
```

Cả hai phương thức thuộc [UIViewController](../../Boardy/Core/Utils/UIViewController+Dismissal.swift), dùng độc lập với Bus. `connectDismissal(of:)` có cùng phạm vi với `dismissContext()`. Nếu nút nằm trên Thanh toán, gọi lệnh trên Giỏ hàng hoặc Home như trên. Gọi `dismissContext()` trên Thanh toán sẽ quay lại Đơn hàng.

Khi cần giữ nguồn và nhận yêu cầu qua [Bus](../../Boardy/Core/Board/Bus+Source.swift), dùng `connect(source:)`. Ví dụ này giữ Home và gọi hàm cập nhật sau khi các màn con đã đóng.

```swift
let returnBus = Bus<(source: UIViewController, value: Void)>()
returnBus.connect(source: home) { target, _ in
    target.dismissChildContexts {
        target.title = "Đã thanh toán"
    }
}
returnBus.transport(input: (home, ()))
```

Nếu Home đã ở đích, completion của `dismissChildContexts` chạy ngay. `connect(source:)` chỉ lọc nguồn. Cơ chế bỏ qua yêu cầu trùng trong lúc chuyển cảnh thuộc về `connectDismissal(of:)`.

| Luồng | `a.dismissContext()` | `a.dismissChildContexts()` |
| --- | --- | --- |
| P push A → B → C | Pop thẳng về P | Pop thẳng về A |
| P present A, A present B, B present C | Trở về P | Trở về A |
| P push A → B, B present C | Đóng C rồi pop về P | Đóng C rồi pop về A |
| P present navigation có A làm root, A push B | Đóng navigation, trở về P | Giữ navigation, pop về A |

P có thể nằm giữa stack. Controller nhúng dùng vị trí của màn cha trên stack. Nếu A là root cố định của navigation trong cửa sổ ứng dụng, cả hai phương thức giữ A và đóng các màn phía sau.

Mỗi lệnh dùng tối đa một animation. Với một modal đơn, kể cả sheet, hoặc một lần pop, UIKit điều khiển transition và có thể dùng custom animator của ứng dụng. Với nhiều modal hoặc modal phủ lên stack cần pop, Boardy chụp toàn bộ `UIWindow` chứa màn trên cùng. Boardy đợi mỗi lần dismiss không animation hoàn tất rồi mới đóng lớp tiếp theo để cân bằng các cặp callback appearance. Nếu cần, Boardy pop thẳng về đích dưới lớp che rồi làm mờ snapshot một lần trong 0,25 giây. Truyền `animated: false` để bỏ hiệu ứng. Nếu không lấy được snapshot, Boardy vẫn đóng các lớp và bỏ qua hiệu ứng mờ.

Trên iPad, snapshot giữ cả vùng bên ngoài `formSheet` trong cùng cửa sổ. [Chạy sample và xem ảnh trong test artifact](dismissal-sample.md) để đối chiếu màu nền trước và sau khi đóng.

UIKit vẫn quản lý lifecycle. `viewDidAppear` của B có thể chạy trong lúc người dùng vẫn nhìn thấy C. Với tác vụ chỉ dành cho đích như tải lại đơn hàng hoặc ghi nhận hoàn tất thanh toán, đặt lệnh trong completion hoặc flow nhận output sau khi đóng. Boardy gọi completion một lần cho yêu cầu thành công, sau khi gỡ snapshot nếu có.

### Hủy transition và thử lại

`connectDismissal(of:)` bỏ qua tín hiệu trùng trên cùng kết nối trong lúc đóng màn hình. Nếu người dùng hủy interactive transition do yêu cầu này khởi tạo, màn nguồn vẫn mở. Boardy bỏ payload của lần hủy và không gọi completion. Lần nhấn tiếp theo dùng lại kết nối cũ. Khi đóng thành công, completion nhận đúng một lần giá trị của lần thử lại. Thao tác vuốt đóng sheet trực tiếp qua UIKit không tự phát event vào Bus.

Hủy transition khác với gửi `isDone: false`. Nếu người dùng chọn nút Hủy của nghiệp vụ và màn hình đóng thành công, Board vẫn nhận `false`. Với code đã sinh trước đây, bỏ dòng `button.isEnabled = false` trong action đóng màn hình để người dùng có thể thử lại.

### Lọc sự kiện theo nguồn

Khi chỉ cần lọc nguồn, dùng `connect(source:)` với tuple có nhãn `source` và `value`. Ví dụ sau chỉ đổi tiêu đề của màn hình phát sự kiện.

```swift
let titles = Bus<(source: UIViewController, value: String)>()
titles.connect(source: screen) { target, title in
    target.title = title
}
titles.transport(input: (screen, "Xác nhận"))
```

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

Với [CLI](../reference/tools.md#sổ-lệnh-sinh-file-cho-agent), chạy hai lệnh sau từ thư mục chứa Starter.xcodeproj rồi tiếp tục ở bước 3. Checkout đã có launcher.

```bash
python3 "$BOARDY_PATH/tools/generate.py" io Review --target Checkout \
  --output Modules/Checkout/IO/Interface/Review
python3 "$BOARDY_PATH/tools/generate.py" ui Review --architecture vip --interface-module Checkout \
  --target CheckoutPlugins --output Modules/Checkout/Sources/Components/Microboards/Review
```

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
button.addAction(UIAction { [weak self] _ in
    self?.requestClose(isDone: true)
}, for: .touchUpInside)
```

4. Trong `ReviewBoard`, tìm closure của `dismissBus.connectDismissal(of:)`. Thay dòng `self?.complete(isDone)` bằng hai dòng sau. Hủy chỉ kết thúc bước. Xác nhận mới phát output để đi tiếp.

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

6. Trong closure `initialize` của AppDelegate.swift, giữ các khai báo IO cùng handler của Home và Receipt. **Thay** handler Checkout hiện tại bằng đoạn sau. Nếu giữ cả handler cũ, Checkout có thể mở hai màn cùng lúc.

```swift
let review = main.io(.review)
checkout.flow.handle {
    review.activation.activate()
}
review.flow.handle {
    receipt.activation.activate()
}
```

7. Chèn `"Confirm"` giữa `"Checkout · Continue"` và `"Receipt · Continue"` trong StarterUITests.swift. Với CocoaPods, chạy lại `pod install`. Chạy lệnh test ở [bootstrap](bootstrap.md). Kiểm tra chạm Confirm đúng một lần và Done chỉ xuất hiện sau Receipt.

## Thêm module History

Từ thư mục chứa Starter.xcodeproj, chạy lệnh sau.

```bash
mkdir -p Modules/History
(cd Modules/History && bash "$BOARDY_PATH/tools/init-module.sh" History)
```

- **SwiftPM** thêm local package `Modules/History`, link `History` và `HistoryPlugins` vào Starter.
- **CocoaPods** đổi danh sách Podfile thành `%w[Checkout Receipt History]`, rồi chạy `pod install`.
- **App** import `History`, `HistoryPlugins` và thêm `.install(launcherPlugin: HistoryLauncherPlugin())` trước `.initialize { main in … }`.
- Trong `launchSettings`, thay handler `receipt.flow.handle` đang kích hoạt Home bằng hai handler dưới đây. Giữ nguyên các bước dẫn tới Receipt, kể cả Review nếu đã thêm. Chèn `"History · Continue"` sau `"Receipt · Continue"` trong danh sách nút của UI test rồi chạy lại.

```swift
let history = main.io(.history)
receipt.flow.handle {
    history.activation.activate()
}
history.flow.handle {
    home.activation.activate(with: .finished)
}
```

### Đổi màn mẫu thành tính năng thật

1. Chọn dữ liệu của feature trong `HistoryInOut.swift`. Giữ ID đã công bố trong `HistoryIOInterface.swift` khi chỉ thay giao diện.
2. Truyền dependency từ `HistoryLauncherPlugin` qua Board và Builder tới Interactor. Thực hiện truy vấn, validation và quyết định khi nào thành công trong Interactor.
3. Thay chuỗi mẫu ở Presenter bằng view state. ViewController hiển thị state và chuyển thao tác của người dùng vào Interactor. Chỉ phát sự kiện hoàn tất khi nghiệp vụ đã thành công.
4. Nếu feature cần gọi một service bên ngoài, thêm dependency vào **IO của service đó** trong target sử dụng. Với SwiftPM, khai báo package và product tương ứng. Với CocoaPods, thêm `s.dependency` trong podspec của target. Khi chỉ cần nối output sang bước khác, giữ quan hệ đó trong composition root như Checkout và Receipt.
5. Viết test cho thành công, hủy và thao tác lặp. Sau khi thay tiêu đề nút, cập nhật UI test hoặc đặt accessibility identifier ổn định.

## Giao tiếp giữa các Board

| Ý định | API | Ví dụ |
|---|---|---|
| Bắt đầu | `activation.activate(with:)` hoặc `activate()` khi Input là Void | Home phát output khi chạm Start, handler kích hoạt Checkout |
| Kết quả nghiệp vụ | `sendOutput`, `flow.handle`, `flow.addTarget` | Receipt nhận kết quả Checkout |
| Điều khiển bước đang chạy | `interaction`, `handle(command:)` | Yêu cầu refresh |
| Sự kiện phụ | `broadcastAction`, `actionFlow` | Theo dõi thao tác riêng với output |
| Kết thúc vòng đời | `complete(isDone)` | Đóng bước khi hủy |

### Chọn đích theo kết quả

Cách thông thường là đọc Output của Board nguồn trong `flow.handle`, chọn hành động rồi truyền đúng Input cho Board đích. Ví dụ, để chuyển mã đơn hàng, đổi `CheckoutIO.Output` và `ReceiptIO.Input` thành `String`. Checkout gọi `sendOutput(orderID)` sau khi lưu thành công. Trong app, thay handler Checkout bằng đoạn sau.

```swift
checkout.flow.handle { orderID in
    guard !orderID.isEmpty else { return }
    receipt.activation.activate(with: orderID)
}
```

Khi mỗi kết quả có ý nghĩa khác nhau, dùng enum và `switch` như [DashboardModulePlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift). Swift kiểm tra kiểu của từng lần gọi activation. Handler có thể bỏ qua sự kiện, chuyển đổi dữ liệu hoặc chọn nhiều đích. Nếu handler cần một đối tượng nhận sự kiện, dùng `flow.addTarget` với đối tượng đó để Boardy tham chiếu yếu.

### Khi nào dùng `->>`

Trong Starter ban đầu, Checkout phát một kết quả Void sau khi đóng màn hình. Nếu mọi kết quả đều dẫn thẳng tới Receipt, có thể **thay** handler Checkout bằng `main.registerFlowSteps(.checkout ->> .receipt)`. Giữ handler của Home để kích hoạt Checkout và handler của Receipt để kích hoạt lại Home với `.finished`.

Swift kiểm tra `Output == Input` ở từng cặp **typed port** ngay khi build. Kiểu trùng nhau chưa bảo đảm đúng thứ tự hoặc đúng số lần gọi. Nếu Checkout phát hai lần, Receipt sẽ được kích hoạt hai lần. Xem [ví dụ so sánh và các fixture lỗi](../guides/flows-and-lifetime.md#nối-trực-tiếp-bằng-typed-port).

## Case study trong repo

- [Login](../guides/examples/login-port.md) cho contract public và implementation tách target.
- [Dashboard](../guides/examples/dashboard-void-port.md) cho entry point không cần input và điều phối từ root.
- [EmployeeManagement](../guides/examples/employee-management-nested-port.md) cho workflow con có registry riêng. Parent công khai một port, giữ EmployeeList nội bộ.
- [PortChainTests](../../Example/Tests/PortChainTests.swift) cho chuỗi ba bước đổi kiểu từ số sang chuỗi, Bool và điểm số. [Fixture cạnh thứ hai](../../Example/Tests/CompileFailures/ChainWrongSecondEdge.swift.fixture) kiểm tra compiler từ chối ghép sai.

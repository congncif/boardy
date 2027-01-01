# Tạo BoardPort bằng Xcode hoặc CLI

Agent và script có thể [sinh trực tiếp từ dòng lệnh](#dòng-lệnh). Xcode và CLI dùng chung các file mẫu.

Chạy `bash tools/install-template.sh` hoặc `bash tools/install-template.sh --v2` từ gốc repo để cài 4 template **Boardy v2** dùng `BoardPort`. Script thay toàn bộ các gói Boardy trùng tên, gỡ v1 cùng Service Map và giữ nguyên template khác. Sao lưu trước nếu đã tùy biến các gói này. Dùng `--v1` để chuyển về bộ cũ hoặc đặt `BOARDY_TEMPLATE_DIR` để cài riêng. Nguồn [đóng gói sẵn](../../tools/templates/README.md) hỗ trợ cài offline.

Template IOInterface v2 dùng SPI khai báo port, giữ ID internal và chỉ sinh `BoardPort` public. Caller dùng `main.io(.port)`. Với template v1 trên 2.0, link `BoardyLegacy` và import cả hai module trong từng file dùng map hoặc destination cũ. Xem [giới hạn migration](../migrations/2.0.md).

## Chọn cách tạo UI

Trong **Boardy v2 Full UI Board**, MVC và VIP có checkbox **Generate XIB / Storyboard** cho cả IO nội bộ và **Use Interface Module**.

- Mặc định bỏ chọn. Builder khởi tạo `LoginViewController()`. Viết giao diện trong `setupView()`, không cần resource hay `Bundle.module`.
- Khi chọn, Xcode tạo thêm `LoginViewController.storyboard` như trước. Đưa storyboard vào cùng target với controller. Với Swift Package, khai báo resource trong target để có `Bundle.module`.

Template hiện có storyboard, chưa có mẫu XIB riêng. SwiftUI luôn dùng `ContentView` bằng code.

## Đóng màn hình từ Full UI Board

Chọn lệnh theo đích cần quay về. Trong luồng `Home → A → B → C`, yêu cầu đóng từ A đưa người dùng về Home kể cả khi C đang hiển thị. Để quay về A, gọi `a.dismissChildContexts()`. Xem [bảng đích đến cho push, modal và luồng kết hợp](../getting-started/workflow.md#quay-về-context-trước-hoặc-giữ-lại-màn-nguồn).

| Nơi xử lý thao tác | Xác nhận | Hủy nghiệp vụ |
| --- | --- | --- |
| MVC hoặc VIP, trong ViewController hoặc IBAction | `requestClose(isDone: true)` | `requestClose(isDone: false)` |
| SwiftUI, trong ContentView | `interoperator.requestClose(isDone: true)` | `interoperator.requestClose(isDone: false)` |

SwiftUI đã có nút **Xong**. Proxy giữ yếu hosting controller. Cả ba biến thể đều chuyển chính controller đang yêu cầu đóng qua `actionDelegate?.close(from: self, isDone: isDone)`. Builder gán delegate, Board nối bus một lần cho mỗi controller trước khi present.

```swift
// Trong activate(with:), sau khi Builder trả về viewController
dismissBus.connectDismissal(of: viewController) { [weak self] isDone in
    self?.complete(isDone)
}
```

Full UI Board mặc định chỉ gọi `complete(isDone)`. Nếu bước tiếp theo cần mở UI sau khi đóng, phát `sendOutput` trong closure trên, trước `complete`. Xem [Review trả Void](../getting-started/workflow.md#thêm-review-vào-checkout) và [Login trả User](../guides/examples/login-port.md). `performCompletion(output)` phát output ngay khi được gọi. Chỉ chọn một nơi phát cùng kết quả để tránh kích hoạt bước kế tiếp hai lần.

Scaffold VIP của `init-module.sh` chỉ có nút **Continue**. View gọi `actionDelegate?.close(from: self)` với payload `Void`. Sau khi đóng thành công, Board gọi `sendOutput(())` rồi `complete(true)`.

## Cập nhật Board đã sinh

1. Cài lại template phù hợp với phiên bản Boardy. Installer chỉ thay template trong Xcode. Các file Swift đã tạo cần cập nhật trong project. Với `--v1`, installer ghép [extension private](../../tools/templates/v1/Bus+Source.swift) vào từng Full UI Board để dùng được Bus cũ.
2. Đổi kiểu bus của Full UI Board thành `Bus<(source: UIViewController, value: Bool)>`. Trong `close(from:isDone:)`, gọi `dismissBus.transport(input: (source, isDone))` trên main thread. Dùng đúng controller mà Builder trả về làm nguồn.
3. Thay toàn bộ handler `connect(target:)` tự so sánh nguồn, kiểm tra top, pop và dismiss bằng `connectDismissal` ở trên. Khi nâng lên v2, gỡ bản extension private do installer v1 ghép vào file. Giữ các xử lý nghiệp vụ trong completion thành công.
4. Nối nút với delegate như trên. Giữ nút có thể bấm lại sau khi hủy transition. [Kiểm tra cancel rồi retry](testing.md#kiểm-tra-dismissal) và thử [sample trên iPad](../getting-started/dismissal-sample.md).

## Tạo Login trong Authentication

1. Trong Authentication, chọn **Boardy v2 IO Interface**, điền **Module Name** là `Login`, **Port Name** là `login`, **Access Level** là `Public`.
2. Khai báo `public typealias Output = User` trong `LoginIO` nếu cần trả về User. Đảm bảo kiểu User là public và Board gọi `sendOutput(user)` khi đăng nhập thành công.
3. Trong AuthenticationPlugins, chọn **Boardy v2 Full UI Board**. Điền `Login` và `login`, chọn VIP, MVC hoặc SwiftUI. Bật **Use Interface Module** và điền **Interface Module Name** là `Authentication`. Nếu bỏ chọn, template tạo IO nội bộ với ID như `.modLogin`.
4. Khi module chưa có launcher, dùng **Boardy v2 Module Integration** với cùng tên và module IO. Nếu đã có launcher, thêm factory sau vào `modulePlugins`. Mỗi ID chỉ đăng ký một lần trong cùng registry.

```swift
TypedModuleBuilderPlugin(port: .login) { id, _, local in
    LoginBoardFactory.make(identifier: id, producer: local)
}
```

Factory mặc định tạo Builder không có tham số. Truyền dependency ở factory như [Example Login](../../Example/submodules/Authentication/Sources/Integration/AuthenticationModulePlugin.swift). Khi tạo Board con, trả `LoginBoardFactory.registration(producer: local)` trong closure `registrations` của parent.

## Board không có UI

Mỗi biến thể có factory và typed registration, kể cả task và barrier. Factory chuyển tiếp ID được cấp. Với FlowBoard nhận command, triển khai closure `flowInteraction`.

Khi tách IO, chọn **Public Block Task**, **Public Single Task** hoặc **Public Single Result Task** tương ứng. Input của Block Task là `BlockTaskParameter<Payload, Output>`. Input của Barrier là `BarrierRequest<Output>`. Giữ cùng kiểu ở accessor. Điền các placeholder nghiệp vụ, đặc biệt là completion của task. Xem [ComponentKit](../guides/component-kit.md).

## Dòng lệnh

Ví dụ sau tạo Login với port `.login` trong hai target `Authentication` và `AuthenticationPlugins` ở thư mục tạm. Chạy từ gốc Boardy. Khi dùng trong app, thay `module` bằng đường dẫn module và kiểm tra launcher hiện có trước lệnh cuối.

```bash
module=$(mktemp -d)
python3 tools/generate.py io Login --target Authentication \
  --output "$module/IO/Interface/Login"
python3 tools/generate.py ui Login --target AuthenticationPlugins \
  --architecture vip --interface-module Authentication \
  --output "$module/Sources/Components/Microboards/Login"
python3 tools/generate.py integration Login --target AuthenticationPlugins \
  --interface-module Authentication --output "$module/Sources/Integration"
```

CLI chỉ tạo file. Kiểm tra membership của Swift và storyboard trong target, khai báo resource nếu cần và chạy lại `pod install` với CocoaPods. Nếu có launcher, bỏ lệnh cuối và [thêm factory vào launcher đó](#tạo-login-trong-authentication). Khi sinh task hoặc flow, CLI chuyển các placeholder nghiệp vụ thành `// TODO` và liệt kê trong `tasks` với `--json`. Hoàn thiện completion, đăng ký flow và activation trước khi chạy nghiệp vụ.

Để tạo trọn module mới, chạy `bash /path/to/boardy/tools/init-module.sh DADCheckout` trong thư mục trống. V2 mặc định sinh `DADCheckout`, `DADCheckoutPlugins`, port `.checkout`, VIP Board, launcher, Package.swift và hai podspec. Xem [sổ lệnh cho agent](tools.md#sổ-lệnh-sinh-file-cho-agent) và [hướng dẫn tạo app](../getting-started/bootstrap.md).

## Kiểm tra

Chuẩn bị Xcode, Git, Python 3, SwiftLint, Pods và simulator. Từ gốc repo chạy hai lệnh sau.

```bash
bash tools/verify-boardy-v2.sh
python3 tools/verify-templates.py
```

Lệnh thứ hai kiểm tra nâng cấp và cài lại trong thư mục tạm, đối chiếu với generator, chạy `python3 tools/test_generate.py`, typecheck Swift do CLI sinh cho iOS Simulator và biên dịch storyboard v2 bằng `ibtool`. Lệnh cũng kiểm tra v2 không còn ServiceMap và từ chối input sai kiểu. Thao tác trực tiếp trong wizard Xcode và logic nghiệp vụ tại các placeholder nằm ngoài phạm vi kiểm tra.

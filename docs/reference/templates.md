# Tạo BoardPort trong Xcode

Chạy `bash tools/install-template.sh` hoặc `bash tools/install-template.sh --v2` từ gốc repo để cài 4 template **Boardy v2** dùng `BoardPort`. Script thay toàn bộ các gói Boardy trùng tên, gỡ v1 cùng Service Map và giữ nguyên template khác. Sao lưu trước nếu đã tùy biến các gói này. Dùng `--v1` để chuyển về bộ cũ hoặc đặt `BOARDY_TEMPLATE_DIR` để cài riêng. Nguồn [đóng gói sẵn](../../tools/templates/README.md) hỗ trợ cài offline.

Template IOInterface v2 dùng SPI khai báo port, giữ ID internal và chỉ sinh `BoardPort` public. Caller dùng `main.io(.port)`. Với template v1 trên 2.0, link `BoardyLegacy` và import cả hai module trong từng file dùng map hoặc destination cũ. Xem [giới hạn migration](../migrations/2.0.md).

## Chọn cách tạo UI

Trong **Boardy v2 Full UI Board**, MVC và VIP có checkbox **Generate XIB / Storyboard** cho cả IO nội bộ và **Use Interface Module**.

- Mặc định bỏ chọn. Builder khởi tạo `LoginViewController()`. Viết giao diện trong `setupView()`, không cần resource hay `Bundle.module`.
- Khi chọn, Xcode tạo thêm `LoginViewController.storyboard` như trước. Đưa storyboard vào cùng target với controller. Với Swift Package, khai báo resource trong target để có `Bundle.module`.

Template hiện có storyboard, chưa có mẫu XIB riêng. SwiftUI luôn dùng `ContentView` bằng code.

## Quy ước giao tiếp

VIP, MVC và SwiftUI dùng [delegate và Event Bus](../getting-started/workflow.md#interface-giữa-board-và-component). View gọi `actionDelegate.close(from: self, isDone: true)` khi yêu cầu đóng. Controller dùng `performCompletion(output)` để báo kết quả nghiệp vụ. Board nối bus trước khi present và lọc đúng nguồn khi có nhiều màn hình. Template không cài sẵn tracing.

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

Trong thư mục trống, chạy `bash /path/to/boardy/tools/init-module.sh DADCheckout`. V2 mặc định sinh `DADCheckout`, `DADCheckoutPlugins`, port `.checkout`, VIP Board, launcher, Package.swift và hai podspec. Dùng `--v1` nếu cần bản cũ. Xem [từ điển tools](tools.md) và [hướng dẫn tạo app](../getting-started/bootstrap.md).

## Kiểm tra

Chuẩn bị Xcode, Git, Python 3, SwiftLint, Pods và simulator. Từ gốc repo chạy hai lệnh sau.

```bash
bash tools/verify-boardy-v2.sh
python3 tools/verify-templates.py
```

Lệnh thứ hai kiểm tra nâng cấp và cài lại trong thư mục tạm, đối chiếu với generator, typecheck Swift cho iOS Simulator và biên dịch storyboard bằng `ibtool`. Lệnh cũng kiểm tra v2 không còn ServiceMap và từ chối input sai kiểu. Trình tạo file trong Xcode và logic nghiệp vụ tại các placeholder nằm ngoài phạm vi kiểm tra.

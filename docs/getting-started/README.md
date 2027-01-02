# Bắt đầu với Boardy v2

Mục tiêu đầu tiên là chạy một app iOS có hai màn hình. Chạm **Start**, hoàn tất **Checkout**, sang **Receipt**, rồi quay về **Done**. Mỗi màn hình thuộc một module độc lập. App quyết định thứ tự chạy.

| Việc cần làm | Đọc ở đâu | Dấu hiệu hoàn thành |
|---|---|---|
| Thêm Boardy vào app hiện có | [Cài 2.0.0 bằng SwiftPM hoặc CocoaPods](installation.md) | Target import được `Boardy` và file lock ghi nhận 2.0.0 |
| Tạo app từ thư mục trống | [Bootstrap SwiftPM hoặc CocoaPods](bootstrap.md) | XCUITest đi hết bốn trạng thái |
| Hiểu cách app khởi động | [Composition root và PluginLauncher](bootstrap.md#composition-root) | Mỗi port có đúng một factory |
| Tạo module và thêm Board | [Từ module đến workflow](workflow.md) | Board mới chạy đúng thứ tự |
| Chọn VIP, MVC hoặc SwiftUI | [Board và Component](workflow.md#board-và-component) | UI phát sự kiện, Board trả output |
| Đóng một nhánh UI | [Event Bus và dismissal](workflow.md#event-bus-trả-về-đúng-nguồn) | Trở về đúng đích và chỉ phát kết quả sau khi đóng thành công |
| Quan sát dismissal trên iPad | [Sample formSheet](dismissal-sample.md) | Thấy snapshot toàn UIWindow và hiệu ứng về đích |
| Tra lệnh CLI | [Từ điển tools](../reference/tools.md) | Biết chạy lệnh nào, ở thư mục nào |

## Ba vai trò cần nhớ

- **Board** nhận input và thực hiện một bước. `CheckoutBoard` hiển thị màn hình và phát output sau khi đóng.
- **Motherboard** giữ registry, vòng đời và flow. Trong Starter, handler của `checkout.flow` trong `initialize` gọi `receipt.activation.activate()` khi Checkout phát kết quả.
- **Typed port** là điểm gọi có kiểu. `CheckoutIO` xác định dữ liệu. Caller gọi `main.io(.checkout).activation.activate()` mà không cần tên lớp triển khai.

Đọc sâu hơn về [mô hình Boardy](introducing-boardy.md), [đăng ký feature](adding-a-feature.md), [module và plugin](modules-and-plugins.md) và [deep link](deep-links.md).

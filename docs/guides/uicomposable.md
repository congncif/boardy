# Nối BoardPort với UIComposable 2.0

Dùng `makePlugin(for:id:onActivate:snapshot:)` khi một Board phát dữ liệu để hiển thị trong feed. Board giữ hợp đồng `BoardIO`. Plugin giữ output gần nhất và yêu cầu UIComposable cập nhật. Host quyết định vị trí và thời điểm cài hoặc gỡ plugin.

## Hiển thị output của một Board

Ví dụ dùng lại `FormatIOInterface.swift` và `FormatBoard.swift` trong [Quick start](../../README.md#quick-start). [Khai báo renderer UIKit](../reference/compatibility.md#uicomposable-2x) trong target hiển thị. Giữ `FormatFeed` trong suốt vòng đời màn hình.

```swift
import Boardy
import UIComposable
#if canImport(UIComposableUIKit)
import UIComposableUIKit
#endif
import UIKit

@MainActor
final class FormatFeed {
    let controller = ComposableListViewController()
    let main: ComposableMotherboard

    init() {
        let producer = BoardProducer()
        producer.registerBoard(port: .formatNumber) { FormatBoard(identifier: $0) }
        main = ComposableMotherboard(boardProducer: producer)
        main.putIntoContext(controller)

        let id = UIPluginID("demo.number")
        let row = UIPluginElementID("value")
        let key = UIElementKey(pluginID: id, elementID: row)
        let plugin = main.makePlugin(for: .formatNumber, id: id) { text, revision, _ in
            [UIPluginElement(id: row, revision: revision) {
                let child = UIViewController()
                let label = UILabel()
                label.text = text
                child.view = label
                return child
            }]
        }
        controller.setPlugins([plugin], placement: UIPlacementPlan(ranks: [key: 0]))
        main.io(.formatNumber).activation.activate(with: 42)
    }
}
```

Cài plugin **trước khi kích hoạt Board**. `FormatBoard` trả String ngay khi nhận Int. Plugin gọi `UIPluginContext.invalidate()` và UIComposable lấy snapshot chứa một hàng. Factory chỉ tạo controller khi giao diện cần hiển thị hàng đó.

## Vòng đời và luồng dữ liệu

- Mỗi lần cài, plugin bắt đầu với snapshot rỗng. Output trước khi cài không được phát lại. Nếu `IO.Output` là Optional, `nil` vẫn đến closure. Trả về `[]` để ẩn toàn bộ phần tử của plugin.
- `IO.Output` phải conform `Sendable`. Hãy gửi model và tạo controller trong factory. Output trên main thread cập nhật đồng bộ. Output từ executor khác được chuyển về main queue. Plugin bỏ qua bản cập nhật đến muộn nếu đã nhận revision mới hơn hoặc đã được cài lại.
- Truyền `revision` cho `UIPluginElement` để UIComposable thay controller khi nội dung đổi. Host phải cấp rank cho từng cặp `UIPluginID` và `UIPluginElementID`. Giữ ID của feed độc lập với ID registry của Boardy.
- Đăng ký `context.handle(MyCommand.self)` trong `onActivate`. Closure snapshot nhận context ở tham số thứ ba để giao diện có thể gửi `UIPluginAction`. Host kiểm tra `source.pluginID` trước khi chuyển dữ liệu sang `IO.Input`. Xem [test hai chiều](../../Example/Tests/PortTypeSafetyTests.swift).
- Mỗi instance plugin thuộc một feed. Khi gỡ hoặc thay plugin, UIComposable gọi `deactivate()`. Plugin hủy đúng observer của nó, xóa output và context. `resetFlows()` xóa cả observer typed. Nếu cần tiếp tục hiển thị sau reset, tạo lại plugin và cài lại ở host. Tránh giữ mạnh host trong closure mà host sở hữu.

## Chuyển từng màn hình cũ

Các màn hình gọi `connect(to:)`, `mountComposableMotherboard` hoặc `attachComposableMotherboard` vẫn nhận `UIElementAction` trên main thread. Boardy chỉ đăng ký flow này khi kết nối interface. API tương thích giữ tham chiếu yếu tới màn hình, áp dụng quy tắc sắp xếp và gọi `validateComposition(elements:)` trước khi cập nhật.

Khi chuyển một feature, thay `putToComposer(elementAction:)` bằng `sendOutput(_:)` có kiểu và tạo plugin cho port tương ứng. Dừng gửi action cũ cho cùng nội dung để tránh hiển thị hai lần. Nếu feed còn phần tử cũ, đặt `legacyBaseRank` trong `UIPlacementPlan` hoặc khai báo rank cho từng `UIElementKey.legacy(_:)`. Với feed chỉ có plugin, bỏ `connect(to:)`.

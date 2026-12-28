import UIKit

public extension Bus {
    /// Chỉ chuyển giá trị khi nguồn phát chính là đối tượng đã đăng ký.
    /// Bus giữ yếu nguồn như khi dùng connect(target:handler:).
    func connect<Source: AnyObject, Value>(
        source: Source,
        handler: @escaping (Source, Value) -> Void
    ) where Input == (source: Source, value: Value) {
        connect(target: source) { target, event in
            guard target === event.source else { return }
            handler(target, event.value)
        }
    }

    /// Trở về context ngay trước nguồn với tối đa một animation. Gửi sự kiện trên main thread.
    /// Bỏ qua yêu cầu lặp trong lúc đóng. Hủy transition cho phép thử lại
    /// trên cùng kết nối và không chuyển giá trị của lần bị hủy.
    /// Nếu nguồn là root cố định của ứng dụng, giữ root và đóng các màn con.
    @preconcurrency @MainActor
    func connectDismissal<Screen: UIViewController, Value>(
        of screen: Screen,
        completion: @escaping (Value) -> Void
    ) where Input == (source: Screen, value: Value) {
        var inFlight = false
        connect(source: screen) { target, value in
            guard !inFlight else { return }
            inFlight = true
            target.boardyDismissContext(animated: true) { completed in
                inFlight = false
                if completed { completion(value) }
            }
        }
    }
}

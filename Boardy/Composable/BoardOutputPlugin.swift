import Foundation
import UIComposable

public extension ComposableMotherboardType where Self: FlowManageable {
    /// Tạo plugin nhận output từ một port. Host cài plugin và quyết định placement.
    /// Đăng ký command trong onActivate. Mỗi output cung cấp một revision mới cho snapshot.
    /// Plugin bắt đầu với snapshot rỗng mỗi lần được cài vào feed.
    @MainActor
    func makePlugin<IO: BoardIO>(
        for port: BoardPort<IO>,
        id: UIPluginID,
        onActivate: @escaping @MainActor (UIPluginContext) -> Void = { _ in },
        snapshot: @escaping @MainActor (IO.Output, UInt64, UIPluginContext) throws -> [UIPluginElement]
    ) -> any UIComposablePlugin where IO.Output: Sendable {
        BoardOutputPlugin(id: id, flow: io(port).flow, onActivate: onActivate, snapshot: snapshot)
    }
}

@MainActor
private final class BoardOutputPlugin<IO: BoardIO>: UIComposablePlugin where IO.Output: Sendable {
    let id: UIPluginID
    private let flow: PortFlow<IO>
    private let onActivate: @MainActor (UIPluginContext) -> Void
    private let snapshot: @MainActor (IO.Output, UInt64, UIPluginContext) throws -> [UIPluginElement]
    private var context: UIPluginContext?
    private var output: IO.Output?
    private var revision: UInt64 = 0
    private var sequence: Locked<UInt64>?
    private var cancel: (() -> Void)?

    init(id: UIPluginID, flow: PortFlow<IO>,
         onActivate: @escaping @MainActor (UIPluginContext) -> Void,
         snapshot: @escaping @MainActor (IO.Output, UInt64, UIPluginContext) throws -> [UIPluginElement]) {
        self.id = id
        self.flow = flow
        self.onActivate = onActivate
        self.snapshot = snapshot
    }

    func activate(context: UIPluginContext) {
        deactivate()
        self.context = context
        // Đánh số trước khi chuyển executor. Output cũ đang chờ trên main queue
        // không được ghi đè output mới hoặc đi vào lần cài đặt kế tiếp.
        let sequence = Locked<UInt64>(0)
        self.sequence = sequence
        cancel = flow.observeUntilCancelled { [weak self] value in
            let next = sequence.withLock { $0 &+= 1; return $0 }
            let deliver: @MainActor @Sendable () -> Void = { [weak self] in
                guard let self, self.sequence === sequence, next > self.revision else { return }
                self.output = value
                self.revision = next
                self.context?.invalidate()
            }
            if Thread.isMainThread {
                MainActor.assumeIsolated { deliver() }
            } else {
                DispatchQueue.main.async(execute: deliver)
            }
        }
        onActivate(context)
    }

    func makeSnapshot() throws -> [UIPluginElement] {
        guard let output, let context else { return [] }
        return try snapshot(output, revision, context)
    }

    func deactivate() {
        sequence = nil
        cancel?()
        cancel = nil
        context = nil
        output = nil
        revision = 0
    }

    deinit { cancel?() }
}

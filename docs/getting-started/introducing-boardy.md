# Designing a workflow with Boardy

[Overview](../README.md) · [Feature index](../README.md) · [Migration](../migrations/2.0.md)

## Where should a decision live?

Consider an order form. The form knows whether an order is ready. A checkout feature knows how to collect payment. The product team decides whether a review step belongs between them. Each decision has a different owner.

If the form constructs the checkout controller, changing the sequence requires editing the form. If both screens expose contracts, the application can register the sequence once. It can later insert a review board whose input and output are both `Order`. The original screens stay unchanged. A test must still check that review actually occurs.

This separation also applies to a headless workflow. The following example turns an integer into text and checks that text. It uses the same connections as a UI flow and can run without a view controller.

## Two steps, one composition point

Place the declarations in `CountIOInterface.swift` in an iOS target linked to Boardy.

```swift
@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let renderCount: BoardID = "guide.renderCount"
    static let checkCount: BoardID = "guide.checkCount"
}

enum RenderCountIO: BoardIO {
    typealias Input = Int
    typealias Output = String
}

extension BoardPort where IO == RenderCountIO {
    static var renderCount: BoardPort<RenderCountIO> { .init(.renderCount) }
}

enum CheckCountIO: BoardIO {
    typealias Input = String
    typealias Output = Bool
}

extension BoardPort where IO == CheckCountIO {
    static var checkCount: BoardPort<CheckCountIO> { .init(.checkCount) }
}
```

Put the implementation and assembly in a second file. Each instance performs one transformation. Only `runCountFlow()` knows their order.

```swift
import Boardy

final class CountStep<IO: BoardIO>: Board, TypedBoard where IO.Command == Never {
    private let transform: (IO.Input) -> IO.Output

    init(_ id: BoardID, transform: @escaping (IO.Input) -> IO.Output) {
        self.transform = transform
        super.init(identifier: id)
    }

    func activate(with input: IO.Input) { sendOutput(transform(input)) }
}

func runCountFlow() {
    let producer = BoardProducer()
    producer.registerBoard(port: .renderCount) { id in
        CountStep<RenderCountIO>(id) { String($0) }
    }
    producer.registerBoard(port: .checkCount) { id in
        CountStep<CheckCountIO>(id) { $0 == "42" }
    }
    let main = Motherboard(boardProducer: producer)
    let check = main.io(.checkCount)
    main.io(.renderCount).flow.handle { text in
        check.activation.activate(with: text)
    }
    main.io(.checkCount).flow.handle { print($0) }
    main.io(.renderCount).activation.activate(with: 42)
}
```

Chạy trên main thread sẽ nhận `true`. Nếu bước đầu trả về `"042"`, kết quả chuyển thành `false` dù kiểu vẫn khớp. Nếu truyền Bool từ CheckCount vào RenderCount đang nhận Int, Swift báo lỗi ngay khi build. [PortChainTests](../../Example/Tests/PortChainTests.swift) mở rộng ví dụ thành ba bước và kiểm tra từng lần phát output.

## Áp dụng vào giao diện

Trong Example, [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift) nhận delegate và phát `.loginRequested`. [DashboardModulePlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift) nhận intent trong flow handler rồi kích hoạt Login. [LoginIOInterface](../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift) nhận `Void` vì người dùng nhập thông tin ngay trên màn Login. Output là `User`. [AuthenticationLauncherPlugin](../../Example/submodules/Authentication/Sources/Integration/AuthenticationModulePlugin.swift) truyền đối tượng quản lý trạng thái đăng nhập khi khởi tạo.

Caller phụ thuộc vào hợp đồng IO công khai. Đổi kiểu `User` có thể ảnh hưởng đến caller. Thay controller bên trong Login chỉ cần sửa ở module triển khai nếu hợp đồng giữ nguyên.

## Choosing the scope

Keep view state in the controller or view model. Use a board when a step has an independent outcome. Use a nested Motherboard when several steps form one public operation. [EmployeeManagement](../../Example/submodules/EmployeeManagement/README.md) exposes the parent while keeping the list private.

A shared registry introduces runtime obligations. Choose stable IDs, install each service in the intended scope and test missing registrations. Keep a strong owner for asynchronous work. See [runtime guarantees](../reference/runtime-contract.md) and [flow lifetime](../guides/flows-and-lifetime.md).

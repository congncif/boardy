# Flows and board lifetime

[Feature index](../README.md) · [Create a board](../getting-started/adding-a-feature.md) · [Register a plugin](../getting-started/modules-and-plugins.md)

## Nối workflow qua IO Interface

Trong app dùng PluginLauncher, đặt các đăng ký bên dưới vào [launchSettings](../getting-started/bootstrap.md#composition-root) của `initialize` hoặc `instantiate` một lần cho mỗi Motherboard. Tách lời gọi kích hoạt bước đầu sang `launch`. `main.io(.source).flow.handle` nhận đúng kiểu Output. Trong handler, chọn đích và gọi `activation.activate(with:)` với Input của đích, hoặc `activate()` khi Input là Void. Dùng `flow.addTarget` nếu cần tham chiếu yếu tới đối tượng xử lý.

Ví dụ trong [PortChainTests](../../Example/Tests/PortChainTests.swift) dùng một Board phát `"pending"` rồi `"42"` trong **cùng một lần activation**. Bước tính điểm chỉ nhận Bool. Handler dưới đây bỏ qua trạng thái chờ và chuyển số sang điều kiện tính điểm.

```swift
let score = main.io(.scoreCount)
score.flow.handle { print($0) }
main.io(.formatCount).flow.handle { text in
    guard let count = Int(text) else { return }
    score.activation.activate(with: count == 42)
}
main.io(.formatCount).activation.activate(with: 42)
```

Kết quả là một lần tính điểm, trả về `1.5`. Nếu truyền thẳng `text` vào `score.activation.activate(with:)`, compiler sẽ từ chối String ở vị trí Bool. [PortForwarding](../../Example/Tests/CompileFailures/PortForwarding.swift.fixture) kiểm tra lỗi tương tự với String và Int.

Một Output có thể là enum chứa nhiều loại sự kiện. [DashboardModulePlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift) dùng `switch` trong handler để mở Login, Logout, EmployeeManagement hoặc tạo `CurrentUserInput` cho truy vấn phiên đăng nhập. Khi closure cần gọi lại `main`, dùng `[weak main]` để tránh chu trình giữ mạnh.

## Nối trực tiếp bằng typed port

Nếu chỉ lọc theo điều kiện và giữ nguyên dữ liệu, dùng `flow.activate(_:where:)`. Ví dụ này chuyển riêng giá trị true sang bước tính điểm.

```swift
main.io(.validateCount).flow.activate(main.io(.scoreCount).activation, where: { $0 })
```

Với chuỗi tuyến tính có một kết quả cần chuyển tiếp ở mỗi bước, `->>` là cú pháp rút gọn. Mỗi output được chuyển nguyên vẹn, vô điều kiện. Dùng ví dụ sau với các factory trong `testThreePortChainPreservesEndpointsAndPropagatesValues`, mỗi Board phát một lần. Chỉ đăng ký một cách nối cho cùng một chuyển tiếp.

```swift
main.registerFlowSteps(.formatCount ->> .validateCount ->> .scoreCount)
main.io(.scoreCount).flow.handle { print($0) }
main.io(.formatCount).activation.activate(with: 42)
```

[Hai overload typed](../../Boardy/Core/BoardType/Flow.swift) cùng ràng buộc `L.Output == R.Input`. Swift kiểm tra cạnh đầu khi tạo chuỗi và kiểm tra từng cạnh tiếp theo khi nối thêm port. Các fixture sau phải thất bại ngay khi biên dịch.

| Vị trí sai | Kiểu đã phát → kiểu cần nhận | Fixture |
|---|---|---|
| Bước 1 sang 2 | String → Double | [ChainWrongFirstEdge](../../Example/Tests/CompileFailures/ChainWrongFirstEdge.swift.fixture) |
| Bước 2 sang 3 | Bool → Double | [ChainWrongSecondEdge](../../Example/Tests/CompileFailures/ChainWrongSecondEdge.swift.fixture) |

Bảo đảm này áp dụng cho `BoardPort<IO>`. Overload cũ nhận `FlowStepID` không mang kiểu payload. Compiler cũng không biết ý nghĩa nghiệp vụ hay số lần Board gọi `sendOutput`. Với nguồn phát cả `"pending"` và `"42"`, nối `.formatCount ->> .validateCount` sẽ cho hai kết quả `[false, true]`. Kiểm tra cả thứ tự lẫn số lần kích hoạt bằng test.

## Combining outputs

Subscribe before either source emits. In the same example, the handler receives `String` and `Bool` in argument order. Collecting values neither connects nor activates the sources.

```swift
main.registerCombinedFlow(BoardPort.formatCount.outputSpecification,
                          BoardPort.validateCount.outputSpecification) { text, valid in
    print(text, valid)
}
```

Preserve the collection strategy during migration. Test repeated values from one source before the next source emits. [CombinedFlowSpecificationTests](../../Example/Tests/CombinedFlowSpecificationTests.swift) covers ordering, latest values and different nominal services. Use port specifications together. Legacy specifications have separate overloads.

## Commands and actions

In [testActivationAndCommandReachDistinctOutputAndActionChannels](../../Example/Tests/PortTypeSafetyTests.swift), activation produces a string and a command produces an action. Register separate observers.

```swift
let io = main.io(.probe)
io.flow.handle { print($0) }
io.actionFlow.handle { print($0) }
io.activation.activate(with: 42)
io.interaction.send(command: true)
```

Send commands to an active board. Typed actions are scoped to the source ID. Review any observer that previously relied on legacy broadcasts.

## Lifetime and UI

Khi output mở màn tiếp theo, phát nó trong completion của [`connectDismissal(of:)`](../getting-started/workflow.md#event-bus-trả-về-đúng-nguồn). Ví dụ [Login](examples/login-port.md) chỉ gửi User khi đã đóng đúng màn đăng nhập. Nếu transition bị hủy, flow chưa chuyển bước.

- Retain the Motherboard for the duration of the workflow. Destinations hold weak references and become inert when their owner is released.
- Keep screen state in the controller. Register flows once per intended scope to avoid accumulating handlers on repeated activations.
- For a stateful board, send any final output before `complete()`. Removed boards can no longer deliver output to the Motherboard. See [LifecycleTests](../../Example/Tests/LifecycleTests.swift).
- Install the UI context at launch. [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift) places its controller in context before presentation. Perform UI updates and board or flow mutations on the main thread. See [execution rules](../reference/compatibility.md).

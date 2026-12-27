# RFC 003 · Một hợp đồng IO định danh cho mỗi service

**Phương án B đã duyệt và triển khai cho Boardy 2.0.0.** Phiên bản này thay đề xuất `static let port` trên Board và mô hình bốn generic của [RFC 002](002-type-safe-ports.md). Các đoạn Swift minh họa có lược bỏ thân hàm. Xem [API đã triển khai](../../../Boardy/Core/BoardType/BoardPort.swift), [baseline](../../api/Boardy-2.0.0.swiftinterface) và [kết quả kiểm chứng](../../reference/type-safety-audit.md).

## 1. Quyết định kiến trúc

**Một kiểu Swift đặt tên cho một hợp đồng nghiệp vụ.** `LoginIO` định nghĩa bốn kênh. `BoardPort<LoginIO>` là một địa chỉ thực thi hợp đồng ấy. `LoginBoard` khai báo `typealias IO = LoginIO`. Composition root chọn địa chỉ và implementation khi đăng ký. Client tiếp tục dùng `main.io(.login)`.

| Điều cần phân biệt | Biểu diễn | Ai kiểm tra |
|---|---|---|
| Đúng service | Kiểu cụ thể `IO` | Compiler tại port, destination, Board và factory |
| Đúng dữ liệu giữa hai service | `Source.Output == Destination.Input` | Compiler tại từng cạnh flow |
| Đúng địa chỉ và instance | Scope của producer, ID, hợp đồng IO, owner | Runtime khi phân giải, cài đặt và phát sự kiện |
| Đúng ý nghĩa nghiệp vụ, thứ tự các bước cùng kiểu | Logic ứng dụng | Test hành vi |

Hai enum rỗng khác tên là hai kiểu khác nhau dù cả bốn kênh giống hệt nhau. `typealias OtherIO = LoginIO` vẫn là cùng một kiểu. Dùng alias cho cùng một nghiệp vụ có nhiều địa chỉ. Dùng hai enum riêng cho hai nghiệp vụ. Một implementation dùng lại cho nhiều nghiệp vụ phải được chuyên biệt hóa theo IO, ví dụ `FlowBoard<LoginIO>` và `FlowBoard<ReauthenticateIO>`.

**Thay đổi so với phương án A.** Bỏ yêu cầu `B.port` và ba overload `for: B.Type`. Không thể suy ra duy nhất địa chỉ từ lớp Board khi có nhiều port hoặc nhiều scope. Chỉ ghép port và factory một lần, tại composition root. Không duy trì thêm hệ port bốn generic song song.

## 2. Trải nghiệm từ module IO tới client

### 2.1. Module Authentication

```swift
// LoginInOut.swift
import Boardy

public enum LoginIO: BoardIO {
    public typealias Output = User
}

public enum ReauthenticateIO: BoardIO {
    public typealias Output = User
}
```

`ReauthenticateIO` là ví dụ đối chứng trong RFC. Trong repo, [Login](../../../Example/submodules/Authentication/IO/Interface/Login/LoginInOut.swift) trả về `User`, [Logout](../../../Example/submodules/Authentication/IO/Interface/Logout/LogoutInOut.swift) trả về `User?`.

```swift
// LoginIOInterface.swift
@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let pubLogin: BoardID = "pub.mod.Authentication.Login"
}

public extension BoardPort where IO == LoginIO {
    static var login: BoardPort<LoginIO> { .init(.pubLogin) }
}
```

Giữ nguyên chuỗi ID hiện có. Chỉ file khai báo địa chỉ cần SPI. IO có thể khai báo thêm port cùng kiểu ở địa chỉ khác. Với child riêng như `.employeeList`, giới hạn cả IO và extension ở mức `internal` trong module plugin. Tránh đưa dependency từ IO sang implementation.

### 2.2. Module AuthenticationPlugins

```swift
import Authentication
import Boardy

final class LoginBoard: ModernContinuableBoard, TypedBoard {
    typealias IO = LoginIO

    func activate(with _: IO.Input) {
        // Dựng màn hình và nối returnBus như LoginBoard hiện tại.
    }

    func userDidLogin(_ user: IO.Output) {
        // Trong ứng dụng, phát sau khi giao diện đã quay về.
        sendOutput(user)
    }
}
```

Ví dụ lược bỏ initializer và UI. Giữ [trình tự returnBus và returnHere](../../../Example/submodules/Authentication/Sources/Components/Microboards/Login/LoginBoard.swift) khi migrate. Board đơn chỉ cần lớp cha `Board`. Board có luồng con dùng `ModernContinuableBoard`. Cả hai cùng một protocol.

```swift
TypedModuleBuilderPlugin(port: .login) { id, _, local in
    LoginBoard(identifier: id,
               builder: LoginBuilder(authStateProvider: AuthStateProvider.shared),
               producer: local)
}
```

### 2.3. Ứng dụng

```swift
let login = main.io(.login)
login.flow.handle { user in showProfile(user) }
login.activation.activate()
```

| Biểu thức | Kết quả yêu cầu |
|---|---|
| `let p: BoardPort<ReauthenticateIO> = .login` | Lỗi kiểu IO dù cùng trả `User` |
| Factory cho `.login` trả Board có `IO = ReauthenticateIO` | Lỗi tại cả ba API đăng ký |
| `login.activation.activate(with: 42)` | Lỗi vì `LoginIO.Input == Void` |
| `login.interaction.send()` | Lỗi vì `LoginIO.Command == Never` |
| `let user: User = …` rồi `sendOutput(user)` trong LoginBoard | Hợp lệ |
| `main.io(.login).flow.activate(main.io(.profile).activation)` | Hợp lệ nếu `ProfileIO.Input == User` |

## 3. Public API cốt lõi

### 3.1. Khai báo IO và địa chỉ

```swift
public protocol BoardIO {
    associatedtype Input = Void
    associatedtype Output = Void
    associatedtype Command = Never
    associatedtype Action: BoardFlowAction = BoardFlowNoneAction
}

public struct BoardPort<IO: BoardIO>: Hashable {
    internal let id: BoardID

    @_spi(BoardPortDeclaration)
    public init(_ id: BoardID) // Chữ ký, thân hàm thuộc runtime.
}
```

`BoardIO` chỉ mô tả kiểu. Không có yêu cầu tạo instance, ID, static property hay factory. Khuyến nghị enum không case. Giữ `Hashable` cho port mà không yêu cầu IO hay payload là `Hashable`. So sánh cùng specialization theo ID. Khi xóa kiểu phải giữ cả IO và ID.

| Kênh | Mặc định | Quy tắc |
|---|---|---|
| Input | `Void` | `.activate()` truyền `()`. Board luôn phải implement activation. Input optional giữ được `nil`. |
| Output | `Void` | `sendOutput(())` là tín hiệu hợp lệ để nối flow. Không tự phát khi activate hay complete. Chọn `Never` nếu tuyệt đối không phát output. |
| Command | `Never` | Không tạo được command thông thường. Chỉ trường hợp này được bỏ handler. `Void` là tín hiệu thật qua `.send()` và bắt buộc xử lý. |
| Action | `BoardFlowNoneAction` | Enum không case đã có trong Boardy. Có action thì khai báo kiểu tuân `BoardFlowAction`. |

Đổi `Void` sang `Never` cho command làm mất cú pháp `.send()`. Rà từng service trước khi đổi. Giữ `Void` nếu ứng dụng có ý định gửi tín hiệu. Không gán `Never` cho input hoặc output chỉ vì chưa có payload.

```swift
public enum EditorIO: BoardIO {
    public typealias Input = Document
    public typealias Output = SavedDocument
    public enum Command { case save, discard }
    public enum Action: BoardFlowAction { case dirtyChanged(Bool) }
}
```

Kiểu nghiệp vụ có thể được đặt bên trong IO hoặc dùng alias trỏ tới model có sẵn. Tránh hai định nghĩa song song. Tại SPI, giữ kiểm tra ID rỗng, wildcard, gateway, private barrier, đổi hợp đồng trên ID đã bind, `Any`, `Any?`, `AnyObject` và `AnyObject?`. Swift không có ràng buộc generic loại trừ mọi kiểu xóa thông tin. Lint bổ sung cho khai báo IO, không coi lint là chứng cứ compiler.

### 3.2. Board thực thi hợp đồng

```swift
public protocol TypedBoard<IO>: InteractableBoard {
    associatedtype IO: BoardIO

    func activate(with input: IO.Input)
    func handle(command: IO.Command)
    func activationBarrier(for input: IO.Input) -> ActivationBarrier?
}

public extension TypedBoard where IO.Command == Never {
    func handle(command: Never) { switch command {} }
}

public extension TypedBoard {
    func activationBarrier(for input: IO.Input) -> ActivationBarrier? { nil }
    func sendOutput(_ output: IO.Output)
    func broadcastAction(_ action: IO.Action)
}
```

Điểm tinh chỉnh so với bản phác thảo B ban đầu là `TypedBoard` kế thừa trực tiếp [InteractableBoard](../../../Boardy/Core/BoardType/InteractableBoard.swift), vốn kế thừa `ActivatableBoard`. Bốn `Guaranteed*` mang thêm bốn associated type, các hook cũ và adapter `Any?`. Đưa cả bốn vào protocol mới sẽ tạo hai bộ hook có thể cùng tồn tại và hai cách diễn giải input. Chọn một bộ hook typed duy nhất. Các protocol cũ vẫn dùng được cho Board cũ, riêng việc conform đủ bốn protocol không cấp quyền đăng ký port mới.

- Cung cấp implementation chung của `receiveActivation(_:)`, `receiveCommand(_:)` và cầu nối barrier trong framework. Chúng xác thực delivery, mở đúng kiểu IO và gọi hook typed. Đường typed dùng chung một hàm phân phối nội bộ cho các entry point, không tự gọi qua lại giữa hook mới và cũ.
- `sendOutput` và `broadcastAction` là hàm extension dẫn tới kênh nội bộ tương ứng. Giữ `complete`, lifecycle, delegate yếu và context. Không xuất hiện `sendEncodedOutput`, `inputAdapters` hoặc `silentInputWhiteList` trong hợp đồng typed. Chuyển JSON hay deep link thành model trước khi gọi port. Nếu muốn gửi `Data`, khai báo `Output = Data`.
- Với `EditorIO`, Board phải có `func handle(command: IO.Command)`. Không cấp mặc định cho `Void`, optional hay enum có case. Không cấp mặc định activation cho `Void`. Đổi tên hook barrier tường minh lúc migrate vì hook này có mặc định.
- Không dựa vào việc người dùng không thể viết lại protocol witness. Kiểm tra hợp đồng, owner và loại sự kiện trước khi giao quyền xử lý cho code ngoài framework. Lint bắt khai báo đồng thời hai họ hook trong các Board mới.

### 3.3. Destination và các kênh phía client

```swift
public protocol PortIO<IO> {
    associatedtype IO: BoardIO
    var activation: PortActivation<IO> { get }
    var flow: PortFlow<IO> { get }
    var interaction: PortInteraction<IO> { get }
    var actionFlow: PortActionFlow<IO> { get }
}

public extension MotherboardType where Self: FlowManageable {
    func io<IO: BoardIO>(_ port: BoardPort<IO>) -> some PortIO<IO> {
        PortDestination(port: port, mainboard: self)
    }
}

public struct PortDestination<IO: BoardIO>: PortIO {
    public init(port: BoardPort<IO>, mainboard: any FlowMotherboard)
    // Bốn property của PortIO cùng hai tiện ích quản lý vòng đời.
    public var completion: PortCompletion<IO> { get }
    public var completer: PortCompleter<IO> { get }
}
```

Giữ `some PortIO<IO>` cho `.io` để chỉ công bố bốn kênh như [RFC 002](002-type-safe-ports.md). Code nội bộ có thể tạo `PortDestination<LoginIO>` nếu cần cả completion và completer. Caller dùng `main.io(.login)`. Owner được giữ yếu, khi owner mất thì các lệnh không tác động lên motherboard khác. Các wrapper chỉ có initializer nội bộ. Không công khai ID, quyền tạo từ ID, chọn lại kiểu, `withOption:` hay lấy đối tượng vận chuyển bên dưới.

| Kiểu đích | Thành viên công khai | Ràng buộc |
|---|---|---|
| `PortActivation<IO>` | `activate(with:)`, `activate()`, `barrier(scope:with:)`, `uniqueBarrier(scope:with:)` | `IO.Input`. Giữ `BoardActivating` và tiện ích cho Void, nil. Unique yêu cầu Hashable. Không conform `BoardActivatingDestination`. |
| `PortFlow<IO>` | `handle`, `addTarget`, `bind(to:)`, `activate(_:where:)`, `sendOutput(through:)`, `specifications` | `IO.Output`. Target yếu, Bus cùng kiểu, chuyển tiếp có kiểm tra kiểu. |
| `PortInteraction<IO>` | `send(command:)`, `send()` | `IO.Command`. Giữ `BoardInteracting` và tiện ích cho Void, nil. Chỉ gửi tới Board đã active. |
| `PortActionFlow<IO>` | `handle`, `addTarget` | `IO.Action` đúng địa chỉ và kênh action. |
| `PortCompletion<IO>`, `PortCompleter<IO>` | `handle`, `addTarget` hoặc `complete(_ isDone: Bool = true)` | Chỉ completion của đúng route. Không tạo mới Board để complete. |

Tất cả wrapper giữ IO tới khi thao tác với payload. Ví dụ `PortActivation<LoginIO>` không thể thay vào tham số `PortActivation<ReauthenticateIO>`. Khi chỉ cần tổng quát hóa thao tác nhập liệu, generic helper có thể nhận `some BoardActivating`. Kết nối port phải nhận `PortActivation<Next>` để tránh chọn lại đích qua một implementation tùy ý.

```swift
public extension PortFlow {
    func activate<Next: BoardIO>(
        _ next: PortActivation<Next>,
        where condition: @escaping (IO.Output) -> Bool = { _ in true }
    ) where IO.Output == Next.Input

    func sendOutput<B: TypedBoard>(through board: B)
        where IO.Output == B.IO.Output
}
```

### 3.4. Đăng ký và plugin

```swift
public extension BoardDynamicProducer {
    func registerBoard<IO: BoardIO, B: TypedBoard>(
        port: BoardPort<IO>,
        factory: @escaping (BoardID) -> B
    ) where B.IO == IO
}

public extension BoardRegistration {
    init<IO: BoardIO, B: TypedBoard>(
        port: BoardPort<IO>,
        constructor: @escaping (BoardID) -> B
    ) where B.IO == IO
}

public extension TypedModuleBuilderPlugin {
    init<IO: BoardIO, B: TypedBoard>(
        port: BoardPort<IO>,
        @BoardRegistrationBuilder registrations:
            @escaping (any SharedValueComponent, any ActivatableBoardProducer)
                -> [BoardRegistration] = { _, _ in [] },
        didLoad: @escaping (any SharedValueComponent) -> Void = { _ in },
        factory: @escaping (BoardID, any SharedValueComponent,
                            any ActivatableBoardProducer) -> B
    ) where B.IO == IO
}
```

Một hàm nội bộ tạo registration đã kiểm tra, dùng chung cho cả ba API. Factory trả kiểu cụ thể giữ được `B.IO`. Không có overload nhận `any ActivatableBoard` hoặc bốn equality về payload dưới nhãn `port:`. Xóa kiểu **sau** khi chứng minh `B.IO == IO`. Giữ `BoardRegistration` và `TypedModuleBuilderPlugin` không generic để lưu danh sách khác IO. `BoardRegistrationBuilder` tiếp tục gộp nhiều loại child.

```swift
TypedModuleBuilderPlugin(port: .employeeManagement, registrations: { _, local in
    BoardRegistration(port: .employeeList) { id in
        EmployeeListBoard(identifier: id, builder: EmployeeListBuilder(), producer: local)
    }
}) { id, _, local in
    EmployeeManagementBoardFactory.make(identifier: id, producer: local)
}
```

- Giữ tham số `BoardID` đã bind cho initializer của `Board` và `ModernContinuableBoard`. Factory phải chuyển nguyên ID được cấp. Không tạo lại bằng `rawValue`. Chỉ có giá trị ID không đủ chứng minh một registration typed.
- [ModuleBuilderPlugin.apply](../../../Boardy/ModulePlugin/ModulePlugin.swift) hiện chuyển qua `registerBoard(identifier)`. Đường typed phải lưu registration đã kiểm tra tới tận producer, không đi vòng qua factory raw. Thêm điểm nhận `register(_ registration: BoardRegistration)` trên producer động để chuyển registration nguyên vẹn. Cập nhật cả protocol, box, producer mặc định, container và conformer tùy biến. Không cấp default implementation âm thầm làm mất thông tin. Producer chỉ đọc vẫn dùng `ActivatableBoardProducer`.
- Giữ lazy creation, weak reference tới component, `pluginDidLoad` một lần, thứ tự khởi tạo, producer cục bộ và fallback ra ngoài khi **chưa có** route. Khi đã tìm thấy route nhưng sai IO thì từ chối, không thử producer khác.
- Với Board cần cài sẵn, dùng `port.makeBoard { id in … }` có cùng `B.IO == IO`, trả `B` đã được kiểm tra để đưa vào `Motherboard(boards:)`. Không tự gắn IO cho instance chỉ vì ID dạng chuỗi khớp. `asBoardRegistrations()` của instance typed phải giữ binding.
- Alias dùng `matchBoard<IO: BoardIO>(from: BoardPort<IO>, to: BoardPort<IO>)` trên producer, hoặc hai registration riêng. Cả hai port cùng IO. Giữ ID đích khi dựng instance. Hai nghiệp vụ khác IO cần mapping tường minh.

### 3.5. Flow, chain và CombinedFlow

```swift
public struct BoardPortChain<First: BoardIO, Last: BoardIO> {
    // Danh sách cạnh nội bộ, không có public init từ ID.
}

public func ->> <L: BoardIO, R: BoardIO>(
    left: BoardPort<L>, right: BoardPort<R>
) -> BoardPortChain<L, R> where L.Output == R.Input

public func ->> <F: BoardIO, L: BoardIO, R: BoardIO>(
    left: BoardPortChain<F, L>, right: BoardPort<R>
) -> BoardPortChain<F, R> where L.Output == R.Input

public extension FlowManageable where Self: MotherboardType {
    @discardableResult
    func registerFlowSteps<F: BoardIO, L: BoardIO>(
        _ chain: BoardPortChain<F, L>
    ) -> Self
}
```

`formatCount ->> validateCount ->> scoreCount` trả `BoardPortChain<FormatCountIO, ScoreCountIO>`. Compiler kiểm tra cả hai cạnh, kể cả cạnh ở giữa chuỗi dài. Mỗi cạnh đã kiểm tra lưu route nguồn và đích có hợp đồng, không thu gọn thành cặp chuỗi. Chỉ output kích hoạt cạnh. Action, completion và dữ liệu điều khiển không tự kích hoạt Board tiếp theo.

**CombinedFlow có chủ đích thu hẹp xuống kiểu output** để tập hợp nhiều service khác IO cùng trả một kiểu. Thêm `PortOutputSpecification<Value>` có initializer nội bộ. `port.outputSpecification` và `main.io(port).flow.specifications` cùng trả `PortOutputSpecification<IO.Output>`. Giá trị chứa route đầy đủ và kiểm tra payload do framework tạo. Client không thể tự ghép ID và `Value.Type`.

```swift
main.registerCombinedFlow(
    BoardPort.login.outputSpecification,
    BoardPort.logout.outputSpecification
) { (user: User, previous: User?) in
    // Hai kết quả theo thứ tự khai báo.
}
```

- Đổi họ overload typed của [CombinedFlow](../../../Boardy/Core/BoardType/CombinedFlow.swift) sang specification mới. Giữ collection đồng kiểu, 2–5 nguồn khác kiểu, bản có target và không target, `.batchOneByOne` và `.latestForever`. Tái sử dụng bộ thu bên trong sau khi đã kiểm tra. Giữ thứ tự khai báo, slot trùng route nhận cùng giá trị, phân biệt chưa có giá trị với optional nil.
- Key lưu kết quả phải chứa cả route và IO. Không gộp hai nguồn vì cùng `rawValue`. Không cho trộn specification raw và typed trong overload typed. `GuaranteedOutputSpecifications<Value>` có public init từ ID hiện nay chỉ dành cho flow cũ.
- Swift kiểm tra được kiểu từng phần tử. Khi hai callback cùng `User`, việc đảo vị trí vẫn có thể biên dịch. Nếu thứ tự có ý nghĩa nghiệp vụ, dùng kiểu domain riêng và test thứ tự.

## 4. Hợp đồng sau khi xóa kiểu

### 4.1. Registry, producer và cache

[BoardID](../../../Boardy/Core/BoardType/BoardID.swift) hiện hash và so sánh theo chuỗi, còn `accepts` chấp nhận trường hợp một bên thiếu metadata. [BoardPort.acceptsBoard](../../../Boardy/Core/BoardType/BoardPort.swift) hiện kiểm tra bốn kiểu riêng. Chỉ đổi số generic sẽ để lọt hai service trùng chữ ký. Quy định mới áp dụng đồng thời ở producer, cache, dispatch, flow, barrier và completion.

1. Khi khai báo port, bind ID với metatype `BoardPort<IO>.self` qua `PortContract` nội bộ. Danh tính hợp đồng dùng metatype trong process, không dùng tên kiểu hoặc hash chuỗi làm chứng cứ. Giữ `BoardID.==` và hash hiện hữu cho v1.
2. Một scope dành tối đa một slot cho mỗi ID. Slot ghi rõ raw hoặc typed. Đối chiếu route typed bằng ID và metatype. Các bảng dùng chung giữa nhiều owner phải đưa đúng scope vào khóa. Không dùng chỉ `BoardID.==` để cho phép dispatch. Alias chỉ thay ID theo yêu cầu đã xác thực cùng IO.
3. Registration typed giữ binding riêng, factory đã kiểm tra và token gỡ. Constructor raw không được thăng cấp qua một ID nhặt từ instance. Khi slot raw chưa active gặp registration typed, ưu tiên typed như RFC 002. Từ chối ghi đè slot typed kể cả qua `replacingExisting`. Gỡ bằng registration gốc hoặc bản sao giữ token. Không tự tráo instance đang active.
4. Đầu vào typed chỉ khớp đích typed cùng IO. Đầu vào raw chỉ khớp đích raw. Một ID được chuyển qua API Legacy phải hạ về yêu cầu raw, kể cả khi ban đầu chứa metadata. Phân biệt nguồn lời gọi trong runtime, không suy luận quyền gọi chỉ từ ID. Nơi cần giao tiếp hai phía dùng adapter tường minh, hai route riêng và chuyển model có kiểm tra.
5. Mọi producer kể cả custom, external, `BoardProducer`, `BoardContainer`, box và đường alias đều qua cùng kiểm tra trước cài. Yêu cầu ID đúng, contract đúng và instance thỏa `any TypedBoard<IO>` sau khi mở contract. Không cho fallback bằng cách so payload hay chỉ kiểm tra `Guaranteed*`. Kiểm tra delegate trống hoặc cùng owner. Kiểm tra lại cache sau lời gọi factory có thể tái nhập. Áp dụng cả cho instance cài sẵn.
6. Factory typed vi phạm cam kết ID là lỗi lập trình, giữ `precondition` trong Debug và Release thông thường. Kết quả sai từ producer động bị từ chối, không cài, không dispatch, không làm hỏng cache, có thể thử lại. Thiếu route không tự tạo Board giả. Phân biệt lỗi trùng ID, sai IO, sai owner và sai kênh trong chẩn đoán.
7. Raw lookup, alias, replacement, remove và completer không được điều khiển slot typed. Cung cấp lookup qua port khi cần, `installedBoard<IO: BoardIO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)?`. API quản trị như `clearActiveBoards` vẫn tác động toàn scope. Registry là cơ chế định tuyến, không bảo đảm phân quyền giữa các đoạn code cùng process.

#### Điểm mở rộng cho producer và motherboard tùy biến

Giữ entry point theo ID cho raw. Bổ sung các **protocol requirement** dưới đây cho typed để khi gọi qua existential vẫn chạy implementation của conformer. Đây là chữ ký bổ sung, các thành viên cũ khác được lược đi.

```swift
public protocol ActivatableBoardProducer {
    func produceBoard<IO: BoardIO>(
        for port: BoardPort<IO>
    ) -> (any TypedBoard<IO>)?

    func matchBoard<IO: BoardIO>(
        from source: BoardPort<IO>, to destination: BoardPort<IO>
    ) -> (any TypedBoard<IO>)?
}

public protocol BoardDynamicProducer: ActivatableBoardProducer {
    @discardableResult
    func register(_ registration: BoardRegistration) -> Bool
}

public protocol MotherboardType: IdentifiableBoard, OriginalBoard {
    func installedBoard<IO: BoardIO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)?
    func getOrProduceBoard<IO: BoardIO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)?
    func removeBoard<IO: BoardIO>(for port: BoardPort<IO>)
}
```

Để custom producer không phải đọc ID ẩn của port, public API của `BoardRegistration` có `matches<IO: BoardIO>(_ port: BoardPort<IO>) -> Bool` và `make<IO: BoardIO>(for port: BoardPort<IO>) -> (any TypedBoard<IO>)?`. Hai hàm kiểm tra binding trước khi gọi factory. Với alias, dùng `make(from:to:)` kiểm tra nguồn và truyền ID đích. Producer tùy biến có thể lưu registration theo danh sách hoặc ủy quyền cho BoardProducer. Chỉ expose constructor raw cho registration raw. Không cho gọi closure typed với ID tùy chọn thông qua property `constructor` cũ.

Producer chỉ phục vụ v1 có thể trả nil ở hai requirement đọc typed. Producer động phải xử lý registration hoặc báo thất bại, không giả vờ đăng ký thành công. `NoBoardProducer` trả nil cho typed. Motherboard mặc định và các box phải chuyển tiếp qua chính requirement typed, dùng chung kho instance với lifecycle hiện tại. Custom motherboard cài sẵn có thể triển khai lookup trực tiếp và không tạo instance mới. Các container nội bộ mở lại `IO` qua `PortContract` khi thực thi một cạnh đã xóa kiểu. Kiểm tra lại ID, owner và cache tại điểm sử dụng kể cả khi kiểu trả về đã ràng buộc IO.

### 4.2. Delivery và flow

[BoardDelivery](../../../Boardy/Core/BoardType/BoardType.swift) hiện dùng chung kênh output và [SilentData](../../../Boardy/Core/BoardType/SilentData.swift) phân loại theo kiểu động. Điều này gây nhập nhằng nếu một kiểu vừa là output vừa là action hoặc model điều khiển. Quy định đích là **xác định kênh ở lúc gửi**.

| Kênh nội bộ | Kiểm tra trước dispatch | Nơi tiêu thụ |
|---|---|---|
| activation | Route đích, owner, `IO.Input` | Barrier rồi `activate(with:)` |
| command | Board đã active, route, `IO.Command` | `handle(command:)` |
| output | Instance nguồn đã cài, route, `IO.Output` | Port flow, chain và CombinedFlow |
| action | Cùng kiểm tra nguồn, `IO.Action` | Observer action đúng route |
| completion | Instance đúng vòng đời, trạng thái Bool | Observer completion, tháo instance tương ứng |
| điều khiển framework | Loại lệnh và đích nội bộ | Gateway, barrier, UIComposable, forwarding nội bộ |

- Giữ payload private, recipient, source, quyền tiêu thụ một lần và phân biệt optional nil với delivery đã bị dùng. Bản sao dùng chung quyền tiêu thụ. Sau khi nhận hợp lệ, runtime tạo sự kiện bất biến để phân phối cho nhiều observer. Không lấy quyền tiêu thụ của observer trước chia cho observer sau.
- Dùng kênh tường minh khi typed Board gửi dữ liệu. Output cũng conform `BoardFlowAction` vẫn là output nếu đi qua `sendOutput`. Một output tình cờ conform `BoardCommandModel` không được kích hoạt default flow command trong [Motherboard](../../../Boardy/Core/Board/Motherboard.swift). Không dùng `isSilentData` để miễn kiểm tra output typed. Giữ cơ chế nhận diện dữ liệu điều khiển cũ trong đường raw.
- Luồng typed chỉ nhận sự kiện nội bộ đã xác thực. `BoardOutputModel` do client tự dựng, `IDFlowStep`, `registerGeneralFlow`, `registerGuaranteedFlow`, `ChainBoardFlow`, helper variadic, raw matcher và selector Legacy không thay được sự kiện này. Giữ registry flow typed có entry nội bộ và snapshot khi phát. Không xuất handler typed dưới dạng `BoardFlow.doNext(with:)` có thể gọi từ ngoài. `removeFlow` và `resetFlows` phải quản lý cả hai tập, khôi phục default flow và barrier như hiện tại.
- `FlowManageable` bổ sung requirement `var portFlows: PortFlowStore { get }`. Mỗi owner giữ một instance ổn định. Store có public init rỗng, quyền đăng ký và dispatch thuộc framework. Cung cấp thao tác reset và remove theo flow ID cho conformer tùy biến. `Motherboard` gọi chúng trong lifecycle chung. Bổ sung kiểm tra weak owner để tránh dùng một store cho hai motherboard. Đây là thay đổi source cho custom conformer.
- Giữ quy ước main thread cho mutation của registry và lifecycle, không thêm chuyển queue cho output hoặc callback của task. Không gọi callback người dùng khi đang giữ lock. Kiểm tra nguồn đã tháo, nguồn cũ tái dùng ID, lệnh trễ sau khi đổi owner, activation chờ gateway và hủy khi owner đã mất.
- [GatewayBarrierRegistration](../../../Boardy/ModulePlugin/GatewayBarrierRegistration.swift) hiện dùng `Any?`. Đường typed nhận port và closure `(GatewayBarrierBoard, IO.Input) -> Void`, ví dụ `GatewayBarrierRegistration.register(for: .login) { barrier, input in … }`. Mở đúng model gateway sau kiểm tra. Wildcard chỉ được quyết định cho qua/chặn dựa trên metadata chung, không ép payload tùy ý. `ActivationBarrier` giữ route gốc có IO qua lúc chờ và tiếp tục. Giữ scope, unique key, bypass, completion và chống tái nhập của barrier.

### 4.3. Biên API và SPI

- `Boardy` không import `BoardyLegacy`. Giữ quyền `package` cho cầu nối Legacy, giữ `BoardPortDeclaration` trong IO. Không thêm SPI tạo delivery, lấy ID từ port hay đổi hợp đồng. Không yêu cầu client dùng `BoardyBridge`, `@testable` hoặc cờ package.
- Không chuyển các API raw thành overload tự động mở port typed. `BoardInput`, `BoardCommand`, các selector, `continueBoard`, `continueInteractWithBoard`, forwarding thô, completer theo ID và `IDFlowStep` vận hành trong phạm vi raw. Code v2 dùng `motherboard.io(port)`, `PortFlow` và chain typed. Nếu dịch vụ v1 cần gọi v2, adapter của ứng dụng chuyển từ v1 sang một lời gọi port cụ thể.
- `BoardID` có thể xuất hiện trên Board, plugin và factory. SPI cũng là quy ước tooling, không phải cơ chế bảo mật. Client tự khai báo IO sai nghiệp vụ, code cố ý dùng unsafe cast, custom producer có side effect hay tự gọi logic ứng dụng không nằm trong bảo đảm của compiler. Không tuyên bố an toàn kiểu 100% cho toàn bộ runtime.

## 5. ComponentKit sử dụng cùng cơ chế đăng ký

Chọn **đổi trực tiếp các Board generic sang nhận IO** trong bản major. Bỏ ngoại lệ phải cài instance qua ID hoặc bọc Task bằng Board giả chỉ để đăng ký typed. Giữ các model độc lập như `BoardResult`, `BlockTaskParameter`, `BlockTaskCanceler` và các strategy hiện có.

| API hiện tại | API đích | Quy tắc |
|---|---|---|
| `FlowBoard<I,O,C,A>` | `FlowBoard<IO: BoardIO>` | Conform `TypedBoard` và `FlowingBoard`. Giữ closure đăng ký, activate, gateway và producer con. |
| `TaskBoard<I,O>` | `TaskBoard<IO: BoardIO>` | `IO.Command == Never`, `IO.Action == BoardFlowNoneAction`. Executor nhận `IO.Input`, kết quả thành công là `IO.Output`. |
| `ResultTaskBoard<I,S,F>` | `ResultTaskBoard<IO: ResultTaskIO>` | Output đúng `BoardResult<IO.Success, IO.Failure>`. Không tự thêm yêu cầu `Failure: Error`. |
| `BlockTaskBoard<I,O>` | `BlockTaskBoard<IO: BlockTaskIO>` | Input là `BlockTaskParameter<IO.Payload, IO.Output>`. Executor chỉ nhận `IO.Payload` sau bước mở parameter. |
| `BarrierBoard<T>` | `BarrierBoard<IO: BoardIO>` | `IO.Input == BarrierRequest<IO.Output>`. Tách enum `Action` lồng hiện tại ra `BarrierRequest<Value>` gồm wait, overcome, cancel để IO không tham chiếu ngược tới Board. |
| `AdapterBoard<Destination,In,Out>` | `AdapterBoard<Outer, Destination>` | `Outer: BoardIO`, `Destination: TypedBoard`. Board ngoài có `IO = Outer`. Map input và output bắt buộc nếu khác kiểu. |

```swift
public protocol ResultTaskIO: BoardIO
where Command == Never, Action == BoardFlowNoneAction,
      Output == BoardResult<Success, Failure> {
    associatedtype Success
    associatedtype Failure
}

public protocol BlockTaskIO: BoardIO
where Command == Never, Action == BoardFlowNoneAction,
      Input == BlockTaskParameter<Payload, Output> {
    associatedtype Payload
}

public enum LoadProfileIO: BlockTaskIO {
    public typealias Payload = UserID
    public typealias Output = User
    public typealias Input = BlockTaskParameter<Payload, Output>
}

public enum ReadyIO: BoardIO {
    public typealias Output = String
    public typealias Input = BarrierRequest<Output>
}
```

- Dùng cùng ràng buộc không command, không action của Task cho Barrier. Khai báo tường minh alias cấu trúc của các wrapper trong IO khi sinh mã. Tên `Payload` phân biệt tham số nghiệp vụ với dữ liệu thật đi qua port.
- `FlowBoard<IO>` có initializer chính yêu cầu `flowInteraction: (FlowBoard<IO>, IO.Command) -> Void`. Chỉ thêm initializer rút gọn bỏ closure khi `IO.Command == Never`. Bỏ handler mặc định chỉ ghi log với command thật. `EmployeeManagementBoardFactory.make` trả `FlowBoard<EmployeeManagementIO>`. `AuthenticationBoardFactory.make` cũng phải trả kiểu cụ thể.
- Adapter tạo route ngoài riêng, giữ destination riêng, chuyển `Outer.Input -> Destination.IO.Input` và `Destination.IO.Output -> Outer.Output`. Dùng identity mapper khi có equality. Trong bản này chỉ cho tự chuyển tiếp command và action khi hai kiểu tương ứng bằng nhau. Khác kiểu cần Board nghiệp vụ xử lý tường minh. Không chuyển tiếp payload không nhận dạng qua `sendToMotherboard(data:)`. Xác thực nguồn con trước khi phát sự kiện mới bằng route ngoài.
- Chuyển cả typealias callback, generic extension, initializer, override và test spy sang kiểu mới. Giữ hành vi `TaskingBoard`, `ExecutingType`, callback, cancellation, late completion, thứ tự xử lý, executor và lifecycle. `ActivatableBarrierBoard` nội bộ quản lý hàng đợi khác với `BarrierBoard<IO>` của ComponentKit.

## 6. Đánh giá tác động toàn bộ API 2.0

Phạm vi đối chiếu gồm public interface của Boardy, mã nguồn, [BoardyLegacy](../../../BoardyLegacy), Example và tools. [Audit](../../reference/type-safety-audit.md) ghi nhận 814 khai báo ở baseline trước RFC. Tìm theo tên 7 kiểu thuộc họ port và 6 Board của ComponentKit trong interface cho 57 dòng tham chiếu trực tiếp. Đây là số dòng, không phải số breaking change. Tác động gián tiếp tới protocol witness, generic extension và runtime cần đối chiếu bằng graph sau triển khai.

| Nhóm API | Tác động và cách chuyển |
|---|---|
| `BoardPort<I,O,C,A>`, `SimpleBoardPort<I,O>` | **Phá tương thích nguồn và ABI.** Thay bằng `BoardPort<FeatureIO>`. Bỏ SimpleBoardPort, kể cả khi chỉ cần input/output. Không tạo `AnonymousIO<I,O>` dùng chung vì sẽ làm mất định danh nghiệp vụ. |
| `PortIO<I,O,C,A>`, `PortDestination<I,O,C,A>`, `io` | Đổi còn một IO. Generic helper dùng `D: PortIO`, `D.IO.Output` thay cho `D.O`. Giữ cú pháp `.io(.feature)`. |
| `PortActivation<Input>`, `PortFlow<Output>`, interaction, action, completion | Generic mang IO. Đổi annotation tường minh. Giữ cú pháp thao tác trên payload. Raw handler cũ không phải kiểu trả về từ destination mới. |
| `ServiceMap`, `ioLogin()`, `LoginMainDestination` | Chỉ giữ trong compatibility code v1 nếu cần. V2 bỏ namespace map và destination alias, caller dùng `main.io(.login)`. |
| `Board`, `ModernContinuableBoard`, `ContinuousBoard`, installation, UI context, content watching | Giữ vai trò lớp cha và lifecycle. Board tính năng chuyển sang `TypedBoard`. Helper generic hiện yêu cầu `Guaranteed*` phải chuyển sang `TypedBoard` nếu phục vụ Board mới. |
| `Guaranteed*`, `DedicatedBoard`, `AdaptableBoard`, `ActivatableBoard`, `InteractableBoard` | Giữ cho hạ tầng và mã cũ. Không tự cấp IO. Các hook raw không thay thế yêu cầu typed. Các convenience qua `BoardyLegacy` không điều khiển route typed. |
| `BoardRegistration`, result builder, `BoardProducer`, `BoardContainer`, box, custom producer | Kiểu registration xóa generic bên trong. Thay constraint trên constructor. Thêm yêu cầu nhận registration nguyên vẹn cho dynamic producer. Bulk theo ID vẫn raw. So sánh token khi gỡ. |
| `ModulePlugin`, `ModuleBuilderPlugin`, `TypedModuleBuilderPlugin`, `MainComponent` | Giữ danh sách plugin khác IO, shared component và DI. Adapter typed có initializer mới theo IO và đường apply typed riêng. Không dựa vào dispatch tĩnh của protocol extension khi gọi qua `any ModulePlugin`. |
| `MotherboardType`, `LazyMotherboard`, `BoardDelegate`, `BoardDelivery`, `BoardID` | Bổ sung lookup theo port. Kiểm tra cả ID, IO, nguồn, đích và kênh. Custom motherboard phải đi qua cùng cơ chế trước khi giao sự kiện typed. Giữ định dạng ID và API quản lý phạm vi. |
| `BoardPortChain`, `->>`, `registerFlowSteps` | Endpoint là IO đầu và cuối. Đổi annotation chain. Overload dựa trên `IDFlowStep` chỉ dành cho đường cũ. |
| `FlowManageable`, `BoardFlow`, `ChainBoardFlow`, `IDGenericBoardFlow`, general, variadic, forward, combined | Chia phạm vi sự kiện. Observer raw cũ không tự nhận output typed nữa. `flows` chỉ công khai các handler raw. Chuyển quan sát typed sang `.flow`, `.actionFlow`, `.completion` hoặc specification từ port. |
| `ActivationBarrier`, gateway, `LauncherComponent` | Thêm đăng ký gateway theo port. `install(gatewayBarrier:)` nhận registration typed đã mang route, không nhận thêm ID. Giữ API wildcard và theo ID cho raw. Phân biệt với BarrierBoard của ComponentKit. |
| ComponentKit | Sáu họ generic thay đổi theo §5. Cập nhật subclass, mapper, executor, test và mẫu sinh code. Giữ semantics của progress, error, cancel, completion. |
| `PluginLauncher`, `LauncherPlugin`, `MainOptions`, URL opener, `GuaranteedURLOpenerPlugin` | Giữ launch và parse URL. Thay call site đích bằng `.io(port)`. Parse thành input trước activation. Không suy ra IO từ path hay chuỗi ID. |
| `Bus`, `Locked`, ObjectBox, UIKit helpers, UIComposable, model độc lập | Không cần thêm generic IO vào tiện ích thuần dữ liệu. Kiểm tra binding, lifetime và sự kiện điều khiển của UIComposable tại điểm giáp Board. |
| SwiftPM, CocoaPods, DocC, Legacy | Không thêm dependency hoặc macro. Mốc phát hành cập nhật thành Swift tools 6.4, Swift 5 language mode và iOS 15. Rebuild các module cùng phiên bản. API v1 được hỗ trợ trong phạm vi adapter, không cam kết source compatibility cho generic cũ của ComponentKit. |

### 6.1. Các thay đổi hành vi dễ bỏ sót

- [ExampleFeatureTests](../../../Example/submodules/Tests/ExampleFeatureTests.swift) kiểm chứng plugin, BoardPort, storyboard và phạm vi Board con bằng implementation thật trong Example.
- API `getBoard(identifier:)`, `produceBoard(identifier:)` và `removeBoard(withIdentifier:)` cũ không được coi chuỗi trùng là bằng chứng IO. Bổ sung thao tác quản trị theo port cho các nhu cầu thật, gồm `removeBoard(for:)` và `produceBoard(for:)` đối chiếu đúng hợp đồng. Custom producer vẫn có trách nhiệm trả instance phù hợp với yêu cầu framework.
- Observer toàn cục, callback theo ID, bridge legacy và wildcard gateway cần migrate tường minh. Đánh giá riêng các ứng dụng dùng chúng cho analytics, điều hướng và kiểm soát truy cập. Khi chưa cài được gateway tương ứng, không tự động bỏ qua một kiểm tra bắt buộc.
- Swift không phân biệt hai địa chỉ cùng một IO ở compile time. Không dùng cùng IO cho hai service cần tách biệt. Định danh IO không bảo đảm registration tồn tại, không chứng minh dữ liệu trả về đúng nghiệp vụ và không làm cho thao tác concurrent trở nên an toàn.

## 7. Lộ trình migrate sau duyệt

| Bước | Thay đổi | Điều kiện qua bước |
|---|---|---|
| 1. Kiểm chứng chữ ký | Fixture dương và âm cho associated type mặc định, primary associated type, `some PortIO<IO>`, mở existential sau xóa kiểu, inference `.login`, chuỗi `->>`, handler Never, wrapper đặc biệt | Biên dịch client riêng và cùng module trên Swift 6.4 và toolchain CI. Swift 5 language mode trên compiler mới không thay cho kiểm tra compiler tối thiểu. |
| 2. Core và registry | Đổi BoardIO, port, TypedBoard, cả ba registration, producer, plugin, route và delivery trong cùng đợt | Gọi qua producer, container, plugin existential và custom producer. Không có đường fallback theo bốn kiểu. |
| 3. Client và flows | PortIO, destination, barrier, gateway, typed flows, chain và CombinedFlow | Đúng kênh, cạnh, thứ tự, scope và lifetime. |
| 4. ComponentKit và Example | Migrate cả sáu họ theo §5. Sau đó Authentication, Dashboard, EmployeeManagement | Có kiểm tra lazy activation, task và child ở cả Debug, Release. |
| 5. Tooling và tài liệu | Generator, template v2, lint, fixture, Quick Start, migration, DocC, skill, changelog và inventory | Sinh lại được từ nguồn v1 ngoại tuyến. Client không cần Legacy. |
| 6. Chốt API | Capture interface và graph, review diff theo §6, chạy đầy đủ gate | Chỉ cập nhật baseline 2.0 chưa phát hành sau khi duyệt diff. Giữ baseline 1.x và provenance. |

Các bước là thứ tự làm việc trong cùng đợt thay đổi major. Không phát hành các trạng thái trung gian có hai mô hình port hoặc client không build được.

### 7.1. Example

- Bảy khai báo IO trong ba feature gồm Authentication, Login, Logout, CurrentUser, Dashboard, EmployeeManagement và EmployeeList. Năm lớp Board thường chỉ còn một `typealias IO`. Hai factory Flow trả `FlowBoard<AuthenticationIO>` và `FlowBoard<EmployeeManagementIO>`. Giữ nguyên danh sách service thực tế của launcher, không tự đăng ký thêm root Authentication.
- Login giữ `Output = User`. Logout giữ `Output = User?`. CurrentUser giữ input có observer yếu. Dashboard và EmployeeList dùng mặc định khi không có kênh tùy chỉnh. Không đổi `EmployeeList` thành service công khai. Giữ producer cục bộ của EmployeeManagement.
- Nếu cần duy trì tên cũ cho delegate, builder hoặc model, khai báo alias một chiều như `public typealias LoginOutput = LoginIO.Output`. Khi model gốc là struct như `CurrentUserInput`, dùng `typealias Input = CurrentUserInput` bên trong IO. Tránh vòng alias. Soát tất cả command `Void` trước khi đổi. Cập nhật test và client phụ thuộc kiểu action riêng.

### 7.2. Xcode, CLI, lint và tài liệu

- Sửa [generator](../../../tools/boardy_templates.py) rồi sinh lại [bản v2](../../../tools/templates/v2). Bản nguồn v1 và đường cài v1 giữ nguyên. Bao phủ các biến thể IO và 19 biến thể Board gồm 10 class, 2 Flow, 2 Single Task, 2 Single Result Task, 2 Block Task và 1 Barrier. Cập nhật cả template Module Integration và `init-module.sh --v2`; v2 không sinh ServiceMap.
- Sinh IO nominal một lần ở đúng module. Board thường chỉ có `typealias IO`, activation và logic cần thiết. Bỏ stub barrier trả nil và command rỗng. Factory trả lớp cụ thể, mọi biến thể đều đăng ký bằng port. Kiểm tra target chứa IO độc lập với target implementation. Không sinh raw ID ở plugin.
- [port_lint.py](../../../tools/port_lint.py) hiện tìm static member bằng regex trên `BoardPort<…>`. Cập nhật nhận diện IO, visibility, ID, port, alias và kênh trong file riêng. Bổ sung lỗi raw registration, hook cũ, kiểu bị xóa, lạm dụng SPI và import Legacy. [G4/G5](../../../tools/check_ports.py) phải phát hiện khi parser bỏ sót declaration hoặc trả tập rỗng. Đối chiếu danh sách theo module và service, không chỉ đếm tên duy nhất.
- Chuyển tài liệu RFC 002 thành mốc lịch sử sau khi B được triển khai. Đồng bộ BOARDY_2, ComponentKit, migration, audit, templates, lint, compatibility, ví dụ skill và quy tắc tạo Board cho agent.

## 8. Kiểm chứng bắt buộc trước phát hành

Các tiêu chí dưới đây là điều kiện nghiệm thu sau duyệt. Số đo trong [audit trước RFC](../../reference/type-safety-audit.md) chỉ dùng để so sánh.

| Nhóm | Bằng chứng cần có |
|---|---|
| Compile dương | IO toàn mặc định, IO đủ bốn kênh, IO riêng và công khai, cùng IO nhiều địa chỉ, factory concrete, cùng IO khác implementation, chain ba bước và toàn bộ ComponentKit. |
| Compile âm về danh tính | Hai IO khác tên có **chính xác cùng bốn kiểu**. Tráo port, destination, activation, flow, interaction, action, alias, cả ba factory và child trong builder đều bị từ chối. Board chỉ conform bốn Guaranteed và factory trả existential bị từ chối ở đường typed. |
| Compile âm về dữ liệu | Thiếu activation, thiếu handler Void hoặc enum, gửi lệnh cho Never, sai output/action, sai cả hai cạnh chain, sai kiểu CombinedFlow, sai wrapper Block Task, sai generic adapter, truy cập child nội bộ, tạo port hoặc delivery từ client thường. |
| Runtime registry | Cùng ID khác IO ở cùng scope bị từ chối, scope độc lập hoạt động riêng. Sai IO dù trùng bốn payload, raw trùng ID, đổi binding, gỡ giả, producer tái nhập, sai owner, cache cũ, alias đổi IO, retry hợp lệ, plugin qua existential và box. |
| Runtime delivery | Optional nil, output Void, command Void đúng một lần, replay, sai kênh, nguồn đã bị thay, output cũng là action/model điều khiển, không rò sang observer raw. Kiểm tra dương và âm qua adapter Legacy riêng. |
| Runtime flow và lifecycle | Hai action cùng kiểu khác port, nhiều observer, handler tái nhập, chuỗi dài, collection và các arity 2–5, thứ tự, duplicate, optional nil, reset, complete, gateway và barrier trễ, task cancel và callback sau khi hủy. |
| Tích hợp | Gọi từ app tới plugin thật bằng BoardPort và child scope. Cài template ngoại tuyến, sinh lại, diff, biên dịch module IO, plugin và client độc lập. Kiểm tra đường Legacy riêng. |

1. Chạy `bash tools/verify-boardy-v2.sh` cho G1–G5 và `python3 tools/verify-templates.py`. Giữ đủ mục đích của 25 fixture âm cũ. Thay cú pháp cũ để chúng thất bại đúng diagnostic dự kiến, không vì sai số generic hay thiếu import. Có fixture dương cùng setup.
2. Chạy workspace Debug đầy đủ, Release có test registry, delivery, flow và ComponentKit, SwiftPM trên iOS Simulator, client SwiftPM smoke, lint cả hai podspec và build library evolution cho cả hai module. Ghi riêng test bị skip, compiler, SDK, deployment target kiểm chứng, runtime thực tế và CI.
3. Dùng [capture](../../../tools/capture-public-api.sh), [graph](../../../tools/derive-api-graph.sh) và [verify](../../../tools/verify-public-api.sh) để phân loại từng khác biệt trước khi chốt baseline mới. Phải giải thích mọi API bị mất ngoài kế hoạch. Kiểm tra BoardyLegacy bằng client riêng vì baseline chỉ bao phủ Boardy. Không hạ gate để hợp thức hóa thay đổi.

## 9. Quyết định đã duyệt

Áp dụng phương án B đồng bộ cho hợp đồng nominal, một bộ hook typed, registration theo port, cách ly route và sự kiện sau khi xóa kiểu, cùng việc migrate ComponentKit. Bỏ cú pháp port bốn kiểu, SimpleBoardPort, các generic ComponentKit cũ và hành vi dùng ID raw để tác động vào port typed. Command mặc định là `Never`. Tín hiệu `Void` cần handler.

Trên iOS trước 16, compiler từ chối dynamic cast thẳng sang `any TypedBoard<IO>`. Framework mở conformance `TypedBoard` rồi đối chiếu giá trị generic nội bộ `BoundBoard<IO>`. Cách này giữ nguyên API public và kiểm tra đúng danh tính IO, không dùng ép kiểu cưỡng bức. Xem [audit](../../reference/type-safety-audit.md) để biết môi trường thực tế.

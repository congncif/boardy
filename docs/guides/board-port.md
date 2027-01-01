# Truy cập workflow bằng BoardPort

Boardy v2 dùng `BoardPort<IO>` làm public entry point duy nhất cho một service. Port ràng buộc `BoardIO`, registry và bốn kênh typed trong cùng một contract. Caller không cần namespace `ServiceMap`, accessor module hoặc ID raw.

```swift
import Authentication
import Boardy

func login(_ main: any FlowMotherboard) {
    main.io(.login).flow.handle { user in
        print(user.username)
    }
    main.io(.login).activation.activate()
}
```

`BoardPort` được khai báo trong module IO. ID vẫn nằm ở scope internal, còn static port là contract public mà caller được phép dùng.

```swift
@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let pubLogin: BoardID = "pub.mod.Authentication.Login"
}

public extension BoardPort where IO == LoginIO {
    static var login: BoardPort<LoginIO> {
        .init(.pubLogin)
    }
}
```

`main.io(.login)` trả về `some PortIO<LoginIO>` với activation, output flow, command interaction và action flow. Khi cần `completion` hoặc `completer`, module khai báo port có thể dùng SPI `BoardPortDeclaration` để tạo `PortDestination<LoginIO>` trực tiếp trong internal code. Public caller vẫn nên dùng opaque `PortIO` để giữ boundary nhỏ.

## So với ServiceMap

Chỉ `BoardyLegacy` cung cấp `ServiceMap`, `serviceMap` và `link()` cho module v1. Mã v2 mới không tạo `ServiceMap`, `link()` hoặc extension kiểu `modAuthentication.ioLogin`. Khi migrate, thay đường dẫn cũ bằng port tương ứng.

| Cũ | v2 |
|---|---|
| `main.serviceMap.modAuthentication.ioLogin.activation.activate()` | `main.io(.login).activation.activate()` |
| `main.serviceMap.modAuthentication.ioLogin.flow.handle(handler)` | `main.io(.login).flow.handle(handler)` |
| `serviceMap.mainboard.io(.logout)` trong board | `sendOutput(.logoutRequested)`, plugin gọi `main.io(.logout).activation.activate()` |

Port vẫn kiểm tra kiểu input, output, command và action ở compile time. Caller không thể chọn lại IO bằng ID hoặc truyền kiểu payload khác contract.

## Case study Dashboard

Trước khi migrate, Dashboard tự tìm parent motherboard để mở Login, Logout và EmployeeManagement. Cách này buộc board biết cả nơi cài đặt lẫn địa chỉ của từng service. Sau khi migrate, [DashboardBoard](../../Example/submodules/Dashboard/Sources/Components/Microboards/DashboardBoard.swift) chỉ phát yêu cầu của người dùng. [DashboardIO](../../Example/submodules/Dashboard/IO/Interface/DashboardInOut.swift) chọn `DashboardIntent` làm Output.

```swift
func openLogin() {
    sendOutput(.loginRequested)
}
```

[DashboardLauncherPlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift) đăng ký factory với `.dashboard` và nối bốn nhánh trong `ModuleComponent.launchSettings`. Handler giữ tham chiếu yếu đến `main` vì chính motherboard lưu flow.

```swift
main.io(.dashboard).flow.handle { [weak main] intent in
    guard let main else { return }
    switch intent {
    case let .currentUserRequested(observer):
        main.io(.currentUser).activation.activate(with: CurrentUserInput(observer: observer))
    case .loginRequested:
        main.io(.login).activation.activate()
    case .logoutRequested:
        main.io(.logout).activation.activate()
    case .employeeManagementRequested:
        main.io(.employeeManagement).activation.activate()
    }
}
```

Dashboard IO phụ thuộc Authentication IO để truyền `CurrentUserObserver`. Khai báo dependency này ở cả [SwiftPM](../../Example/submodules/Package.swift) và [CocoaPods](../../Example/submodules/Dashboard/Dashboard.podspec). EmployeeList vẫn là port nội bộ của EmployeeManagement.

**Kiểm tra thứ tự nghiệp vụ.** Login và Logout cùng nhận `Void`, nên đổi chỗ hai nhánh vẫn biên dịch. [ExampleFeatureTests](../../Example/submodules/Tests/ExampleFeatureTests.swift) kiểm tra lời chào cập nhật trước khi công bố kết quả Login, Logout chờ xác nhận và nút nhân viên mở đúng danh sách. [ClientBypass](../../Example/Tests/CompileFailures/ClientBypass.swift.fixture) kiểm tra chiều ngược lại khi caller cố dùng ServiceMap hoặc chọn sai kiểu.

Áp dụng cách này khi board cần yêu cầu một service cùng cấp. Plugin sở hữu flow quyết định đích. Chỉ chuyển handler lên application root khi ứng dụng cần điều phối giữa các plugin. Xem [các bước migration](../migrations/2.0.md#routing-boundary).

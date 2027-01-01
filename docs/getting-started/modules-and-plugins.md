# Modules and plugins

[Tạo app và khởi động PluginLauncher](bootstrap.md#composition-root)

Keep public contracts in an **IO target** and implementations in a **Plugins target**. Clients import IO. Each plugin depends on its IO module. The app assembles launchers at startup.

## Launching Example

[AppDelegate](../../Example/Sources/AppDelegate+Launcher.swift) gọi `initializePlugins()` một lần khi khởi động. [SceneDelegate](../../Example/Sources/AppDelegate.swift) nhận window rồi gọi `launchPlugins(in:)`. Đoạn dưới minh họa nhánh Dashboard. Các flow thuộc Dashboard được khai báo ở [ModuleComponent.launchSettings](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift).

Để chạy Dashboard trong scheme **Boardy-Example-SPM**, bỏ chọn `-BoardyDismissalSample` tại **Edit Scheme → Run → Arguments**. Khi bật, [sample](dismissal-sample.md) dùng cửa sổ riêng để đếm snapshot.

```swift
import UIKit
import Boardy
import Dashboard
import DashboardPlugins
import AuthenticationPlugins
import EmployeeManagementPlugins

func initializePlugins() {
    PluginLauncher.with(options: .default)
        .install(launcherPlugin: DashboardLauncherPlugin())
        .install(launcherPlugin: AuthenticationLauncherPlugin())
        .install(launcherPlugin: EmployeeManagementLauncherPlugin())
        .initialize()
}

func launchPlugins(in window: UIWindow) {
    PluginLauncher.shared.launch(in: window) { main in
        main.io(.dashboard).activation.activate()
    }
}
```

## MainOptionKey

Khi app và plugin dùng chung cấu hình khởi động, khai báo mỗi tùy chọn bằng một kiểu riêng trong target mà cả hai cùng import. [`MainOptionKey`](../../Boardy/ModulePlugin/ModulePlugin.swift) gắn kiểu giá trị với khóa qua `associatedtype Value`. Swift có thể suy luận `Value` từ `defaultValue`.

```swift
import Boardy

public enum AppEnvironment: Sendable {
    case production, staging
}

public enum EnvironmentKey: MainOptionKey {
    public static let defaultValue = AppEnvironment.production
}

public enum EnableLogging: MainOptionKey {
    public static let defaultValue = false
}
```

Trong `initializePlugins()` ở trên, truyền cấu hình trước khi cài plugin.

```swift
let options = MainOptions.default
    .with(EnvironmentKey.self, .staging)
    .with(EnableLogging.self, true)

PluginLauncher.with(options: options)
    .install(launcherPlugin: DashboardLauncherPlugin())
    .install(launcherPlugin: AuthenticationLauncherPlugin())
    .install(launcherPlugin: EmployeeManagementLauncherPlugin())
    .initialize()
```

Trong [DashboardLauncherPlugin](../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift), đặt tên tham số của `prepareForLaunching(withOptions:)` là `options`. Thêm đoạn sau vào đầu hàm rồi dùng `return ModuleComponent(...)` để trả về cấu hình module.

```swift
let environment = options[EnvironmentKey.self]
if options[EnableLogging.self] {
    print("Dashboard đang chạy trên môi trường \(environment)")
}
```

Compiler suy luận `environment` là `AppEnvironment` và từ chối cả việc ghi `"true"` vào `EnableLogging` lẫn đọc khóa này thành `Int`. Trong `didLoad` và factory của `TypedModuleBuilderPlugin`, đọc cùng cấu hình qua `shared.options[EnvironmentKey.self]`.

- Mỗi lần gọi `with(_:_:)` trả về một bản sao. Ghi lại cùng khóa chỉ đổi giá trị trên bản sao mới. Hai kiểu khóa riêng biệt có thể trùng tên và cùng kiểu giá trị.
- Chỉ khóa chưa được gán mới dùng `defaultValue`. Nếu `Value` là Optional, ghi `nil` tường minh sẽ trả về `nil` khi đọc.
- `MainOptions.Key` và `MainOption` vẫn dùng kho cũ. Chuyển bên ghi và bên đọc của từng tùy chọn cùng lúc. Ví dụ, `.environment` và `EnvironmentKey.self` là hai khóa độc lập.

`install(launcherPlugin:)` gọi `prepareForLaunching(withOptions:)` ngay khi cài plugin. Nếu app bắt buộc phải cung cấp một giá trị, hãy yêu cầu giá trị đó trong initializer của plugin. Với dữ liệu thay đổi theo từng lần `launch(in:)`, truyền qua `Input` của board được kích hoạt.

## Registering a service

`LauncherPlugin.prepareForLaunching(withOptions:)` returns a `ModuleComponent`. Place one `TypedModuleBuilderPlugin` per service in `modulePlugins`. The `didLoad` callback runs after registration. The factory runs when the producer needs a board.

[Authentication](../../Example/submodules/Authentication/Sources/Integration/AuthenticationModulePlugin.swift) registers `.currentUser`, `.login` and `.logout`. A port declaration alone creates no registration. For example, this launcher has no factory for `.authentication`.

## Keeping a child private

This entry from [EmployeeManagementModulePlugin.swift](../../Example/submodules/EmployeeManagement/Sources/Integration/EmployeeManagementModulePlugin.swift) gives the parent a local producer for the list.

```swift
TypedModuleBuilderPlugin(port: .employeeManagement, registrations: { _, local in
    BoardRegistration(port: .employeeList) { id in
        EmployeeListBoard(identifier: id, builder: EmployeeListBuilder(), producer: local)
    }
}) { id, _, local in
    EmployeeManagementBoardFactory.make(identifier: id, producer: local)
}
```

Only `.employeeManagement` is registered at the root. The `.employeeList` port is internal to EmployeeManagementPlugins. Each factory forwards the supplied ID unchanged. Its concrete return type allows Swift to check all four channels before type erasure.

[testEmployeeManagementActivatesItsPrivateListInsideTheParent](../../Example/submodules/Tests/ExampleFeatureTests.swift) verifies that the root cannot resolve the private list while the nested Motherboard can produce the list. The [visibility fixture](../../Example/Tests/CompileFailures/EmployeeListIsInternal.swift.fixture) checks access from a client.

[CLI scaffolding](../reference/templates.md) · [BoardPort access](../guides/board-port.md) · [Deep links](deep-links.md) · [Gateway barriers](../guides/activation-barriers.md)

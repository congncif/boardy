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

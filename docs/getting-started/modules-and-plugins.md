# Modules and plugins

[Tạo app và khởi động PluginLauncher](bootstrap.md#composition-root)

Keep public contracts in an **IO target** and implementations in a **Plugins target**. Clients import IO. Each plugin depends on its IO module. The app assembles launchers at startup.

## Launching Example

Link the Example targets and retain the window. Install the services used by Dashboard before activating it.

```swift
import UIKit
import Boardy
import Dashboard
import DashboardPlugins
import AuthenticationPlugins
import EmployeeManagementPlugins

func launchApp(in window: UIWindow) {
    PluginLauncher.with(options: .default)
        .install(launcherPlugin: AuthenticationLauncherPlugin())
        .install(launcherPlugin: EmployeeManagementLauncherPlugin())
        .install(launcherPlugin: DashboardLauncherPlugin())
        .initialize()
        .launch(in: window) { main in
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

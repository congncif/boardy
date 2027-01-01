# Dashboard

[DashboardLauncherPlugin](Sources/Integration/DashboardModulePlugin.swift) constructs [DashboardBoard](Sources/Components/Microboards/DashboardBoard.swift) with a builder and local producer. The [port](IO/Interface/DashboardIOInterface.swift) accepts Void. Call `main.io(.dashboard).activation.activate()` after installing launchers and the UI context.

[App assembly](../../../docs/getting-started/modules-and-plugins.md) · [Void input](../../../docs/guides/examples/dashboard-void-port.md) · [testDashboardInstallsItsNavigationControllerAndLoadsTheCurrentUser](../Tests/ExampleFeatureTests.swift)

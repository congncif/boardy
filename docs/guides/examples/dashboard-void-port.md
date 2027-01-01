# Dashboard takes Void

[DashboardInOut](../../../Example/submodules/Dashboard/IO/Interface/DashboardInOut.swift) uses the defaults of BoardIO. The [Dashboard port](../../../Example/submodules/Dashboard/IO/Interface/DashboardIOInterface.swift) is a `BoardPort<DashboardIO>`. Command defaults to Never.

[DashboardLauncherPlugin](../../../Example/submodules/Dashboard/Sources/Integration/DashboardModulePlugin.swift) forwards the ID and local producer to DashboardBoard. Call `main.io(.dashboard).activation.activate()` after [installing the context](../../getting-started/modules-and-plugins.md).

[testDashboardInstallsItsNavigationControllerAndLoadsTheCurrentUser](../../../Example/submodules/Tests/ExampleFeatureTests.swift) checks the factory and both activation paths. [DashboardWrongInput](../../../Example/Tests/CompileFailures/DashboardWrongInput.swift.fixture) verifies rejection of Int.

# EmployeeManagement

The [launcher](Sources/Integration/EmployeeManagementModulePlugin.swift) registers the [parent port](IO/Interface/EmployeeManagementIOInterface.swift) at the root and the [list port](Sources/Components/Microboards/List/EmployeeListIOInterface.swift) on the local producer. Clients call `main.io(.employeeManagement).activation.activate()`.

[Nested registration](../../../docs/getting-started/modules-and-plugins.md) · [testEmployeeManagementActivatesItsPrivateListInsideTheParent](../Tests/ExampleFeatureTests.swift)

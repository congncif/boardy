# A private employee list

EmployeeManagement publishes the [parent port](../../../Example/submodules/EmployeeManagement/IO/Interface/EmployeeManagementIOInterface.swift). The [child port](../../../Example/submodules/EmployeeManagement/Sources/Components/Microboards/List/EmployeeListIOInterface.swift) is internal to EmployeeManagementPlugins.

Use [nested registration](../../getting-started/modules-and-plugins.md) and supply the same local producer to both factories. Clients call `main.io(.employeeManagement).activation.activate()`. Only the implementation module calls `local.io(.employeeList).activation.activate()`.

[ExampleFeatureTests](../../../Example/submodules/Tests/ExampleFeatureTests.swift) checks both producers at runtime. [EmployeeListIsInternal](../../../Example/Tests/CompileFailures/EmployeeListIsInternal.swift.fixture) verifies the client cannot reference the child.

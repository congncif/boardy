# Login returns User

The [migration example](../../migrations/2.0.md) includes the IO declaration, factory and caller changes. [Authentication](../../../Example/submodules/Authentication/README.md) links to the implementation.

LoginIO uses Void input, User output, Never command and BoardFlowNoneAction. Subscribe before `main.io(.login).activation.activate()`. [testLoginPortObservesTheRegisteredSource](../../../Example/submodules/Tests/ExampleFeatureTests.swift) checks the launcher factory and uses the registered LoginBoard to deliver the same User through the typed port. Verify wrong input through the [port](../../../Example/Tests/CompileFailures/LoginWrongInput.swift.fixture).

[LoginIOInterface](../../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift) defines the public `BoardPort<LoginIO>` declaration. Callers use `main.io(.login)` directly, without a generated destination alias or ServiceMap extension.

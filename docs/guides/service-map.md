# ServiceMap and PortDestination

ServiceMap groups services by module. These functions start the same Login feature after AuthenticationLauncherPlugin has been installed. Choose one entry point per presentation.

```swift
import Boardy
import Authentication

func loginByPort(_ main: any FlowMotherboard) {
    main.io(.login).activation.activate()
}

func loginByMap(_ main: any FlowMotherboard) {
    main.serviceMap.modAuthentication.ioLogin.activation.activate()
}
```

## Maintaining an accessor in the IO target

[AuthenticationServiceMap](../../Example/submodules/Authentication/IO/Shared/AuthenticationServiceMap.swift) creates a namespace with `link()`. [LoginIOInterface](../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift) defines `LoginMainDestination` and the internal `ioLogin()` helper. The public accessor returns that destination.

```swift
public final class AuthenticationServiceMap: ServiceMap {}

public extension ServiceMap {
    var modAuthentication: AuthenticationServiceMap { link() }
}

public extension AuthenticationServiceMap {
    var ioLogin: LoginMainDestination { mainboard.ioLogin() }
}
```

`main.io(.login)` returns `some PortIO` with four channels. The concrete `PortDestination` behind `LoginMainDestination` also exposes `completion` and `completer`. Those extra properties are unavailable through the opaque return type.

## Migration checks

Preserve accessor names for existing clients. Remove optional ID parameters and type reselection. [testLoginPortAndServiceMapObserveTheSameRegisteredSource](../../Example/submodules/Tests/ExampleFeatureTests.swift) compares results from the same source. [LoginLegacyWrongInput](../../Example/Tests/CompileFailures/LoginLegacyWrongInput.swift.fixture) checks incorrect input through ServiceMap. The migrated accessor requires no BoardyLegacy dependency.

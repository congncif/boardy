# Authentication

[AuthenticationLauncherPlugin](Sources/Integration/AuthenticationModulePlugin.swift) registers three services. Clients import Boardy and Authentication. The app installs the launcher from AuthenticationPlugins.

| Port | Input → output | Source |
|---|---|---|
| `.login` | Void → User | [IO](IO/Interface/Login/LoginIOInterface.swift) |
| `.currentUser` | CurrentUserInput → Void, with updates via a weak observer | [Input](IO/Interface/CurrentUser/CurrentUserInOut.swift) |
| `.logout` | Void → User? | [IO](IO/Interface/Logout/LogoutIOInterface.swift) |

The `.authentication` port has a separate declaration and no factory in this launcher. [ExampleFeatureTests](../Tests/ExampleFeatureTests.swift) exercises its real factories, observer and storyboard. See [Login migration](../../../docs/migrations/2.0.md).

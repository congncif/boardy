# Opening deep links with PluginLauncher

Register an opener on an initialized launcher. In Example, install AuthenticationLauncherPlugin and prepare the UI context before opening Login. The following handler matches the scheme, host and path of `https://example.org/login`.

```swift
import Boardy
import Authentication

func registerLoginLink(on launcher: PluginLauncher) {
    launcher.installURLOpenerPlugin(name: "login") { url in
        url.scheme == "https" && url.host == "example.org" && url.path == "/login"
    } handler: { main in
        main.io(.login).activation.activate()
    }
}
```

Call `launcher.open(url: url)` or `launcher.open(link: link)` from the app's URL handler. The returned names identify matching candidates **before selection**. When several plugins match, `URLOpenerSelectionHandler` can choose a subset or none. Observe board output to track the business outcome.

## Passing parameters

The next port accepts a positive integer. Return `.no` when parsing fails. A module that packages its own opener can apply the same checks in `GuaranteedURLOpenerPlugin.willOpen(url:)`.

```swift
import Boardy

enum ItemIO: BoardIO { typealias Input = Int }

func registerItemLink(on launcher: PluginLauncher, port: BoardPort<ItemIO>) {
    launcher.installURLOpenerPlugin(name: "item") { url -> URLOpeningOption<Int> in
        guard url.scheme == "https", url.host == "example.org",
              url.pathComponents.count == 3, url.pathComponents[1] == "items",
              let id = Int(url.lastPathComponent), id > 0 else { return .no }
        return .yes(id)
    } handler: { main, id in
        main.io(port).activation.activate(with: id)
    }
}
```

Test unmatched URLs, invalid parameters, single matches and multiple matches with only one selected handler. See [LauncherTests](../../Example/Tests/LauncherTests.swift) and [app assembly](modules-and-plugins.md).

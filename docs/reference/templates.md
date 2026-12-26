# Generating BoardPort code in Xcode

Run `bash tools/install-template.sh` at the repository root. It copies [bundled templates](../../tools/templates/README.md) without downloading external repositories. Four entries carry the **Boardy v2** prefix. The installer preserves existing v1 entries and installs missing ones. Both versions share Service Map. Set `BOARDY_TEMPLATE_DIR` to test an isolated installation.

The v2 IOInterface template imports the declaration SPI, limits ID visibility and generates a `PortDestination` accessor without an arbitrary ID argument. For v1 templates used with 2.0, link and import BoardyLegacy alongside Boardy where legacy destinations remain. See [migration constraints](../migrations/2.0.md).

## Login in Authentication

1. In Authentication, select **Boardy v2 IO Interface**, set Module Name to `Login`, port name to `login` and visibility to Public. If using ServiceMap, create `AuthenticationServiceMap` first with Service Map.
2. Declare `public typealias Output = User` inside `LoginIO` in InOut. Keep the same port name when generating the board.
3. In AuthenticationPlugins, select **Boardy v2 Full UI Board**. Enter `Login` and `login`, choose MVC, VIP or SwiftUI, enable Use Interface Module and enter `Authentication`. Disabling this option generates internal IO with an ID such as `.modLogin`.
4. For a new launcher, choose **Boardy v2 Module Integration** with the same names and IO module. For an existing launcher, replace the old entry for that ID in `modulePlugins`.

```swift
TypedModuleBuilderPlugin(port: .login) { id, _, local in
    LoginBoardFactory.make(identifier: id, producer: local)
}
```

The default factory creates a parameterless builder. Inject dependencies at the factory as in [Example Login](../../Example/submodules/Authentication/Sources/Integration/AuthenticationModulePlugin.swift). For a child, return `LoginBoardFactory.registration(producer: local)` inside the parent's `registrations` closure. Register each service once.

## Non-UI boards

All variants generate concrete factories and typed registrations, including task and barrier boards. Each factory forwards the supplied ID. A FlowBoard with a command requires a flowInteraction closure.

For separate IO, choose **Public Block Task**, **Public Single Task** or **Public Single Result Task** as appropriate. The IO input is `BlockTaskParameter<Payload, Output>` for Block Task and `BarrierRequest<Output>` for Barrier. Use the same type on the accessor. Complete all placeholders, especially task completion. See [ComponentKit](../guides/component-kit.md).

## Command line

In an empty directory run `bash /path/to/boardy/tools/init-module.sh --v2 DADCheckout`. This generates DADCheckout, a `.checkout` port, a FlowBoard factory and a typed plugin. Omitting `--v2` selects v1. The v2 podspec targets iOS 15+ and the Boardy 2.x line. Use a local checkout until publication.

## Verification

From the repository root with Xcode, Git, Python 3, SwiftLint, installed Pods and the simulator, run both commands.

```bash
bash tools/verify-boardy-v2.sh
python3 tools/verify-templates.py
```

The second command installs into a temporary directory, expands template variables, fills business placeholders with `()` for type checking and compiles IO modules for iOS Simulator. It checks legacy ServiceMap interoperability and incorrect input. The Xcode wizard, storyboards and unfinished business behavior remain outside this check.

import Boardy
import ___MODULE___

public struct ___FEATURE___LauncherPlugin: LauncherPlugin {
    public init() {}

    public func prepareForLaunching(withOptions options: MainOptions) -> ModuleComponent {
        ModuleComponent(modulePlugins: [
            TypedModuleBuilderPlugin(port: .___PORT___) { id, _, local in
                ___FEATURE___Board(identifier: id, builder: ___FEATURE___Builder(), producer: local)
            }
        ])
    }
}

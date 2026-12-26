//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Boardy v2
//

import Boardy
import Foundation
import ___VARIABLE_interfaceModuleName___

struct ___VARIABLE_moduleName___URLOpenerPlugin: GuaranteedURLOpenerPlugin {
    typealias Parameter = Void
    
    func willOpen(url: URL) -> URLOpeningOption<Parameter> {
        // return .yes if need to process a deep link
        return .no
    }
    
    func mainboard(_ mainboard: any FlowMotherboard, openWith parameter: Parameter) {
        // Activate corresponding board here
    }
}

public struct ___VARIABLE_moduleName___LauncherPlugin: LauncherPlugin {
    public init() { /**/ }

    public func prepareForLaunching(withOptions options: MainOptions) -> ModuleComponent {
        ModuleComponent(
            modulePlugins: [
                TypedModuleBuilderPlugin(port: .___VARIABLE_portName___) { id, _, local in
                    ___VARIABLE_moduleName___BoardFactory.make(identifier: id, producer: local)
                }
            ],
            urlOpenerPlugins: [
                ___VARIABLE_moduleName___URLOpenerPlugin()
            ]
        )
    }
}

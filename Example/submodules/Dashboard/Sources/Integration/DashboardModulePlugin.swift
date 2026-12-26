//
//  DashboardModulePlugin.swift
//  DashboardPlugins
//
//  Created by NGUYEN CHI CONG on 22/8/24.
//  Compatible with Boardy 1.56 or later
//

import Boardy
import Dashboard
import Foundation

struct DashboardURLOpenerPlugin: GuaranteedURLOpenerPlugin {
    typealias Parameter = Void

    func willOpen(url _: URL) -> URLOpeningOption<Parameter> {
        // return .yes if need to process a deep link
        .no
    }

    func mainboard(_: any FlowMotherboard, openWith _: Parameter) {
        // Activate corresponding board here
    }
}

public struct DashboardLauncherPlugin: LauncherPlugin {
    public init() { /**/ }

    public func prepareForLaunching(withOptions _: MainOptions) -> ModuleComponent {
        ModuleComponent(
            modulePlugins: [
                TypedModuleBuilderPlugin(port: .dashboard) { id, _, local in
                    DashboardBoard(identifier: id, builder: DashboardBuilder(), producer: local)
                },
            ],
            urlOpenerPlugins: [
                DashboardURLOpenerPlugin(),
            ]
        )
    }
}

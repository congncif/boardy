//
//  DashboardModulePlugin.swift
//  DashboardPlugins
//
//  Created by NGUYEN CHI CONG on 22/8/24.
//  Boardy 2.0
//

import Boardy
import Authentication
import Dashboard
import EmployeeManagement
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
            ],
            launchSettings: { main in
                main.io(.dashboard).flow.handle { [weak main] intent in
                    guard let main else { return }
                    switch intent {
                    case let .currentUserRequested(observer):
                        main.io(.currentUser).activation.activate(with: CurrentUserInput(observer: observer))
                    case .loginRequested:
                        main.io(.login).activation.activate()
                    case .logoutRequested:
                        main.io(.logout).activation.activate()
                    case .employeeManagementRequested:
                        main.io(.employeeManagement).activation.activate()
                    }
                }
            }
        )
    }
}

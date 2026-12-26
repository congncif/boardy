//
//  EmployeeManagementModulePlugin.swift
//  EmployeeManagementPlugins
//
//  Created by NGUYEN CHI CONG on 22/8/24.
//  Compatible with Boardy 1.56 or later
//

import Boardy
import EmployeeManagement
import Foundation

struct EmployeeManagementURLOpenerPlugin: GuaranteedURLOpenerPlugin {
    typealias Parameter = Void

    func willOpen(url _: URL) -> URLOpeningOption<Parameter> {
        // return .yes if need to process a deep link
        .no
    }

    func mainboard(_: any FlowMotherboard, openWith _: Parameter) {
        // Activate corresponding board here
    }
}

public struct EmployeeManagementLauncherPlugin: LauncherPlugin {
    public init() { /**/ }

    public func prepareForLaunching(withOptions _: MainOptions) -> ModuleComponent {
        ModuleComponent(
            modulePlugins: [
                TypedModuleBuilderPlugin(port: .employeeManagement, registrations: { _, local in
                    BoardRegistration(port: .employeeList) { id in
                        EmployeeListBoard(identifier: id, builder: EmployeeListBuilder(), producer: local)
                    }
                }) { id, _, local in
                    EmployeeManagementBoardFactory.make(identifier: id, producer: local)
                },
            ],
            urlOpenerPlugins: [
                EmployeeManagementURLOpenerPlugin(),
            ]
        )
    }
}

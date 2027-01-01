//
//  AuthenticationModulePlugin.swift
//  Authentication
//
//  Created by BOARDY on 6/1/21.
//  Compatible with Boardy 1.56 or later
//

import Authentication
import Boardy
import Foundation

struct AuthenticationURLOpenerPlugin: GuaranteedURLOpenerPlugin {
    typealias Parameter = Void

    func willOpen(url _: URL) -> URLOpeningOption<Parameter> {
        // return .yes if need to process a deep link
        .no
    }

    func mainboard(_: any FlowMotherboard, openWith _: Parameter) {
        // Activate corresponding board here
    }
}

public struct AuthenticationLauncherPlugin: LauncherPlugin {
    public init() { /**/ }

    public func prepareForLaunching(withOptions _: MainOptions) -> ModuleComponent {
        ModuleComponent(
            modulePlugins: [
                TypedModuleBuilderPlugin(port: .currentUser) { id, _, local in
                    CurrentUserBoard(identifier: id, producer: local, authStateProvider: AuthStateProvider.shared)
                },
                TypedModuleBuilderPlugin(port: .login) { id, _, local in
                    LoginBoard(identifier: id,
                               builder: LoginBuilder(authStateProvider: AuthStateProvider.shared),
                               producer: local)
                },
                TypedModuleBuilderPlugin(port: .logout) { id, _, local in
                    LogoutBoard(identifier: id, producer: local, authStateProvider: AuthStateProvider.shared)
                },
            ],
            urlOpenerPlugins: [
                AuthenticationURLOpenerPlugin(),
            ]
        )
    }
}

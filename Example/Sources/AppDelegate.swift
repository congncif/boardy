//
//  AppDelegate.swift
//  Boardy_Example
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Copyright © 2024 [iF] Solution. All rights reserved.
//

import Boardy
import Foundation
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        initializePlugins()
        return true
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let window else { preconditionFailure("Main.storyboard chưa tạo UIWindow") }
        launchPlugins(in: window)
        self.scene(scene, openURLContexts: connectionOptions.urlContexts)
    }

    func scene(_: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        for context in contexts {
            _ = PluginLauncher.shared.open(url: context.url)
        }
    }
}

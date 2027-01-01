//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Compatible with Boardy 1.55.1 or later
//

import ___VARIABLE_interfaceModuleName___
import UIKit

// MARK: - Inward

/// Use for pushing messages inwards from outside
protocol ___VARIABLE_moduleName___Controllable: AnyObject {}

// MARK: - Outward

/// Use for ViewController sending messages to outside directly
protocol ___VARIABLE_moduleName___ActionDelegate: AnyObject {
    func close(from source: ___VARIABLE_moduleName___UserInterface, isDone: Bool)
}

/// Use for Controller (Interactor) sending messages to outside
protocol ___VARIABLE_moduleName___ControlDelegate: AnyObject {
    func loadData()
    func performCompletion(_ output: ___VARIABLE_moduleName___Output)
}

/// Interface combined of above two delegates for convenience using purpose
protocol ___VARIABLE_moduleName___Delegate: ___VARIABLE_moduleName___ActionDelegate, ___VARIABLE_moduleName___ControlDelegate {}

// MARK: - Interface

/// Defined interface for outside using purpose
protocol ___VARIABLE_moduleName___UserInterface: UIViewController {}

struct ___VARIABLE_moduleName___Interface {
    let userInterface: ___VARIABLE_moduleName___UserInterface
    let controller: ___VARIABLE_moduleName___Controllable
}

/// Construct and connect dependencies
protocol ___VARIABLE_moduleName___Buildable {
    func build(withDelegate delegate: ___VARIABLE_moduleName___Delegate?, input: ___VARIABLE_moduleName___Input) -> ___VARIABLE_moduleName___Interface
}

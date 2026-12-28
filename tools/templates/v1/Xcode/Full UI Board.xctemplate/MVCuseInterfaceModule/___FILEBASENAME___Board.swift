//
//  ___FILENAME___
//  ___TARGETNAME___
//
//  Created by ___FULLUSERNAME___ on ___DATE___.
//  Compatible with Boardy 1.55.1 or later
//

import Boardy
import Foundation
import SiFUtilities
import UIKit
import ___VARIABLE_interfaceModuleName___

final class ___VARIABLE_moduleName___Board: ModernContinuableBoard, GuaranteedBoard, GuaranteedOutputSendingBoard, GuaranteedActionSendingBoard, GuaranteedCommandBoard {
	typealias InputType = ___VARIABLE_moduleName___Input
    typealias OutputType = ___VARIABLE_moduleName___Output
    typealias FlowActionType = ___VARIABLE_moduleName___Action
    typealias CommandType = ___VARIABLE_moduleName___Command

    // MARK: Dependencies

    private let builder: ___VARIABLE_moduleName___Buildable

    init(identifier: BoardID, builder: ___VARIABLE_moduleName___Buildable, producer: ActivatableBoardProducer) {
        self.builder = builder
        super.init(identifier: identifier, boardProducer: producer)
        registerFlows()
    }

    /// Build and run an instance of Boardy micro-service
    func activate(withGuaranteedInput input: InputType) {
        let component = builder.build(withDelegate: self, input: input)
        let viewController = component.userInterface
        dismissBus.connect(target: viewController) { [weak self] target, event in
            guard target === event.source else { return }
            let isDone = event.isDone
            if let navigation = target.navigationController, navigation.topViewController === target,
               navigation.viewControllers.first !== target {
                navigation.popViewController(animated: true)
                self?.complete(isDone)
                return
            }
            target.dismiss(animated: true) { [weak self] in
                self?.complete(isDone)
            }
        }
        motherboard.putIntoContext(viewController)
        rootViewController.show(viewController)
    }

    /// Setup a barrier that needs to be overcome before activating
    func activationBarrier(withGuaranteedInput input: InputType) -> ActivationBarrier? { nil }

    /// Handle the command received from other boards
    func interact(guaranteedCommand: CommandType) {}

    // MARK: Private properties

    private let dismissBus = Bus<(source: ___VARIABLE_moduleName___UserInterface, isDone: Bool)>()
}

extension ___VARIABLE_moduleName___Board: ___VARIABLE_moduleName___Delegate {
    func loadData() {}

    func close(from source: ___VARIABLE_moduleName___UserInterface, isDone: Bool) {
        dismissBus.transport(input: (source, isDone))
    }

    func performCompletion(_ output: ___VARIABLE_moduleName___Output) {
        sendOutput(output)
    }
}

private extension ___VARIABLE_moduleName___Board {
    func registerFlows() {}
}

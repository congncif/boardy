//
//  ComposableMotherboard.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 10/22/20.
//

import Foundation
import UIComposable

public protocol ComposableMotherboardType: MotherboardType {
    /// Kết nối màn hình dùng UIElementAction. Với feed mới, dùng makePlugin(for:id:onActivate:snapshot:).
    func connect(to interface: ComposableInterface)
}

public typealias FlowComposableMotherboard = ComposableMotherboardType & FlowManageable

open class ComposableMotherboard: Motherboard, ComposableMotherboardType {
    private var legacyInterface: ObjectBox?
    var composableInterface: ComposableInterface? { legacyInterface?.unboxed() }

    public func connect(to interface: ComposableInterface) {
        boardyAssertMainThread()
        if legacyInterface == nil { registerLegacyComposition() }
        let box = ObjectBox()
        box.setObject(interface)
        legacyInterface = box
    }

    override func registerDefaultFlows() {
        // Chuyển activation lên parent. Motherboard con chỉ xử lý interaction và completion.
        forwardActionFlow(to: self)
        registerGeneralFlow { [weak self] in
            self?.interactWithBoard(command: $0)
        }
        if legacyInterface != nil { registerLegacyComposition() }
        registerGeneralFlow { [weak self] (action: CompleteAction) in
            self?.removeBoard(withIdentifier: action.identifier)
        }
    }

    private func registerLegacyComposition() {
        registerGeneralFlow { [weak self] (action: UIElementAction) in
            self?.handleUIElementAction(action)
        }
    }

    func handleUIElementAction(_ action: UIElementAction) {
        MainActor.assumeIsolated {
            guard let interface = composableInterface else { return }
            do {
                try interface.applyLegacyAction(action)
            } catch {
                assertionFailure("Không thể cập nhật UIElement: \(error)")
            }
        }
    }
}

import UIComposable

extension ComposableInterface {
    /// Chỉ dành cho màn hình đã gọi connect(to:). Giữ phần tử cũ và quy tắc sắp xếp của host.
    @MainActor
    func applyLegacyAction(_ action: UIElementAction) throws {
        var elements = composedElements
        var identifiers = Set<String>()
        for element in elements where !identifiers.insert(element.identifier).inserted {
            throw UICompositionError.duplicateIdentifier(element.identifier)
        }

        func index(of id: String) throws -> Int {
            guard let index = elements.firstIndex(where: { $0.identifier == id }) else {
                throw UICompositionError.elementNotFound(identifier: id)
            }
            return index
        }

        switch action {
        case let .update(element):
            if let index = elements.firstIndex(where: { $0.identifier == element.identifier }) {
                elements[index] = element
            } else {
                elements.append(element)
            }
        case let .reload(id):
            let i = try index(of: id)
            elements[i] = elements[i].reloaded
        case let .removeContent(id):
            let i = try index(of: id)
            elements[i] = elements[i].contentRemoved
        case let .updateConfiguration(id, configuration):
            let i = try index(of: id)
            elements[i] = elements[i].configurationUpdated(configuration)
        @unknown default:
            assertionFailure("UIElementAction chưa được hỗ trợ")
            return
        }

        if let before = elementSortRule {
            elements.sort { lhs, rhs in
                let ordered = before(lhs, rhs)
                return ordered == before(rhs, lhs) ? lhs.identifier < rhs.identifier : ordered
            }
        }
        try validateComposition(elements: elements)
        composeInterface(elements: elements)
    }
}

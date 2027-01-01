//
//  CombinedFlow.swift
//  Boardy
//
//  Created by NGUYEN CHI CONG on 10/7/21.
//

import Foundation

public protocol OutputSpecifications {
    var outputRoute: OutputRoute { get }

    func validateOutput(_ data: Any?) -> Bool
}

public struct OutputRoute {
    let id: BoardID
    public init(_ id: BoardID) { self.id = id }
}

extension OutputSpecifications {
    var identifier: BoardID { outputRoute.id }
}

public struct GeneralOutputSpecifications: OutputSpecifications {
    public init(identifier: BoardID, validation: ((Any?) -> Bool)? = nil) {
        outputRoute = OutputRoute(identifier)
        self.validation = validation ?? { data in !isSilentData(data) }
    }

    public let outputRoute: OutputRoute
    public let validation: (Any?) -> Bool

    public func validateOutput(_ data: Any?) -> Bool { validation(data) }
}

public struct GuaranteedOutputSpecifications<Value>: OutputSpecifications {
    public init(identifier: BoardID, valueType: Value.Type) {
        outputRoute = OutputRoute(identifier)
        self.valueType = valueType
    }

    public let outputRoute: OutputRoute
    public let valueType: Value.Type

    public func validateOutput(_ data: Any?) -> Bool {
        data is Value
    }
}

public struct PortOutputSpecification<Value> {
    fileprivate let base: GuaranteedOutputSpecifications<Value>
}

public extension BoardPort {
    var outputSpecification: PortOutputSpecification<IO.Output> {
        .init(base: GuaranteedOutputSpecifications(identifier: id, valueType: IO.Output.self))
    }
}

struct OutputKey: Hashable {
    let id: BoardID
    let contract: ObjectIdentifier?

    init(_ id: BoardID) {
        self.id = id
        contract = id.contract.map { ObjectIdentifier($0) }
    }
}

public class OutputCombinedFlow: BoardFlow {
    public enum Strategy {
        /// When the result is fulfilled, output values will be removed and you need to start a new batch request to get the combined value
        case batchOneByOne

        /// The output values will be kept forever in the flow manager, when the values change, a new combined result will be sent out
        case latestForever
    }

    public let identifier: String
    public let specifications: [OutputSpecifications]
    public let strategy: Strategy

    let handler: ([Any]) -> Void

    private let outputValues = Locked<[OutputKey: Any]>([:])

    var matchedIdentifiers: [BoardID] {
        specifications.map { $0.identifier }
    }

    public init(identifier: String = UUID().uuidString,
                matchedIdentifiers: [BoardID],
                strategy: Strategy = .batchOneByOne,
                handler: @escaping ([Any]) -> Void) {
        let specs = matchedIdentifiers.map {
            GeneralOutputSpecifications(identifier: $0)
        }
        self.identifier = identifier
        specifications = specs
        self.handler = handler
        self.strategy = strategy
    }

    public init(identifier: String = UUID().uuidString, specifications: [OutputSpecifications], strategy: Strategy, handler: @escaping ([Any]) -> Void) {
        self.specifications = specifications
        self.handler = handler
        self.strategy = strategy
        self.identifier = identifier
    }

    public func match(with output: BoardOutputModel) -> Bool {
        let matching = specifications.filter { OutputKey($0.identifier) == OutputKey(output.identifier) }
        return !matching.isEmpty && matching.allSatisfy {
            $0.identifier.matches(output) && $0.validateOutput(output.data)
        }
    }

    public func doNext(with output: BoardOutputModel) {
        let result: [Any]? = outputValues.withLock { values in
            values[OutputKey(output.identifier)] = filterValidOutputData(output) as Any

            guard matchedIdentifiers.allSatisfy({
                values[OutputKey($0)] != nil
            }) else {
                return nil
            }

            let completed = matchedIdentifiers.map { values[OutputKey($0)]! }
            if case .batchOneByOne = strategy {
                values.removeAll()
            }
            return completed
        }

        if let result {
            handler(result)
        }
    }

    /// Exclude special data from the output
    func filterValidOutputData(_ output: BoardOutputModel) -> Any? {
        output.data
    }
}

public class OutputCombinedCollectionFlow<Value>: OutputCombinedFlow {
    public init(identifier: String = UUID().uuidString,
                specs: [GuaranteedOutputSpecifications<Value>],
                strategy: Strategy,
                handler: @escaping ([Value]) -> Void) {
        let convertedHandler: ([Any]) -> Void = { values in
            guard let result = values as? [Value] else {
                assertionFailure("🆘 [Flow mismatch data type] \n👉 ➤ \(String(describing: Value.self))")
                return
            }

            handler(result)
        }

        super.init(identifier: identifier, specifications: specs, strategy: strategy, handler: convertedHandler)
    }
}

public class OutputCombined2Flow<V1, V2>: OutputCombinedFlow {
    public init(identifier: String = UUID().uuidString,
                spec1: GuaranteedOutputSpecifications<V1>,
                spec2: GuaranteedOutputSpecifications<V2>,
                strategy: Strategy,
                handler: @escaping (V1, V2) -> Void) {
        let convertedHandler: ([Any]) -> Void = { values in
            guard let v1 = values[0] as? V1 else {
                if !isSilentData(values[0]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec1.identifier)\n👉 ➤ \(spec1.valueType)")
                }
                return
            }

            guard let v2 = values[1] as? V2 else {
                if !isSilentData(values[1]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec2.identifier)\n👉 ➤ \(spec2.valueType)")
                }
                return
            }

            handler(v1, v2)
        }

        super.init(identifier: identifier, specifications: [spec1, spec2], strategy: strategy, handler: convertedHandler)
    }
}

public class OutputCombined3Flow<V1, V2, V3>: OutputCombinedFlow {
    public init(identifier: String = UUID().uuidString,
                spec1: GuaranteedOutputSpecifications<V1>,
                spec2: GuaranteedOutputSpecifications<V2>,
                spec3: GuaranteedOutputSpecifications<V3>,
                strategy: Strategy,
                handler: @escaping (V1, V2, V3) -> Void) {
        let convertedHandler: ([Any]) -> Void = { values in
            guard let v1 = values[0] as? V1 else {
                if !isSilentData(values[0]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec1.identifier)\n👉 ➤ \(spec1.valueType)")
                }
                return
            }

            guard let v2 = values[1] as? V2 else {
                if !isSilentData(values[1]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec2.identifier)\n👉 ➤ \(spec2.valueType)")
                }
                return
            }

            guard let v3 = values[2] as? V3 else {
                if !isSilentData(values[2]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec3.identifier)\n👉 ➤ \(spec3.valueType)")
                }
                return
            }

            handler(v1, v2, v3)
        }

        super.init(identifier: identifier, specifications: [spec1, spec2, spec3], strategy: strategy, handler: convertedHandler)
    }
}

public class OutputCombined4Flow<V1, V2, V3, V4>: OutputCombinedFlow {
    public init(identifier: String = UUID().uuidString,
                spec1: GuaranteedOutputSpecifications<V1>,
                spec2: GuaranteedOutputSpecifications<V2>,
                spec3: GuaranteedOutputSpecifications<V3>,
                spec4: GuaranteedOutputSpecifications<V4>,
                strategy: Strategy,
                handler: @escaping (V1, V2, V3, V4) -> Void) {
        let convertedHandler: ([Any]) -> Void = { values in
            guard let v1 = values[0] as? V1 else {
                if !isSilentData(values[0]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec1.identifier)\n👉 ➤ \(spec1.valueType)")
                }
                return
            }

            guard let v2 = values[1] as? V2 else {
                if !isSilentData(values[1]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec2.identifier)\n👉 ➤ \(spec2.valueType)")
                }
                return
            }

            guard let v3 = values[2] as? V3 else {
                if !isSilentData(values[2]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec3.identifier)\n👉 ➤ \(spec3.valueType)")
                }
                return
            }

            guard let v4 = values[3] as? V4 else {
                if !isSilentData(values[3]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec4.identifier)\n👉 ➤ \(spec4.valueType)")
                }
                return
            }

            handler(v1, v2, v3, v4)
        }

        super.init(identifier: identifier, specifications: [spec1, spec2, spec3, spec4], strategy: strategy, handler: convertedHandler)
    }
}

public class OutputCombined5Flow<V1, V2, V3, V4, V5>: OutputCombinedFlow {
    public init(identifier: String = UUID().uuidString,
                spec1: GuaranteedOutputSpecifications<V1>,
                spec2: GuaranteedOutputSpecifications<V2>,
                spec3: GuaranteedOutputSpecifications<V3>,
                spec4: GuaranteedOutputSpecifications<V4>,
                spec5: GuaranteedOutputSpecifications<V5>,
                strategy: Strategy,
                handler: @escaping (V1, V2, V3, V4, V5) -> Void) {
        let convertedHandler: ([Any]) -> Void = { values in
            guard let v1 = values[0] as? V1 else {
                if !isSilentData(values[0]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec1.identifier)\n👉 ➤ \(spec1.valueType)")
                }
                return
            }

            guard let v2 = values[1] as? V2 else {
                if !isSilentData(values[1]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec2.identifier)\n👉 ➤ \(spec2.valueType)")
                }
                return
            }

            guard let v3 = values[2] as? V3 else {
                if !isSilentData(values[2]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec3.identifier)\n👉 ➤ \(spec3.valueType)")
                }
                return
            }

            guard let v4 = values[3] as? V4 else {
                if !isSilentData(values[3]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec4.identifier)\n👉 ➤ \(spec4.valueType)")
                }
                return
            }

            guard let v5 = values[4] as? V5 else {
                if !isSilentData(values[4]) {
                    assertionFailure("🆘 [Flow mismatch data type] \n🚀 ➤ \(spec5.identifier)\n👉 ➤ \(spec5.valueType)")
                }
                return
            }

            handler(v1, v2, v3, v4, v5)
        }

        super.init(identifier: identifier, specifications: [spec1, spec2, spec3, spec4, spec5], strategy: strategy, handler: convertedHandler)
    }
}

public extension FlowManageable {
    @discardableResult
    func registerCombinedFlow<Output>(_ specs: [GuaranteedOutputSpecifications<Output>],
                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                      nextHandler: @escaping ([Output]) -> Void) -> Self {
        let generalFlow = OutputCombinedCollectionFlow(specs: specs, strategy: strategy, handler: nextHandler)
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, Output>(_ specs: [GuaranteedOutputSpecifications<Output>],
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              target: Target,
                                              action: @escaping (Target, [Output]) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombinedCollectionFlow(specs: specs, strategy: strategy, handler: { [box] output in
            guard let unboxedTarget = box.unboxed(Target.self) else { return }
            action(unboxedTarget, output)
        })
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                      _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                      nextHandler: @escaping (O1, O2) -> Void) -> Self {
        let generalFlow = OutputCombined2Flow(spec1: outputSpecifications1, spec2: outputSpecifications2, strategy: strategy, handler: nextHandler)
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                              _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              target: Target,
                                              action: @escaping (Target, O1, O2) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined2Flow(spec1: outputSpecifications1, spec2: outputSpecifications2, strategy: strategy, handler: { [box] v1, v2 in
            guard let unboxedTarget = box.unboxed(Target.self) else { return }
            action(unboxedTarget, v1, v2)
        })
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                          _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                          _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                          strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                          nextHandler: @escaping (O1, O2, O3) -> Void) -> Self {
        let generalFlow = OutputCombined3Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              strategy: strategy,
                                              handler: nextHandler)
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                                  _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                                  _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                                  strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                  target: Target,
                                                  action: @escaping (Target, O1, O2, O3) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined3Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3)
                                              })
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3, O4>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                              _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                              _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                              _ outputSpecifications4: GuaranteedOutputSpecifications<O4>,
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              nextHandler: @escaping (O1, O2, O3, O4) -> Void) -> Self {
        let generalFlow = OutputCombined4Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              spec4: outputSpecifications4,
                                              strategy: strategy,
                                              handler: nextHandler)
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3, O4>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                                      _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                                      _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                                      _ outputSpecifications4: GuaranteedOutputSpecifications<O4>,
                                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                      target: Target,
                                                      action: @escaping (Target, O1, O2, O3, O4) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined4Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              spec4: outputSpecifications4,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3, v4 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3, v4)
                                              })
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3, O4, O5>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                                  _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                                  _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                                  _ outputSpecifications4: GuaranteedOutputSpecifications<O4>,
                                                  _ outputSpecifications5: GuaranteedOutputSpecifications<O5>,
                                                  strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                  nextHandler: @escaping (O1, O2, O3, O4, O5) -> Void) -> Self {
        let generalFlow = OutputCombined5Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              spec4: outputSpecifications4,
                                              spec5: outputSpecifications5,
                                              strategy: strategy,
                                              handler: nextHandler)
        registerFlow(generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3, O4, O5>(_ outputSpecifications1: GuaranteedOutputSpecifications<O1>,
                                                          _ outputSpecifications2: GuaranteedOutputSpecifications<O2>,
                                                          _ outputSpecifications3: GuaranteedOutputSpecifications<O3>,
                                                          _ outputSpecifications4: GuaranteedOutputSpecifications<O4>,
                                                          _ outputSpecifications5: GuaranteedOutputSpecifications<O5>,
                                                          strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                          target: Target,
                                                          action: @escaping (Target, O1, O2, O3, O4, O5) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined5Flow(spec1: outputSpecifications1,
                                              spec2: outputSpecifications2,
                                              spec3: outputSpecifications3,
                                              spec4: outputSpecifications4,
                                              spec5: outputSpecifications5,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3, v4, v5 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3, v4, v5)
                                              })
        registerFlow(generalFlow)
        return self
    }
}

public extension FlowManageable {
    @discardableResult
    func registerCombinedFlow<Output>(_ specs: [PortOutputSpecification<Output>],
                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                      nextHandler: @escaping ([Output]) -> Void) -> Self {
        let generalFlow = OutputCombinedCollectionFlow(specs: specs.map(\.base), strategy: strategy, handler: nextHandler)
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, Output>(_ specs: [PortOutputSpecification<Output>],
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              target: Target,
                                              action: @escaping (Target, [Output]) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombinedCollectionFlow(specs: specs.map(\.base), strategy: strategy, handler: { [box] output in
            guard let unboxedTarget = box.unboxed(Target.self) else { return }
            action(unboxedTarget, output)
        })
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                      _ outputSpecifications2: PortOutputSpecification<O2>,
                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                      nextHandler: @escaping (O1, O2) -> Void) -> Self {
        let generalFlow = OutputCombined2Flow(spec1: outputSpecifications1.base, spec2: outputSpecifications2.base, strategy: strategy, handler: nextHandler)
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                              _ outputSpecifications2: PortOutputSpecification<O2>,
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              target: Target,
                                              action: @escaping (Target, O1, O2) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined2Flow(spec1: outputSpecifications1.base, spec2: outputSpecifications2.base, strategy: strategy, handler: { [box] v1, v2 in
            guard let unboxedTarget = box.unboxed(Target.self) else { return }
            action(unboxedTarget, v1, v2)
        })
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                          _ outputSpecifications2: PortOutputSpecification<O2>,
                                          _ outputSpecifications3: PortOutputSpecification<O3>,
                                          strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                          nextHandler: @escaping (O1, O2, O3) -> Void) -> Self {
        let generalFlow = OutputCombined3Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              strategy: strategy,
                                              handler: nextHandler)
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                                  _ outputSpecifications2: PortOutputSpecification<O2>,
                                                  _ outputSpecifications3: PortOutputSpecification<O3>,
                                                  strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                  target: Target,
                                                  action: @escaping (Target, O1, O2, O3) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined3Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3)
                                              })
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3, O4>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                              _ outputSpecifications2: PortOutputSpecification<O2>,
                                              _ outputSpecifications3: PortOutputSpecification<O3>,
                                              _ outputSpecifications4: PortOutputSpecification<O4>,
                                              strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                              nextHandler: @escaping (O1, O2, O3, O4) -> Void) -> Self {
        let generalFlow = OutputCombined4Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              spec4: outputSpecifications4.base,
                                              strategy: strategy,
                                              handler: nextHandler)
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3, O4>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                                      _ outputSpecifications2: PortOutputSpecification<O2>,
                                                      _ outputSpecifications3: PortOutputSpecification<O3>,
                                                      _ outputSpecifications4: PortOutputSpecification<O4>,
                                                      strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                      target: Target,
                                                      action: @escaping (Target, O1, O2, O3, O4) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined4Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              spec4: outputSpecifications4.base,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3, v4 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3, v4)
                                              })
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<O1, O2, O3, O4, O5>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                                  _ outputSpecifications2: PortOutputSpecification<O2>,
                                                  _ outputSpecifications3: PortOutputSpecification<O3>,
                                                  _ outputSpecifications4: PortOutputSpecification<O4>,
                                                  _ outputSpecifications5: PortOutputSpecification<O5>,
                                                  strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                  nextHandler: @escaping (O1, O2, O3, O4, O5) -> Void) -> Self {
        let generalFlow = OutputCombined5Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              spec4: outputSpecifications4.base,
                                              spec5: outputSpecifications5.base,
                                              strategy: strategy,
                                              handler: nextHandler)
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }

    @discardableResult
    func registerCombinedFlow<Target, O1, O2, O3, O4, O5>(_ outputSpecifications1: PortOutputSpecification<O1>,
                                                          _ outputSpecifications2: PortOutputSpecification<O2>,
                                                          _ outputSpecifications3: PortOutputSpecification<O3>,
                                                          _ outputSpecifications4: PortOutputSpecification<O4>,
                                                          _ outputSpecifications5: PortOutputSpecification<O5>,
                                                          strategy: OutputCombinedFlow.Strategy = .batchOneByOne,
                                                          target: Target,
                                                          action: @escaping (Target, O1, O2, O3, O4, O5) -> Void) -> Self {
        let box = ObjectBox()
        box.setObject(target)

        let generalFlow = OutputCombined5Flow(spec1: outputSpecifications1.base,
                                              spec2: outputSpecifications2.base,
                                              spec3: outputSpecifications3.base,
                                              spec4: outputSpecifications4.base,
                                              spec5: outputSpecifications5.base,
                                              strategy: strategy,
                                              handler: { [box] v1, v2, v3, v4, v5 in
                                                  guard let unboxedTarget = box.unboxed(Target.self) else { return }
                                                  action(unboxedTarget, v1, v2, v3, v4, v5)
                                              })
        portFlows.add(owner: self, flow: generalFlow)
        return self
    }
}

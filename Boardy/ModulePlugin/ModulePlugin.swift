//
//  ModulePlugin.swift
//  DadFoundation
//
//  Created by FOLY on 5/22/21.
//

import Foundation

public extension MainOptions.Key {
    static let environment = MainOptions.Key(rawValue: "environment")
}

/// Mỗi kiểu khóa xác định một tùy chọn khởi động và kiểu giá trị của nó.
public protocol MainOptionKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public struct MainOptions {
    public struct Key: RawRepresentable, Hashable {
        public typealias RawValue = String

        public let rawValue: RawValue

        public init(rawValue: RawValue) {
            self.rawValue = rawValue
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(rawValue)
        }
    }

    private protocol StoredValue {}

    private struct TypedValue<K: MainOptionKey>: StoredValue {
        let value: K.Value
    }

    private var typedValues: [ObjectIdentifier: any StoredValue] = [:]
    private var values: [Key: Any]

    public init(_ values: [Key: Any] = [:]) {
        self.values = values
    }

    public static let `default` = MainOptions()

    /// Trả về bản sao có giá trị mới cho khóa K. Giá trị Optional nil vẫn được lưu.
    public func with<K: MainOptionKey>(_: K.Type, _ value: K.Value) -> Self {
        var result = self
        result.typedValues[ObjectIdentifier(K.self)] = TypedValue<K>(value: value)
        return result
    }

    /// Chỉ dùng giá trị mặc định khi chưa có giá trị cho khóa K.
    public subscript<K: MainOptionKey>(_: K.Type) -> K.Value {
        guard let stored = typedValues[ObjectIdentifier(K.self)] else { return K.defaultValue }
        guard let typed = stored as? TypedValue<K> else {
            preconditionFailure("Invalid stored value for \(K.self)")
        }
        return typed.value
    }

    public subscript<Value>(key: Key) -> Value? {
        self[key] as? Value
    }

    public subscript(key: Key) -> Any? {
        get {
            values[key]
        }

        set {
            values[key] = newValue
        }
    }

    public func set(_ value: Any?, forKey key: Key) -> Self {
        var result = self
        result[key] = value
        return result
    }
}

public protocol MainOption {
    static var defaultValue: Self { get }
    static var key: MainOptions.Key { get }
}

public extension MainOption {
    static var key: MainOptions.Key {
        .init(rawValue: String(describing: Self.self))
    }
}

public extension MainOptions {
    func value<Value: MainOption>(of type: Value.Type = Value.self) -> Value {
        self[type.key] ?? Value.defaultValue
    }

    func with<Value: MainOption>(_ value: Value) -> Self {
        set(value, forKey: Value.key)
    }
}

public protocol SharedValueComponent {
    var options: MainOptions { get }
}

public protocol MainComponent: SharedValueComponent {
    var producer: BoardDynamicProducer { get }
}

public protocol ModulePlugin: ModulePluginConvertible {
    var identifier: BoardID { get }

    func apply(for main: MainComponent)
}

public protocol ModulePluginConvertible {
    var modulePlugins: [ModulePlugin] { get }
}

public extension ModulePlugin {
    var modulePlugins: [ModulePlugin] { [self] }
}

public protocol ModuleBuilderPlugin: ModulePlugin {
    @BoardRegistrationBuilder
    func internalContinuousRegistrations(sharedComponent: any SharedValueComponent, producer: any ActivatableBoardProducer) -> [BoardRegistration]

    func build(with identifier: BoardID, sharedComponent: any SharedValueComponent, internalContinuousProducer: any ActivatableBoardProducer) -> ActivatableBoard

    func pluginDidLoad(with sharedComponent: any SharedValueComponent)
}

public extension ModuleBuilderPlugin {
    func apply(for main: any MainComponent) {
        let mainProducer = main.producer

        let continuousProducer = BoardProducer(externalProducer: mainProducer, registrations: [])
        let registrations = internalContinuousRegistrations(sharedComponent: main, producer: BoardDynamicProducerBox(producer: continuousProducer))
        for registration in registrations {
            continuousProducer.add(registration: registration)
        }

        let plugin = self

        let componentBox = ObjectBox()
        componentBox.setObject(main)

        if let typed = plugin as? TypedModuleBuilderPlugin {
            guard mainProducer.register(typed.registration(componentBox, continuousProducer)) else { return }
        } else {
            mainProducer.registerBoard(identifier) { [plugin, componentBox, continuousProducer] identifier in
                guard let shared = componentBox.unboxed(SharedValueComponent.self) else {
                    preconditionFailure("Missing plugin component")
                }
                return plugin.build(with: identifier, sharedComponent: shared, internalContinuousProducer: continuousProducer)
            }
        }

        pluginDidLoad(with: main)
    }

    func pluginDidLoad(with _: any SharedValueComponent) {}
}

/// Gắn một service với port và factory cụ thể trước khi xóa kiểu.
/// Dùng lại `ModuleBuilderPlugin.apply(for:)` để giữ producer nội bộ và khởi tạo board khi cần.
public struct TypedModuleBuilderPlugin: ModuleBuilderPlugin {
    public let identifier: BoardID
    private let registrations: (any SharedValueComponent, any ActivatableBoardProducer) -> [BoardRegistration]
    private let didLoad: (any SharedValueComponent) -> Void
    private let factory: (BoardID, any SharedValueComponent, any ActivatableBoardProducer) -> any ActivatableBoard

    fileprivate let registration: (ObjectBox, any ActivatableBoardProducer) -> BoardRegistration

    public init<IO, B: TypedBoard>(
        port: BoardPort<IO>,
        @BoardRegistrationBuilder registrations: @escaping (any SharedValueComponent, any ActivatableBoardProducer) -> [BoardRegistration] = { _, _ in [] },
        didLoad: @escaping (any SharedValueComponent) -> Void = { _ in },
        factory: @escaping (BoardID, any SharedValueComponent, any ActivatableBoardProducer) -> B
    ) where B.IO == IO {
        identifier = port.id
        registration = { box, local in
            BoardRegistration(port: port) { id in
                guard let shared = box.unboxed(SharedValueComponent.self) else {
                    preconditionFailure("Missing plugin component")
                }
                return factory(id, shared, local)
            }
        }
        self.registrations = registrations
        self.didLoad = didLoad
        self.factory = { id, shared, local in
            precondition(id == port.id && id.accepts(port.id), "Use typed registration for aliases")
            return port.makeBoard { factory($0, shared, local) }
        }
    }

    public func internalContinuousRegistrations(sharedComponent: any SharedValueComponent,
                                                producer: any ActivatableBoardProducer) -> [BoardRegistration] {
        registrations(sharedComponent, producer)
    }

    public func build(with identifier: BoardID, sharedComponent: any SharedValueComponent,
                      internalContinuousProducer: any ActivatableBoardProducer) -> any ActivatableBoard {
        factory(identifier, sharedComponent, internalContinuousProducer)
    }

    public func pluginDidLoad(with sharedComponent: any SharedValueComponent) {
        didLoad(sharedComponent)
    }
}

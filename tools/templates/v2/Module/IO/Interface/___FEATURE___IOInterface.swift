@_spi(BoardPortDeclaration) import Boardy

extension BoardID {
    static let pub___FEATURE___: BoardID = "pub.mod.___FEATURE___.default"
}

public extension BoardPort where IO == ___FEATURE___IO {
    static var ___PORT___: BoardPort<___FEATURE___IO> { .init(.pub___FEATURE___) }
}

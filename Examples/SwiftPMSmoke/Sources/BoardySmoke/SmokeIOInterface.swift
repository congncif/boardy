@_spi(BoardPortDeclaration) import Boardy

extension BoardPort where IO == SmokeIO {
    static var smoke: BoardPort<SmokeIO> { .init("swiftpm-smoke-service") }
}

# Detecting calls that bypass a port

Run `python3 -B tools/port_lint.py` from the Boardy root with Git, Python 3 and SwiftLint on PATH. The rule was tested with SwiftLint 0.65.1. It needs no changes to application configuration. A clean standalone run prints nothing.

[Gate 5](../../tools/check_ports.py) fails on BoardPort SwiftLint warnings and source check errors. Direct raw calls in Example/Sources and Example/submodules fail even with string or variable IDs. Outside tests, the declaration SPI belongs only in an IOInterface file declaring a port. BoardyLegacy imports are limited to unmigrated IOInterface adapters. The gate rejects BoardyBridge SPI, legacy SPI and testable imports, including imports with multiple attributes. It also detects certain erased static port declarations.

Gate 4 checks the seven example service declarations by module and the typed call sites in XCTest and the SwiftPM smoke client.

G5 quét toàn bộ file Swift thuộc phạm vi kiểm tra, kể cả mã đã commit trên checkout sạch. G5 bỏ qua chuỗi và comment trước khi tìm cast Input/Output.

When SwiftLint is missing the gate warns and skips SwiftLint and its regression suite. Mandatory cast and import checks still run.

## Authentication example

The scanner looks for old patterns such as `main.activation(.pubLogin)`, `main.matchedFlow(BoardID.pubLogin)` and `main.interaction(.pubLogin)`. The ID is now internal. A client importing Authentication can use the public port.

```swift
main.io(.login).flow.handle { user in print(user.username) }
main.io(.login).activation.activate()

// Alternative activation through the migrated ServiceMap accessor
// main.serviceMap.modAuthentication.ioLogin.activation.activate()
```

The rule also covers `ioDestination`, `activateBoard(identifier:)`, `registerBoard`, `BoardRegistration`, `->>`, explicit `Any.self` or `Any?.self` and selectors that reselect a type with `with:`. Prefer typed registration. Supported legacy selectors live in [BoardyLegacy](../migrations/2.0.md).

## Limits

[port_lint.py](../../tools/port_lint.py) recognizes declarations such as `static var login: BoardPort<…> { .init(.pubLogin) }`, static constants and qualified IDs. It checks nominal IO aliases for erased types, including Optional wrappers and extension conformances and flags obsolete hooks on typed boards. It generates temporary rules for tracked and untracked Swift files, excluding ignored files and templates.

Target visibility is inferred from the repository layout and imports. Syntax alone cannot resolve receiver types, variable aliases, dynamic IDs, re-exports or every Xcode configuration. Retain compiler checks and runtime tests. Run `python3 -B tools/test_port_lint.py` to exercise positive and negative cases.

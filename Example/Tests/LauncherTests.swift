@_spi(BoardPortDeclaration) import Boardy
import XCTest

private enum LinkIO: BoardIO {
    typealias Input = String
    typealias Output = String
}

private let link = BoardPort<LinkIO>("link")

private final class LinkBoard: Board, TypedBoard {
    typealias IO = LinkIO
    func activate(with input: String) { sendOutput(input) }
}

private final class LinkOpener: GuaranteedURLOpenerPlugin {
    let scheme: String
    init(scheme: String) {
        self.scheme = scheme
    }

    var name: String {
        scheme + "-plugin"
    }

    func willOpen(url: URL) -> URLOpeningOption<String> {
        if let host = url.host, url.scheme == scheme {
            return .yes(host)
        } else {
            return .no
        }
    }

    func mainboard(_ mainboard: FlowMotherboard, openWith parameter: String) {
        mainboard.io(link).activation.activate(with: parameter)
    }
}

final class LauncherTests: XCTestCase {
    private var receivedHosts = [String]()
    private var blockInvocations = 0

    private lazy var launcher: PluginLauncher = {
        PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: link) { id, _, _ in LinkBoard(identifier: id) })
            .instantiate { main in
                main.io(link).flow.addTarget(self) { target, host in target.receivedHosts.append(host) }
            }
            .installURLOpenerPlugin(name: "block", condition: { url -> URLOpeningOption<String> in
                guard url.scheme == "single", let host = url.host else { return .no }
                return .yes(host)
            }, handler: { main, host in
                main.io(link).activation.activate(with: host)
            })
            .install(urlOpenerPluginsBuilder: {
                LinkOpener(scheme: "feature")
                LinkOpener(scheme: "shared")
            })
            .installURLOpenerPlugin(name: "shared-block", condition: { $0.scheme == "shared" },
                                    handler: { [weak self] _ in self?.blockInvocations += 1 })
    }()

    func testRepeatedLaunchActivatesEntryWithoutAddingFlowHandlers() {
        let context = NSObject()
        for host in ["orders", "profile", "orders"] {
            launcher.launch(in: context) { main in
                main.io(link).activation.activate(with: host)
            }
        }
        XCTAssertEqual(receivedHosts, ["orders", "profile", "orders"])
    }

    func testBlockOpenerPassesTheParsedHostToThePort() {
        XCTAssertEqual(launcher.open(link: "single://orders"), ["block"])
        XCTAssertEqual(receivedHosts, ["orders"])
    }

    func testPluginPassesTheParsedHostToThePort() {
        XCTAssertEqual(launcher.open(link: "feature://profile"), ["feature-plugin"])
        XCTAssertEqual(receivedHosts, ["profile"])
    }

    func testUnrecognizedSchemeDoesNotActivateAnyService() {
        XCTAssertTrue(launcher.open(link: "unknown://profile").isEmpty)
        XCTAssertTrue(receivedHosts.isEmpty)
        XCTAssertEqual(blockInvocations, 0)
    }

    func testDefaultSelectionCallsEveryMatchingHandlerOnce() {
        XCTAssertEqual(launcher.open(link: "shared://orders"), ["shared-plugin", "shared-block"])
        XCTAssertEqual(receivedHosts, ["orders"])
        XCTAssertEqual(blockInvocations, 1)
    }

    func testCustomSelectionReturnsAllMatchesButExecutesOnlyTheSelection() {
        launcher.setURLOpenerSelectionHandler { _, _, candidates, select in
            select(Array(candidates.suffix(1)))
        }
        XCTAssertEqual(launcher.open(link: "shared://orders"), ["shared-plugin", "shared-block"])
        XCTAssertTrue(receivedHosts.isEmpty)
        XCTAssertEqual(blockInvocations, 1)
    }

    func testPathParametersOverrideQueryValuesAndForwardToThePort() {
        var parameters = [String: String]()
        launcher.installURLOpenerPlugin(name: "order", matchingPath: "orders/{id}") { main, values in
            parameters = values
            if let id = values["id"] {
                main.io(link).activation.activate(with: id)
            }
        }

        XCTAssertTrue(launcher.open(link: "demo://shop/orders").isEmpty)
        XCTAssertTrue(launcher.open(link: "demo://shop/invoices/17").isEmpty)
        XCTAssertEqual(launcher.open(link: "demo://shop/orders/17?id=9&name=Alex%20Lee"), ["order"])
        XCTAssertEqual(parameters, ["id": "17", "name": "Alex Lee"])
        XCTAssertEqual(receivedHosts, ["17"])
    }

    func testDeniedLinksDoNotRunTheOpenerOrTheMissingRouteHandler() {
        var denied = [String]()
        var missing = [String]()
        launcher.setURLOpeningValidator { $0.host == "denied" ? .denied : .accepted }
        launcher.setURLDeniedHandler { _, url in denied.append(url.absoluteString) }
        launcher.setURLNotFoundHandler { _, url in missing.append(url.absoluteString) }

        XCTAssertTrue(launcher.open(link: "single://denied").isEmpty)
        XCTAssertTrue(launcher.open(link: "unknown://page").isEmpty)
        XCTAssertEqual(denied, ["single://denied"])
        XCTAssertEqual(missing, ["unknown://page"])
        XCTAssertTrue(receivedHosts.isEmpty)
    }

    func testExemptGatewayAllowsActivation() {
        assertActivationAllowed(by: .exempt)
    }

    func testLegacyExemptionSpellingStillAllowsActivation() {
        assertActivationAllowed(by: .​exempt)
    }

    private func assertActivationAllowed(by exemption: GatewayBarrierRegistration,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let launcher = PluginLauncher.with(options: .default)
            .install(plugin: TypedModuleBuilderPlugin(port: link) { id, _, _ in LinkBoard(identifier: id) })
            .install(gatewayBarrier: exemption)
            .instantiate()
        launcher.activateNow { main in
            main.io(link).flow.addTarget(self) { target, host in target.receivedHosts.append(host) }
            main.io(link).activation.activate(with: "allowed")
        }
        XCTAssertEqual(receivedHosts, ["allowed"], file: file, line: line)
    }
}

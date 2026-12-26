import Boardy
import BoardyLegacy
import XCTest

private final class CommandRecorder: Board, LegacyInteractableBoard {
    private(set) var commands = [String]()

    func activate(withOption _: Any?) {}
    func interact(command: Any?) {
        if let text = command as? String { commands.append(text) }
    }
}

final class InteractableTests: XCTestCase {
    func testLegacyMotherboardAndSiblingAddressOnlyTheIntendedRecipient() {
        let receiver = CommandRecorder(identifier: "receiver")
        let sibling = CommandRecorder(identifier: "sibling")
        let main = Motherboard(boards: [receiver, sibling])

        main.interaction(receiver.identifier, with: String.self).send(command: "from parent")
        sibling.interaction(receiver.identifier, with: String.self).send(command: "from sibling")

        XCTAssertEqual(receiver.commands, ["from parent", "from sibling"])
        XCTAssertTrue(sibling.commands.isEmpty)
    }
}

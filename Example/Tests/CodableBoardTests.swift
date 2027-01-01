@testable import Boardy
import BoardyLegacy
import XCTest

private struct TestData: Codable, Equatable {
    let strValue: String
    let intValue: Int
}

private final class EncodingBoard: Board, GuaranteedBoard, GuaranteedOutputSendingBoard {
    func activate(withGuaranteedInput input: TestData) {
        sendEncodedOutput(input)
    }

    typealias OutputType = TestData
    typealias InputType = TestData
}

final class CodableBoardTests: XCTestCase {
    func testEncodedOutputRoundTripsThroughTheNextBoard() throws {
        let senderBoard = EncodingBoard(identifier: "sender")
        let receiverBoard = EncodingBoard(identifier: "receiver")
        let mainboard = Motherboard(boards: [senderBoard, receiverBoard])

        mainboard.registerFlowSteps("sender" ->> "receiver")

        var data: Data?
        mainboard.registerGuaranteedFlow(matchedIdentifiers: "receiver", target: self) { _, output in
            data = output
        }

        senderBoard.activate(withGuaranteedInput: TestData(strValue: "String", intValue: 100))

        let encoded = try XCTUnwrap(data)
        let output = try JSONDecoder().decode(TestData.self, from: encoded)
        XCTAssertEqual(output, TestData(strValue: "String", intValue: 100))
    }

    func testDictionaryInputDecodesBeforeActivation() throws {
        let receiverBoard = EncodingBoard(identifier: "receiver")
        let mainboard = Motherboard(boards: [receiverBoard])

        var data: Data?
        mainboard.registerGuaranteedFlow(matchedIdentifiers: "receiver", target: self) { _, output in
            data = output
        }

        mainboard.activateBoard(identifier: "receiver", withOption: [
            "strValue": "String",
            "intValue": 100,
        ])

        let encoded = try XCTUnwrap(data)
        let output = try JSONDecoder().decode(TestData.self, from: encoded)
        XCTAssertEqual(output, TestData(strValue: "String", intValue: 100))
    }
}

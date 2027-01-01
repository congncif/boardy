@testable import Boardy
import XCTest

private final class Owner: AttachableObject {}
private final class Attachment: AttachableObject {}
private final class OtherAttachment: AttachableObject {}

private final class ConcurrentMainObject: AttachableObject, @unchecked Sendable {}

private final class ConcurrentAttachedObject: AttachableObject, @unchecked Sendable {}

final class AttachableTests: XCTestCase {
    override func tearDown() {
        AttachableStaticStorage.removeAll()
        super.tearDown()
    }

    func testOwnerRetainsAnAttachmentUntilItIsDetached() throws {
        let owner = Owner()
        weak var reference: Attachment?
        autoreleasepool {
            let item = Attachment()
            reference = item
            owner.attachObject(item)
            XCTAssertTrue(owner.firstAttachedObject(Attachment.self) === item)
            XCTAssertTrue(owner.lastAttachedObject(Attachment.self) === item)
        }
        try autoreleasepool {
            owner.detachObject(try XCTUnwrap(reference))
        }
        XCTAssertNil(reference)
        XCTAssertTrue(owner.attachedObjects().isEmpty)
    }

    func testAttachingFromTheChildMakesItVisibleOnlyToItsOwner() {
        let owner = Owner()
        let other = Owner()
        let item = Attachment()
        item.attach(to: owner)
        XCTAssertTrue(owner.firstAttachedObject(Attachment.self) === item)
        XCTAssertTrue(other.attachedObjects().isEmpty)
    }

    func testDetachingByTypePreservesOtherAttachments() {
        let owner = Owner()
        let retained = OtherAttachment()
        owner.attachObject(Attachment())
        owner.attachObject(retained)
        owner.attachObject(Attachment())
        XCTAssertEqual(owner.attachedObjects(Attachment.self).count, 2)
        owner.detachObjects(Attachment.self)
        XCTAssertEqual(owner.attachedObjects().count, 1)
        XCTAssertTrue(owner.firstAttachedObject(OtherAttachment.self) === retained)
        owner.detachAllObjects()
        XCTAssertTrue(owner.attachedObjects().isEmpty)
    }

    func testConcurrentAttachPreservesEveryObject() {
        let mainObject = ConcurrentMainObject()
        let objects = (0 ..< 100).map { _ in ConcurrentAttachedObject() }

        DispatchQueue.concurrentPerform(iterations: objects.count) { index in
            mainObject.attachObject(objects[index])
        }

        XCTAssertEqual(mainObject.attachedObjects(ConcurrentAttachedObject.self).count, objects.count)
    }

    func testRemoveAllClearsLockedStorage() {
        let mainObject = Owner()
        mainObject.attachObject(Attachment())
        XCTAssertFalse(mainObject.attachedObjects().isEmpty)

        AttachableStaticStorage.removeAll()

        XCTAssertTrue(mainObject.attachedObjects().isEmpty)
    }
}

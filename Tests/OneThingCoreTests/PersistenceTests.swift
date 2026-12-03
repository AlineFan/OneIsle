import XCTest
@testable import OneThingCore

final class PersistenceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testAbsentFileLoadsEmptyDataWithoutCreatingAFile() throws {
        let file = directory.appendingPathComponent("not-created/data.json")
        let persistence = try PersistenceManager(fileURL: file)

        XCTAssertEqual(try persistence.load(), StoredData())
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testJSONRoundTripPreservesCompleteTasksAndHistory() throws {
        let file = directory.appendingPathComponent("nested/session/data.json")
        let pending = [
            FocusTask(title: "设计猫咪飞碟 🐈\n第二版", plannedSeconds: 1500),
            FocusTask(title: "Review résumé / 更新记录", plannedSeconds: 7200)
        ]
        let archivedTask = FocusTask(title: "完成 SwiftUI 界面", plannedSeconds: 1500)
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000.25)
        let overtimeRecord = FocusRecord(
            id: UUID(), task: archivedTask, startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(1800.5),
            focusedSeconds: 1800.5, overtimeSeconds: 300.5,
            tags: [.focused, .completed],
            notes: "完成「第一阶段」🐈\nNext: review \"UI\" and C:\\notes\n末行"
        )
        let interruptedRecord = FocusRecord(
            id: UUID(), task: FocusTask(title: "读取资料", plannedSeconds: 3600),
            startedAt: startedAt.addingTimeInterval(-900), endedAt: startedAt.addingTimeInterval(-300),
            focusedSeconds: 600, overtimeSeconds: 0, tags: [], notes: ""
        )
        let original = StoredData(tasks: pending, history: [overtimeRecord, interruptedRecord])
        try PersistenceManager(fileURL: file).save(original)

        let reopened = try PersistenceManager(fileURL: file)
        XCTAssertEqual(try reopened.load(), original)
    }

    func testCorruptedFilesThrowWithoutChangingTheirBytes() throws {
        let file = directory.appendingPathComponent("data.json")
        let persistence = try PersistenceManager(fileURL: file)
        let duplicated = FocusTask(title: "重复标识", plannedSeconds: 60)
        let corruptFiles = [
            Data("{\"tasks\":".utf8) + Data([0xFF]),
            Data("{\"tasks\":[]}".utf8),
            try JSONEncoder().encode(StoredData(tasks: [duplicated, duplicated]))
        ]

        for (index, bytes) in corruptFiles.enumerated() {
            try bytes.write(to: file)
            XCTAssertThrowsError(try persistence.load(), "Corrupt fixture \(index) must not silently reset")
            XCTAssertEqual(try Data(contentsOf: file), bytes, "Corrupt fixture \(index) must remain recoverable")
        }
    }
}

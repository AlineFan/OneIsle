import XCTest
@testable import OneThingCore

final class FocusStoreTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    @MainActor
    func testInitialIdleQueueAddRemoveAndRelaunch() throws {
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, automaticallyTick: false)
        XCTAssertEqual(store.appState, .idle)
        XCTAssertNil(store.activeTask)
        XCTAssertTrue(store.tasks.isEmpty)
        XCTAssertTrue(store.history.isEmpty)
        XCTAssertEqual(store.timerText, "00:00:00")
        XCTAssertFalse(store.isExpanded)

        try store.addTask(title: "  整理路线 🚀 \n", plannedSeconds: 90)
        try store.addTask(title: "复盘", plannedSeconds: 150)
        try store.addTask(title: "读报告", plannedSeconds: 180)
        let added = store.tasks
        XCTAssertEqual(added.map(\.title), ["整理路线 🚀", "复盘", "读报告"])
        XCTAssertEqual(added.map(\.plannedSeconds), [90, 150, 180])
        XCTAssertEqual(try persistence.load().tasks, added)

        try store.removeTask(id: added[1].id)
        let expected = [added[0], added[2]]
        XCTAssertEqual(store.tasks, expected)
        let relaunched = try FocusStore(persistence: persistence, automaticallyTick: false)
        XCTAssertEqual(relaunched.tasks, expected)
        XCTAssertEqual(relaunched.appState, .idle)
        XCTAssertNil(relaunched.activeTask)
        XCTAssertTrue(relaunched.history.isEmpty)
    }

    @MainActor
    func testLifecycleAndSingleTaskLock() throws {
        var date = Date(timeIntervalSince1970: 1_000)
        var reminders = 0
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, now: { date }, playReminder: { reminders += 1 }, automaticallyTick: false)
        try store.addTask(title: "第一件事", plannedSeconds: 60)
        try store.addTask(title: "第二件事", plannedSeconds: 60)
        let first = store.tasks[0].id
        let second = store.tasks[1].id
        XCTAssertTrue(store.startTask(id: first))
        XCTAssertFalse(store.startTask(id: second))
        date += 20
        store.pause()
        XCTAssertEqual(store.elapsedSeconds, 20)
        XCTAssertFalse(store.startTask(id: second))
        date += 100
        store.resume()
        date += 45
        store.refresh()
        XCTAssertEqual(store.appState, .timeUp)
        XCTAssertEqual(store.elapsedSeconds, 60)
        XCTAssertEqual(reminders, 1)
        XCTAssertTrue(store.isExpanded)
        XCTAssertFalse(store.startTask(id: second))
        date += 100
        store.refresh()
        XCTAssertEqual(reminders, 1)
        store.continueOvertime()
        date += 12
        store.pause()
        XCTAssertEqual(store.timerText, "+00:00:12")
        date += 100
        store.resume()
        date += 3
        XCTAssertFalse(store.startTask(id: second))
        store.interruptForFeedback()
        XCTAssertEqual(store.elapsedSeconds, 75)
        XCTAssertEqual(store.overtimeSeconds, 15)
        XCTAssertFalse(store.startTask(id: second))
        date += 100
        try store.archive(tags: [.focused, .completed], notes: "完成了")
        XCTAssertEqual(store.appState, .idle)
        XCTAssertNil(store.activeTask)
        let saved = try persistence.load()
        XCTAssertEqual(saved.tasks.map(\.id), [second])
        XCTAssertEqual(saved.history.first?.focusedSeconds, 75)
        XCTAssertEqual(saved.history.first?.overtimeSeconds, 15)
        XCTAssertEqual(saved.history.first?.notes, "完成了")
        XCTAssertTrue(store.startTask(id: second))
    }

    @MainActor
    func testSleepAbandonAndRelaunch() throws {
        var date = Date(timeIntervalSince1970: 1_000)
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, now: { date }, automaticallyTick: false)
        try store.addTask(title: "任务", plannedSeconds: 60)
        let id = store.tasks[0].id
        store.startTask(id: id)
        date += 10
        store.systemWillSleep()
        date += 3_600
        store.systemDidWake()
        date += 5
        store.refresh()
        XCTAssertEqual(store.elapsedSeconds, 15)
        let relaunched = try FocusStore(persistence: persistence, automaticallyTick: false)
        XCTAssertEqual(relaunched.tasks.first?.id, id)
        XCTAssertEqual(relaunched.appState, .idle)
        try store.abandon()
        XCTAssertEqual(store.tasks.first?.id, id)
        XCTAssertEqual(store.elapsedSeconds, 0)
        XCTAssertTrue(store.history.isEmpty)
        XCTAssertEqual(try persistence.load().tasks.first?.id, id)
    }

    @MainActor
    func testReplacementReturnsActiveTaskToQueueAndResetsSession() throws {
        for state in [FocusAppState.focusing, .paused, .overtime] {
            var date = Date(timeIntervalSince1970: 1_000)
            let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("\(state).json"))
            let store = try FocusStore(persistence: persistence, now: { date }, playReminder: {}, automaticallyTick: false)
            try store.addTask(title: "当前任务", plannedSeconds: 60)
            try store.addTask(title: "保留任务", plannedSeconds: 60)
            try store.addTask(title: "替换任务", plannedSeconds: 90)
            let original = store.tasks[0].id
            let pending = store.tasks[1].id
            let replacement = store.tasks[2].id
            XCTAssertTrue(store.startTask(id: original))
            date += 20
            store.refresh()
            if state != .focusing {
                date += 40
                store.refresh()
                store.continueOvertime()
                date += 12
                store.refresh()
                if state == .paused { store.pause() }
            }
            XCTAssertEqual(store.appState, state)
            store.isExpanded = state != .overtime
            let wasExpanded = store.isExpanded
            XCTAssertFalse(store.startTask(id: replacement))
            XCTAssertNotNil(store.inlineMessage)

            try store.replaceActiveTask(id: replacement)

            XCTAssertEqual(store.appState, .focusing)
            XCTAssertEqual(store.activeTask?.id, replacement)
            XCTAssertEqual(store.tasks.map(\.id), [original, pending])
            XCTAssertEqual(store.elapsedSeconds, 0)
            XCTAssertEqual(store.overtimeSeconds, 0)
            XCTAssertEqual(store.timerText, "00:01:30")
            XCTAssertEqual(store.isExpanded, wasExpanded)
            XCTAssertNil(store.inlineMessage)
            XCTAssertTrue(store.history.isEmpty)
            XCTAssertEqual(try persistence.load().tasks.map(\.id), [original, pending, replacement])
            XCTAssertFalse(store.startTask(id: pending))
            XCTAssertEqual(store.activeTask?.id, replacement)
            date += 7
            store.refresh()
            XCTAssertEqual(store.elapsedSeconds, 7)
            XCTAssertEqual(store.overtimeSeconds, 0)
        }
    }

    @MainActor
    func testReplacementWithMissingTaskPreservesCurrentSession() throws {
        var date = Date(timeIntervalSince1970: 1_000)
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, now: { date }, automaticallyTick: false)
        try store.addTask(title: "当前任务", plannedSeconds: 60)
        try store.addTask(title: "待办任务", plannedSeconds: 60)
        let original = store.tasks[0].id
        let pending = store.tasks[1].id
        store.startTask(id: original)
        date += 20
        store.refresh()
        store.isExpanded = true
        XCTAssertFalse(store.startTask(id: pending))
        let message = store.inlineMessage
        let saved = try persistence.load()

        XCTAssertThrowsError(try store.replaceActiveTask(id: UUID()))

        XCTAssertEqual(store.appState, .focusing)
        XCTAssertEqual(store.activeTask?.id, original)
        XCTAssertEqual(store.tasks.map(\.id), [pending])
        XCTAssertEqual(store.elapsedSeconds, 20)
        XCTAssertEqual(store.overtimeSeconds, 0)
        XCTAssertEqual(store.inlineMessage, message)
        XCTAssertTrue(store.isExpanded)
        XCTAssertEqual(try persistence.load(), saved)
        date += 5
        store.refresh()
        XCTAssertEqual(store.elapsedSeconds, 25)
    }

    @MainActor
    func testFailedReplacementPreservesOvertimeSession() throws {
        var date = Date(timeIntervalSince1970: 1_000)
        let file = directory.appendingPathComponent("data.json")
        let store = try FocusStore(persistence: PersistenceManager(fileURL: file), now: { date }, playReminder: {}, automaticallyTick: false)
        try store.addTask(title: "当前任务", plannedSeconds: 60)
        try store.addTask(title: "替换任务", plannedSeconds: 60)
        let original = store.tasks[0].id
        let replacement = store.tasks[1].id
        store.startTask(id: original)
        date += 60
        store.refresh()
        store.continueOvertime()
        date += 12
        store.refresh()
        store.isExpanded = true
        XCTAssertFalse(store.startTask(id: replacement))
        let message = store.inlineMessage
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)

        XCTAssertThrowsError(try store.replaceActiveTask(id: replacement))

        XCTAssertEqual(store.appState, .overtime)
        XCTAssertEqual(store.activeTask?.id, original)
        XCTAssertEqual(store.tasks.map(\.id), [replacement])
        XCTAssertEqual(store.elapsedSeconds, 72)
        XCTAssertEqual(store.overtimeSeconds, 12)
        XCTAssertEqual(store.inlineMessage, message)
        XCTAssertTrue(store.isExpanded)
        XCTAssertTrue(store.history.isEmpty)
        date += 3
        store.refresh()
        XCTAssertEqual(store.elapsedSeconds, 75)
        XCTAssertEqual(store.overtimeSeconds, 15)
    }

    @MainActor
    func testReplacementRejectsIdleTimeUpAndFeedback() throws {
        var date = Date(timeIntervalSince1970: 1_000)
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, now: { date }, playReminder: {}, automaticallyTick: false)
        try store.addTask(title: "当前任务", plannedSeconds: 60)
        try store.addTask(title: "替换任务", plannedSeconds: 60)
        let original = store.tasks[0].id
        let replacement = store.tasks[1].id
        let saved = try persistence.load()
        XCTAssertThrowsError(try store.replaceActiveTask(id: replacement))
        XCTAssertEqual(store.appState, .idle)
        XCTAssertNil(store.activeTask)
        XCTAssertEqual(store.tasks.map(\.id), [original, replacement])
        store.startTask(id: original)
        date += 60
        store.refresh()
        XCTAssertEqual(store.appState, .timeUp)
        XCTAssertThrowsError(try store.replaceActiveTask(id: replacement))
        XCTAssertEqual(store.appState, .timeUp)
        store.interruptForFeedback()
        XCTAssertThrowsError(try store.replaceActiveTask(id: replacement))
        XCTAssertEqual(store.appState, .feedback)
        XCTAssertEqual(store.activeTask?.id, original)
        XCTAssertEqual(store.tasks.map(\.id), [replacement])
        XCTAssertEqual(store.elapsedSeconds, 60)
        XCTAssertEqual(try persistence.load(), saved)
    }

    @MainActor
    func testFailedArchivePreservesFeedback() throws {
        let file = directory.appendingPathComponent("data.json")
        let store = try FocusStore(persistence: PersistenceManager(fileURL: file), automaticallyTick: false)
        try store.addTask(title: "任务", plannedSeconds: 60)
        store.startTask(id: store.tasks[0].id)
        store.interruptForFeedback()
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        XCTAssertThrowsError(try store.archive(tags: [], notes: "保留反馈"))
        XCTAssertEqual(store.appState, .feedback)
        XCTAssertNotNil(store.activeTask)
        XCTAssertTrue(store.history.isEmpty)
    }

    @MainActor
    func testArchiveFromFocusingCapturesLatestTimeAndReleasesLock() throws {
        try assertArchive(from: .focusing, focusedSeconds: 17.25, overtimeSeconds: 0)
    }

    @MainActor
    func testArchiveFromPausedExcludesPausedTimeAndReleasesLock() throws {
        try assertArchive(from: .paused, focusedSeconds: 17.25, overtimeSeconds: 0)
    }

    @MainActor
    func testArchiveFromTimeUpExcludesDecisionTimeAndReleasesLock() throws {
        try assertArchive(from: .timeUp, focusedSeconds: 60, overtimeSeconds: 0)
    }

    @MainActor
    func testArchiveFromOvertimePreservesOvertimeAndReleasesLock() throws {
        try assertArchive(from: .overtime, focusedSeconds: 72.5, overtimeSeconds: 12.5)
    }

    @MainActor
    private func assertArchive(from state: FocusAppState, focusedSeconds: TimeInterval, overtimeSeconds: TimeInterval) throws {
        let startedAt = Date(timeIntervalSince1970: 1_000)
        var date = startedAt
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, now: { date }, playReminder: {}, automaticallyTick: false)
        try store.addTask(title: "当前任务", plannedSeconds: 60)
        try store.addTask(title: "下一件事", plannedSeconds: 120)
        let task = store.tasks[0]
        let nextTask = store.tasks[1]
        XCTAssertTrue(store.startTask(id: task.id))
        date += 17.25
        switch state {
        case .focusing:
            break
        case .paused:
            store.pause()
            date += 40
        case .timeUp:
            date = startedAt.addingTimeInterval(90)
            store.refresh()
            date += 30
        case .overtime:
            date = startedAt.addingTimeInterval(60)
            store.refresh()
            date += 30
            store.continueOvertime()
            date += 12.5
        default:
            XCTFail("Unsupported feedback entry state")
            return
        }
        XCTAssertEqual(store.appState, state)
        let endedAt = date
        store.interruptForFeedback()
        XCTAssertEqual(store.appState, .feedback)
        XCTAssertTrue(store.isExpanded)
        XCTAssertEqual(store.elapsedSeconds, focusedSeconds)
        XCTAssertEqual(store.overtimeSeconds, overtimeSeconds)
        XCTAssertFalse(store.startTask(id: nextTask.id))
        date += 300
        store.refresh()

        let tags: Set<FeedbackTag> = [.focused, .unfinished]
        let notes = "完成了第一步 🐈\n下一次：减少切换"
        try store.archive(tags: tags, notes: notes)
        let record = try XCTUnwrap(store.history.first)
        XCTAssertEqual(record.task, task)
        XCTAssertEqual(record.startedAt, startedAt)
        XCTAssertEqual(record.endedAt, endedAt)
        XCTAssertEqual(record.focusedSeconds, focusedSeconds)
        XCTAssertEqual(record.overtimeSeconds, overtimeSeconds)
        XCTAssertEqual(record.tags, tags)
        XCTAssertEqual(record.notes, notes)
        XCTAssertEqual(try persistence.load(), StoredData(tasks: [nextTask], history: [record], achievementAtlas: store.achievementAtlas))
        XCTAssertEqual(store.appState, .idle)
        XCTAssertNil(store.activeTask)
        XCTAssertEqual(store.elapsedSeconds, 0)
        XCTAssertEqual(store.overtimeSeconds, 0)
        XCTAssertNil(store.inlineMessage)
        XCTAssertFalse(store.isExpanded)
        XCTAssertTrue(store.startTask(id: nextTask.id))
        XCTAssertEqual(store.activeTask, nextTask)
        XCTAssertEqual(store.timerText, "00:02:00")
    }

    @MainActor
    func testInvalidInputAndCorruptFile() throws {
        let file = directory.appendingPathComponent("data.json")
        let persistence = try PersistenceManager(fileURL: file)
        let store = try FocusStore(persistence: persistence, automaticallyTick: false)
        XCTAssertThrowsError(try store.addTask(title: "  ", plannedSeconds: 60))
        XCTAssertThrowsError(try store.addTask(title: "任务", plannedSeconds: 0))
        XCTAssertTrue(store.tasks.isEmpty)
        try Data("broken json".utf8).write(to: file)
        XCTAssertThrowsError(try FocusStore(persistence: persistence, automaticallyTick: false))
        XCTAssertEqual(try String(contentsOf: file), "broken json")
    }
}

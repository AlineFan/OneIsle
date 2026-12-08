import XCTest
@testable import OneThingCore

final class MuteTests:XCTestCase {
    func testOlderPreferencesDecodeWithoutLosingExistingConfiguration() throws {
        let old=Data("{\"theme\":\"night\",\"dailyExport\":true}".utf8)
        let prefs=try JSONDecoder().decode(AtlasPreferences.self,from:old)
        XCTAssertFalse(prefs.muted);XCTAssertEqual(prefs.theme,.night);XCTAssertTrue(prefs.dailyExport)
    }
    @MainActor func testMutePersistsAndSuppressesReminderWithoutSuppressingTimeUp() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("mute-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url)
        var now=Date(),sounds=0
        var store=try FocusStore(persistence:disk,now:{now},playReminder:{sounds+=1},automaticallyTick:false)
        var prefs=store.atlas;prefs.muted=true;try store.saveAtlasPreferences(prefs)
        store=try FocusStore(persistence:disk,now:{now},playReminder:{sounds+=1},automaticallyTick:false)
        XCTAssertTrue(store.atlas.muted)
        try store.addTask(title:"静音专注",plannedSeconds:60);store.startTask(id:store.tasks[0].id)
        now+=60;store.refresh()
        XCTAssertEqual(sounds,0);XCTAssertEqual(store.appState,.timeUp);XCTAssertTrue(store.isExpanded)
        prefs=store.atlas;prefs.muted=false;try store.saveAtlasPreferences(prefs)
        store.refresh();XCTAssertEqual(sounds,0,"Unmuting must not replay an old reminder")
        store.interruptForFeedback();try store.archive(tags:[],notes:"")
        try store.addTask(title:"有声专注",plannedSeconds:60);store.startTask(id:store.tasks[0].id)
        now+=60;store.refresh();store.refresh()
        XCTAssertEqual(sounds,1);XCTAssertFalse(try disk.load().atlas.muted)
    }
    @MainActor func testFailedSaveLeavesMuteSettingUnchanged() throws {
        let disk=MutePersistence(),store=try FocusStore(persistence:disk,automaticallyTick:false)
        disk.fail=true
        var p=store.atlas;p.muted=true
        XCTAssertThrowsError(try store.saveAtlasPreferences(p))
        XCTAssertFalse(store.atlas.muted)
    }
}
private final class MutePersistence:PersistenceProtocol {
    var fail=false
    var data=StoredData(achievementAtlas:.initial())
    func load() throws->StoredData{data}
    func save(_ value:StoredData)throws {if fail{throw CocoaError(.fileWriteNoPermission)};data=value}
}

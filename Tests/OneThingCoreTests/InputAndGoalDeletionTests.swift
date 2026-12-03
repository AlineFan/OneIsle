import AppKit
import XCTest
@testable import OneThingCore

final class InputAndGoalDeletionTests:XCTestCase {
    @MainActor func testCommandPasteAndSelectAllReachEditorViaResponderChain() throws {
        let app=NSApplication.shared,oldMenu=NSApplication.shared.mainMenu
        let oldResponder=app.nextResponder
        let menu=ApplicationMenu.make();app.mainMenu=menu
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:300,height:100),styleMask:.titled,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        let editor=PrivatePasteEditor(frame:NSRect(x:0,y:0,width:300,height:100))
        editor.isEditable=true;editor.isRichText=false;editor.string="旧目标"
        window.contentView=editor;window.makeKey();window.makeFirstResponder(editor)
        XCTAssertTrue(window.firstResponder === editor)
        // Offscreen tests have no key window; connect the editor through the application responder chain.
        app.nextResponder=editor
        XCTAssertTrue(app.target(forAction:#selector(NSText.paste(_:))) as AnyObject? === editor)
        defer {app.nextResponder=oldResponder;window.close();app.mainMenu=oldMenu;editor.board.releaseGlobally()}
        editor.board.setString("粘贴的新目标\n第二行",forType:.string)
        func key(_ character:String,_ code:UInt16)->NSEvent {
            NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,timestamp:0,windowNumber:window.windowNumber,context:nil,characters:character,charactersIgnoringModifiers:character,isARepeat:false,keyCode:code)!
        }
        XCTAssertTrue(menu.performKeyEquivalent(with:key("a",0)))
        RunLoop.main.run(until:Date().addingTimeInterval(0.1))
        XCTAssertEqual(editor.selectedRange(),NSRange(location:0,length:3))
        XCTAssertTrue(menu.performKeyEquivalent(with:key("v",9)))
        RunLoop.main.run(until:Date().addingTimeInterval(0.1))
        XCTAssertEqual(editor.string,"粘贴的新目标\n第二行")
        XCTAssertEqual(editor.pasteCount,1)
        let commands=menu.items[1].submenu!.items.filter{!$0.isSeparatorItem}
        XCTAssertTrue(commands.allSatisfy{$0.target==nil})
        XCTAssertTrue(commands.contains{$0.keyEquivalent=="c" && $0.action == #selector(NSText.copy(_:))})
    }

    @MainActor func testDeletingGoalDetachesTasksKeepsHistoryAndDoesNotAdvanceAnotherGoal() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("delete-goal-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        var removed=UUID(),kept=UUID()
        try store.updateAchievementAtlas {w in
            removed=w.addMilestone(title:"删除此目标",steps:5,kind:.pineTree,at:d.center,domain:d)
            kept=w.addMilestone(title:"保留目标",steps:10,kind:.pineTree,at:AtlasPoint(x:d.center.x+80,y:d.center.y),domain:d)
        }
        try store.addTask(title:"已有记录",plannedSeconds:60,domainID:d.id,milestoneID:removed)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));try store.completeAndPlant()
        try store.addTask(title:"正在专注",plannedSeconds:60,domainID:d.id,milestoneID:removed)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id))
        try store.addTask(title:"待办",plannedSeconds:60,domainID:d.id,milestoneID:removed)
        try store.addTask(title:"保留绑定",plannedSeconds:60,domainID:d.id,milestoneID:kept)
        let history=store.history,achievements=store.achievementAtlas.achievements,domains=store.achievementAtlas.domains
        try store.deleteAtlasGoal(removed)
        XCTAssertFalse(store.achievementAtlas.milestones.contains{$0.id==removed})
        XCTAssertEqual(store.achievementAtlas.domains,domains);XCTAssertEqual(store.achievementAtlas.achievements,achievements)
        XCTAssertEqual(store.history,history);XCTAssertEqual(store.appState,.focusing)
        XCTAssertNil(store.activeTask?.milestoneID);XCTAssertNil(store.activeTask?.domainID)
        XCTAssertNil(store.tasks[0].milestoneID);XCTAssertNil(store.tasks[0].domainID)
        XCTAssertEqual(store.tasks[1].milestoneID,kept)
        let loaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(loaded.achievementAtlas,store.achievementAtlas);XCTAssertEqual(loaded.history,history)
        XCTAssertEqual(loaded.tasks.first?.title,"正在专注");XCTAssertNil(loaded.tasks.first?.milestoneID)
        try store.completeAndPlant()
        XCTAssertEqual(store.achievementAtlas.milestones.first{$0.id==kept}?.completedSteps,0)
    }

    @MainActor func testDeletionFailureKeepsBindingsAndLegacyGoalSelection() throws {
        let p=GoalDeletePersistence()
        var world=AchievementAtlas.initial();let d=world.activeDomain
        let id=world.addMilestone(title:"旧目标",steps:10,kind:.pineTree,at:d.center,domain:d)
        var task=FocusTask(title:"旧绑定",plannedSeconds:60);task.goalID=id;task.domainID=d.id;task.milestoneID=id
        let goal=AtlasGoal(id:id,title:"旧目标",targetSteps:10,route:world.milestones[0].route,milestones:[])
        var prefs=AtlasPreferences();prefs.selectedGoalID=id
        p.data=StoredData(tasks:[task],goals:[goal],atlas:prefs,achievementAtlas:world)
        let store=try FocusStore(persistence:p,automaticallyTick:false)
        let before=store.achievementAtlas;p.fail=true
        XCTAssertThrowsError(try store.deleteAtlasGoal(id))
        XCTAssertEqual(store.tasks,[task]);XCTAssertEqual(store.achievementAtlas,before);XCTAssertEqual(store.atlas.selectedGoalID,id)
        p.fail=false;try store.deleteAtlasGoal(id)
        XCTAssertTrue(store.goals.isEmpty);XCTAssertNil(store.atlas.selectedGoalID)
        XCTAssertNil(store.tasks[0].goalID);XCTAssertNil(store.tasks[0].milestoneID);XCTAssertNil(store.tasks[0].domainID)
        let after=p.data;try store.deleteAtlasGoal(id);XCTAssertEqual(p.data,after)
    }
}

@MainActor private final class PrivatePasteEditor:NSTextView {
    let board=NSPasteboard.withUniqueName()
    var pasteCount=0
    // Exercise native command routing without reading or replacing the user's clipboard.
    override func paste(_ sender:Any?) {
        pasteCount+=1
        if let value=board.string(forType:.string) {insertText(value,replacementRange:selectedRange())}
    }
}
private final class GoalDeletePersistence:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail {throw CocoaError(.fileWriteNoPermission)};self.data=data}
}

import XCTest
@testable import OneThingCore

final class ObjectEditingTests:XCTestCase {
    @MainActor func testQueuedTaskEditKeepsIdentityOrderAndActiveTimerAndSurvivesRestart() throws {
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("edit-task-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:file)}
        let disk=try PersistenceManager(fileURL:file)
        var now=Date(timeIntervalSince1970:1000)
        let store=try FocusStore(persistence:disk,now:{now},automaticallyTick:false)
        let domain=store.achievementAtlas.domains[1]
        var goal=UUID()
        try store.updateAchievementAtlas{goal=$0.addMilestone(title:"学习目标",steps:8,kind:.pineTree,at:domain.center,domain:domain)}
        try store.addTask(title:"当前专注",plannedSeconds:600)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));now.addTimeInterval(12);store.refresh()
        try store.addTask(title:"原待办",plannedSeconds:1500)
        try store.addTask(title:"后一个",plannedSeconds:3600)
        let order=store.tasks.map(\.id),active=store.activeTask
        try store.updateTask(id:order[0],title:"  修改后的待办  ",plannedSeconds:7200,domainID:domain.id,milestoneID:goal)
        XCTAssertEqual(store.tasks.map(\.id),order);XCTAssertEqual(store.tasks[0].title,"修改后的待办")
        XCTAssertEqual(store.tasks[0].plannedSeconds,7200);XCTAssertEqual(store.tasks[0].milestoneID,goal)
        XCTAssertEqual(store.activeTask,active);XCTAssertEqual(store.elapsedSeconds,12);XCTAssertEqual(store.appState,.focusing)
        let restored=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(restored.tasks.map(\.id),[active!.id]+order)
        XCTAssertEqual(restored.tasks[1],store.tasks[0])
        XCTAssertTrue(restored.history.isEmpty)
        try store.updateTask(id:order[0],title:"解除绑定",plannedSeconds:60)
        XCTAssertNil(store.tasks[0].domainID);XCTAssertNil(store.tasks[0].milestoneID)
    }

    @MainActor func testGoalRenameAndStepsKeepBindingsProgressRouteAndHistoricalNames() throws {
        let p=EditPersistence(),store=try FocusStore(persistence:p,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        var id=UUID()
        try store.updateAchievementAtlas{id=$0.addMilestone(title:"原目标",steps:5,kind:.pineTree,at:d.center,domain:d)}
        try store.addTask(title:"已完成任务",plannedSeconds:60,domainID:d.id,milestoneID:id)
        XCTAssertTrue(store.startTask(id:store.tasks[0].id));try store.completeAndPlant()
        try store.addTask(title:"保留绑定",plannedSeconds:60,domainID:d.id,milestoneID:id)
        let old=store.achievementAtlas.milestones[0],history=store.history,tasks=store.tasks,achievements=store.achievementAtlas.achievements
        try store.updateAtlasGoal(id,title:"  新目标名  ",targetSteps:12)
        let goal=store.achievementAtlas.milestones[0]
        XCTAssertEqual(goal.title,"新目标名");XCTAssertEqual(goal.targetSteps,12)
        XCTAssertEqual(goal.id,old.id);XCTAssertEqual(goal.position,old.position);XCTAssertEqual(goal.route,old.route)
        XCTAssertEqual(goal.completedSteps,1);XCTAssertEqual(goal.domainID,old.domainID)
        XCTAssertEqual(store.tasks,tasks);XCTAssertEqual(store.history,history);XCTAssertEqual(store.history[0].milestoneTitle,"原目标")
        XCTAssertEqual(store.achievementAtlas.achievements,achievements)
        let restored=try FocusStore(persistence:p,automaticallyTick:false)
        XCTAssertEqual(restored.achievementAtlas,store.achievementAtlas)
        XCTAssertTrue(restored.startTask(id:tasks[0].id));try restored.completeAndPlant()
        XCTAssertEqual(restored.history[0].milestoneTitle,"新目标名")
        XCTAssertEqual(restored.achievementAtlas.milestones[0].completedSteps,2)
    }

    @MainActor func testInvalidEditsAndSaveFailureLeaveDataUntouched() throws {
        let p=EditPersistence(),store=try FocusStore(persistence:p,automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain,other=store.achievementAtlas.domains[1]
        var id=UUID()
        try store.updateAchievementAtlas{id=$0.addMilestone(title:"目标",steps:10,kind:.pineTree,at:d.center,domain:d,completed:4)}
        try store.addTask(title:"待办",plannedSeconds:60,domainID:d.id,milestoneID:id)
        let task=store.tasks[0],before=p.data,world=store.achievementAtlas
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:" \n",plannedSeconds:60))
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:"待办",plannedSeconds:0))
        XCTAssertThrowsError(try store.updateTask(id:UUID(),title:"丢失",plannedSeconds:60))
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:"错绑",plannedSeconds:60,domainID:other.id,milestoneID:id))
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:"已删除目标",plannedSeconds:60,domainID:d.id,milestoneID:UUID()))
        XCTAssertThrowsError(try store.updateAtlasGoal(id,title:" ",targetSteps:10))
        XCTAssertThrowsError(try store.updateAtlasGoal(id,title:"不能少于进度",targetSteps:3))
        XCTAssertThrowsError(try store.updateAtlasGoal(id,title:"超出上限",targetSteps:10001))
        p.fail=true
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:"保存失败",plannedSeconds:3600))
        XCTAssertThrowsError(try store.updateAtlasGoal(id,title:"保存失败",targetSteps:15))
        XCTAssertEqual(store.tasks,[task]);XCTAssertEqual(store.achievementAtlas,world);XCTAssertEqual(p.data,before)
    }

    @MainActor func testLegacyGoalRenameSyncsCurrentDefinitionAndRejectsEditingActiveTask() throws {
        let p=EditPersistence();var world=AchievementAtlas.initial();let d=world.activeDomain
        let id=world.addMilestone(title:"旧目标",steps:10,kind:.pineTree,at:d.center,domain:d,completed:2)
        let legacy=AtlasGoal(id:id,title:"旧目标",targetSteps:10,completedSteps:2,route:world.milestones[0].route,milestones:AtlasGoal.stages(10))
        var task=FocusTask(title:"旧待办",plannedSeconds:60);task.goalID=id
        p.data=StoredData(tasks:[task],goals:[legacy],achievementAtlas:world)
        let store=try FocusStore(persistence:p,automaticallyTick:false)
        try store.updateTask(id:task.id,title:"改名",plannedSeconds:123,goalID:id)
        XCTAssertEqual(store.tasks[0].goalID,id)
        try store.updateAtlasGoal(id,title:"新名",targetSteps:20)
        XCTAssertEqual(store.goals[0].title,"新名");XCTAssertEqual(store.goals[0].targetSteps,20);XCTAssertEqual(store.goals[0].completedSteps,2)
        XCTAssertTrue(store.startTask(id:task.id));let active=store.activeTask
        XCTAssertThrowsError(try store.updateTask(id:task.id,title:"不应编辑当前计时",plannedSeconds:999))
        XCTAssertEqual(store.activeTask,active)
    }
}
private final class EditPersistence:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail{throw CocoaError(.fileWriteNoPermission)};self.data=data}
}

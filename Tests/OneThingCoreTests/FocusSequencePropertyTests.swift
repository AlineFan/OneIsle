import XCTest
@testable import OneThingCore

final class FocusSequencePropertyTests:XCTestCase {
    @MainActor func testGeneratedActionSequencesPreserveFocusAndRewardInvariants() throws {
        for seed in 1...24 {
            var rng=SeededRNG(seed:UInt64(seed)),time=Date(timeIntervalSince1970:1000)
            let disk=SequenceMemoryStore(),store=try FocusStore(persistence:disk,now:{time},playReminder:{},automaticallyTick:false)
            for step in 0..<160 {
                let op=Int(rng.next()%14)
                switch op {
                case 0:try store.addTask(title:"任务 \(seed)-\(step)",plannedSeconds:Int(rng.next()%300)+1,domainID:store.achievementAtlas.activeDomainID)
                case 1:if let task=store.tasks.first {_=store.startTask(id:task.id)}
                case 2:time += Double(rng.next()%600);store.refresh()
                case 3:store.pause()
                case 4:store.resume()
                case 5:store.continueOvertime()
                case 6:store.interruptForFeedback()
                case 7:store.interruptTask()
                case 8:if store.appState == .feedback {try store.archive(tags:[],notes:"复盘")}
                case 9:if let task=store.tasks.first, [.focusing,.paused,.overtime].contains(store.appState) {try store.replaceActiveTask(id:task.id)}
                case 10:if let task=store.tasks.first {try store.updateTask(id:task.id,title:"改名",plannedSeconds:60,domainID:task.domainID)}
                case 11:if let task=store.tasks.last {try store.removeTask(id:task.id)}
                case 12:store.systemWillSleep();time += 100;store.systemDidWake()
                default:if store.appState == .feedback {store.returnFromFeedback()}
                }
                let context="seed=\(seed) step=\(step) op=\(op)"
                XCTAssertEqual(store.activeTask==nil,store.appState == .idle,context)
                XCTAssertEqual(Set(store.tasks.map(\.id)).count,store.tasks.count,context)
                if let active=store.activeTask {XCTAssertFalse(store.tasks.contains{$0.id==active.id},context)}
                XCTAssertGreaterThanOrEqual(store.elapsedSeconds,0,context)
                XCTAssertGreaterThanOrEqual(store.overtimeSeconds,0,context)
                XCTAssertGreaterThanOrEqual(store.remainingSeconds,0,context)
                XCTAssertEqual(Set(store.history.map(\.id)).count,store.history.count,context)
                XCTAssertTrue(store.history.allSatisfy{$0.endedAt >= $0.startedAt && $0.focusedSeconds>=0},context)
                XCTAssertTrue(store.achievementAtlas.achievements.allSatisfy{$0.allows($0.kind)},context)
                let sources=store.achievementAtlas.achievements.compactMap(\.recordID)
                XCTAssertEqual(Set(sources).count,sources.count,context)
                for record in store.history where record.outcome == .interrupted {XCTAssertFalse(sources.contains(record.id),context)}
                XCTAssertTrue(store.achievementAtlas.milestones.allSatisfy{$0.completedSteps>=0 && $0.completedSteps<=$0.targetSteps},context)
            }
        }
    }
}
private final class SequenceMemoryStore:PersistenceProtocol {
    var data=StoredData()
    func load() throws->StoredData {data}
    func save(_ value:StoredData) throws {data=value}
}

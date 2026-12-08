import XCTest
@testable import OneThingCore

final class ObsidianExporterTests:XCTestCase {
    func testAppendIsIdempotentPreservesEarlierNotesAndAllOutcomeFields() throws {
        let vault=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:vault)}
        let date=Date(timeIntervalSince1970:1700000000)
        for outcome in [FocusOutcome.completedEarly,.completedOnTime,.completedOvertime,.interrupted] {
            var record=FocusRecord(id:UUID(),task:FocusTask(title:"课程",plannedSeconds:3600),startedAt:date,endedAt:date.addingTimeInterval(2700),focusedSeconds:2700,overtimeSeconds:0,tags:[],notes:"第一行\n第二行")
            record.outcome=outcome;record.goalTitle="发布";record.completedSteps=42;record.targetSteps=100;record.pathProgress=0.42;record.milestoneTitle="第二驿站"
            try ObsidianExporter.append(record,to:vault,daily:false)
            try ObsidianExporter.append(record,to:vault,daily:false)
        }
        let text=try String(contentsOf:vault.appendingPathComponent("OneThing/FocusLog.md"),encoding:.utf8)
        XCTAssertEqual(text.components(separatedBy:"schema_version: 2").count-1,1)
        XCTAssertTrue(text.contains("app: OneIsle\n"))
        XCTAssertTrue(text.contains("#oneisle #focus"))
        XCTAssertFalse(text.contains("#onething"))
        XCTAssertEqual(text.components(separatedBy:"<!-- one-thing:").count-1,4)
        for status in ["completed_early","completed","completed_overtime","interrupted"]{XCTAssertTrue(text.contains("- status:: \(status)\n"))}
        XCTAssertTrue(text.contains("- path_progress:: 0.4200"));XCTAssertTrue(text.contains("42/100 (42.0%)"))
        XCTAssertTrue(text.contains("第一行<br>第二行"));XCTAssertTrue(text.contains("- milestone:: 第二驿站"))
        let r=FocusRecord(id:UUID(),task:FocusTask(title:"日记",plannedSeconds:60),startedAt:date,endedAt:date,focusedSeconds:1,overtimeSeconds:0,tags:[],notes:"")
        try ObsidianExporter.append(r,to:vault,daily:true)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath:vault.appendingPathComponent("OneThing/Daily").path).count,1)
        XCTAssertThrowsError(try ObsidianExporter.append(r,to:URL(string:"https://example.invalid")!,daily:false))
    }
}

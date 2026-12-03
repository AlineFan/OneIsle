import Foundation

struct AtlasGoal: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var targetSteps: Int
    var completedSteps: Int = 0
    var route: AtlasRoute
    var milestones: [AtlasMilestone]
    var progress: Double { min(1,Double(completedSteps)/Double(max(1,targetSteps))) }
    static func stages(_ steps:Int)->[AtlasMilestone] {
        let n=min(steps,min(8,max(3,Int(ceil(Double(steps)/50)))))
        return (1...max(1,n)).map { AtlasMilestone(title:"第 \($0) 驿站",progress:Double($0)/Double(max(1,n))) }
    }
}
struct AtlasPreferences: Codable, Equatable {
    var theme: AtlasThemeMode = .day
    var selectedGoalID: UUID? = nil
    var vaultBookmark: Data? = nil
    var dailyExport: Bool = false
}
enum FocusOutcome: String, Codable {
    case completedEarly = "completed_early", completedOnTime = "completed", completedOvertime = "completed_overtime", interrupted
    var title:String {
        switch self { case .completedEarly:return "提前完成";case .completedOnTime:return "按时完成";case .completedOvertime:return "超时完成";case .interrupted:return "中断复盘" }
    }
}
protocol ClockProtocol { func now() -> Date }
struct SystemClock: ClockProtocol { func now()->Date { Date() } }
protocol PersistenceProtocol { func load() throws -> StoredData; func save(_ data:StoredData) throws }
protocol ObsidianExporting { func append(_ record:FocusRecord,preferences:AtlasPreferences) throws }
struct NoOpExporter: ObsidianExporting { func append(_ record:FocusRecord,preferences:AtlasPreferences) throws {} }

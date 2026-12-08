import Foundation

enum FocusAppState: Equatable {
    case idle, focusing, paused, timeUp, overtime, feedback
}

struct FocusTask: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var plannedSeconds: Int
    var goalID: UUID? = nil
    var domainID: UUID? = nil
    var milestoneID: UUID? = nil

    init(id: UUID = UUID(), title: String, plannedSeconds: Int) {
        self.id = id
        self.title = title
        self.plannedSeconds = plannedSeconds
    }
}

enum FeedbackTag: String, Codable, CaseIterable, Identifiable {
    case focused = "很专注"
    case distracted = "有分心"
    case completed = "已完成"
    case unfinished = "未完成"
    var id: String { rawValue }
}

struct FocusRecord: Identifiable, Codable, Equatable {
    let id: UUID
    var task: FocusTask
    let startedAt: Date
    let endedAt: Date
    let focusedSeconds: TimeInterval
    let overtimeSeconds: TimeInterval
    let tags: Set<FeedbackTag>
    var notes: String
    var outcome: FocusOutcome? = nil
    var goalTitle: String? = nil
    var pathProgress: Double? = nil
    var milestoneTitle: String? = nil
    var completedSteps: Int? = nil
    var targetSteps: Int? = nil
    var mapPoint: AtlasPoint? = nil
    var domainTitle:String? = nil
    var achievementTitle:String? = nil
}

struct StoredData: Codable, Equatable {
    var tasks: [FocusTask] = []
    var history: [FocusRecord] = []
    var goals: [AtlasGoal] = []
    var atlas = AtlasPreferences()
    var pendingExports: [UUID] = []
    var achievementAtlas:AchievementAtlas? = nil
    init(tasks:[FocusTask] = [],history:[FocusRecord] = [],goals:[AtlasGoal] = [],atlas:AtlasPreferences = AtlasPreferences(),pendingExports:[UUID] = [],achievementAtlas:AchievementAtlas? = nil) {
        self.tasks=tasks;self.history=history;self.goals=goals;self.atlas=atlas;self.pendingExports=pendingExports;self.achievementAtlas=achievementAtlas
    }
    enum CodingKeys:String,CodingKey { case tasks,history,goals,atlas,pendingExports,achievementAtlas }
    init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        tasks=try c.decode([FocusTask].self,forKey:.tasks)
        history=try c.decode([FocusRecord].self,forKey:.history)
        goals=try c.decodeIfPresent([AtlasGoal].self,forKey:.goals) ?? []
        atlas=try c.decodeIfPresent(AtlasPreferences.self,forKey:.atlas) ?? AtlasPreferences()
        pendingExports=try c.decodeIfPresent([UUID].self,forKey:.pendingExports) ?? []
        achievementAtlas=try c.decodeIfPresent(AchievementAtlas.self,forKey:.achievementAtlas)
    }
}

enum FocusError: LocalizedError {
    case invalidTask
    case invalidTransition
    case invalidGoal

    var errorDescription: String? {
        switch self {
        case .invalidGoal: return L("目标名称不能为空，目标步数须为 1–10000 且不能少于已完成步数。")
        case .invalidTask: return L("任务名称不能为空，预计时间必须大于零。")
        case .invalidTransition: return L("当前状态无法执行此操作。")
        }
    }
}

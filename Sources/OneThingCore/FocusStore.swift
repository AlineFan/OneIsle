import AppKit
import Observation

@MainActor
@Observable
final class FocusStore {
    private(set) var appState: FocusAppState = .idle
    private(set) var tasks: [FocusTask]
    private(set) var history: [FocusRecord]
    private(set) var activeTask: FocusTask?
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var overtimeSeconds: TimeInterval = 0
    private(set) var inlineMessage: String?
    var isExpanded = false
    private(set) var goals: [AtlasGoal]
    private(set) var atlas: AtlasPreferences
    private(set) var pendingExports: [UUID]
    private(set) var achievementAtlas:AchievementAtlas
    private(set) var feedbackOutcome: FocusOutcome = .completedEarly
    var returnInterruptedToQueue = true
    var showAtlas: () -> Void = {}
    var achievementToPresent:UUID?
    var showTasks: () -> Void = {}
    var showSettings: () -> Void = {}
    var isAtlasPresented=false
    var atlasGoal: AtlasGoal? { goals.first { $0.id == atlas.selectedGoalID } ?? goals.first }
    var atlasFootprints: [AtlasFootprint] {
        history.compactMap { record in
            guard record.task.goalID == atlasGoal?.id, let progress=record.pathProgress,record.outcome != .interrupted else { return nil }
            return AtlasFootprint(id:record.id,title:record.task.title,progress:progress,date:record.endedAt)
        }
    }
    @ObservationIgnored private var beforeFeedback: FocusAppState = .focusing
    @ObservationIgnored private let exporter: any ObsidianExporting

    var visibleTasks:[FocusTask] {
        tasks.filter { task in
            let domainID=task.domainID ?? achievementAtlas.milestones.first{ $0.id == (task.milestoneID ?? task.goalID) }?.domainID
            return domainID == nil || domainID == achievementAtlas.activeDomainID
        }
    }

    var remainingSeconds: Int {
        max(0, Int(ceil(Double(activeTask?.plannedSeconds ?? 0) - elapsedSeconds)))
    }

    var timerText: String {
        let seconds = appState == .overtime || (appState == .paused && pausedState == .overtime)
            ? Int(overtimeSeconds) : remainingSeconds
        let prefix = appState == .overtime || (appState == .paused && pausedState == .overtime) ? "+" : ""
        return prefix + String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    @ObservationIgnored private let persistence: any PersistenceProtocol
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let playReminder: () -> Void
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var segmentStartedAt: Date?
    @ObservationIgnored private var accumulatedSeconds: TimeInterval = 0
    @ObservationIgnored private var startedAt: Date?
    @ObservationIgnored private var endedAt: Date?
    @ObservationIgnored private var pausedState: FocusAppState = .focusing
    @ObservationIgnored private var sleeping = false

    init(
        persistence: any PersistenceProtocol,
        clock: (any ClockProtocol)? = nil,
        exporter: any ObsidianExporting = NoOpExporter(),
        now: @escaping () -> Date = Date.init,
        playReminder: @escaping () -> Void = { NSSound(named: "Glass")?.play() },
        automaticallyTick: Bool = true
    ) throws {
        var data = try persistence.load()
        if var world=data.achievementAtlas,world.journeyVersion==nil {
            let referencedTasks=data.tasks+data.history.map(\.task)
            let preserved=Set(referencedTasks.compactMap(\.milestoneID)+referencedTasks.compactMap(\.goalID)+data.goals.map(\.id))
            world.migrateJourney(preserving:preserved)
            if world.city==nil {world.cityPieces=[]}
            data.achievementAtlas=world
            try persistence.save(data)
        }
        if var world=data.achievementAtlas,(world.layoutVersion ?? 0)<2 {
            world.compactDomains()
            data.achievementAtlas=world
            try persistence.save(data)
        }
        if var world=data.achievementAtlas,world.journeyAnchor==nil {
            world.anchorJourney()
            data.achievementAtlas=world
            try persistence.save(data)
        }
        if var world=data.achievementAtlas,world.migrateFocusPlants() {
            data.achievementAtlas=world
            try persistence.save(data)
        }
        self.persistence = persistence
        self.now = clock.map { clock in { clock.now() } } ?? now
        self.exporter = exporter
        goals = data.goals
        atlas = data.atlas
        pendingExports = data.pendingExports
        achievementAtlas=data.achievementAtlas ?? .initial(goals:data.goals,history:data.history)
        self.playReminder = playReminder
        tasks = data.tasks
        history = data.history
        if achievementAtlas.city==nil {achievementAtlas.cityPieces=[]}
        if automaticallyTick {
            ticker = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(200)) }
                    catch { return }
                    self?.refresh()
                }
            }
            let center = NSWorkspace.shared.notificationCenter
            observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.systemWillSleep() }
            })
            observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.systemDidWake() }
            })
        }
    }

    deinit {
        ticker?.cancel()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }

    func addTask(title: String, plannedSeconds: Int, goalID: UUID? = nil, domainID: UUID? = nil, milestoneID: UUID? = nil) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, plannedSeconds > 0 else { throw FocusError.invalidTask }
        if let goalID, !goals.contains(where: { $0.id == goalID }) { throw FocusError.invalidTask }
        if let domainID, !achievementAtlas.domains.contains(where:{$0.id==domainID}) {throw FocusError.invalidTask}
        if let milestoneID, !achievementAtlas.milestones.contains(where:{$0.id==milestoneID && $0.domainID==domainID}) {throw FocusError.invalidTask}
        var task = FocusTask(title:title,plannedSeconds:plannedSeconds)
        task.goalID = goalID;task.domainID=domainID;task.milestoneID=milestoneID
        let updated = tasks + [task]
        try persist(tasks: updated, history: history)
        tasks = updated
    }

    func updateTask(id:UUID,title:String,plannedSeconds:Int,goalID:UUID?=nil,domainID:UUID?=nil,milestoneID:UUID?=nil) throws {
        guard let index=tasks.firstIndex(where:{$0.id==id}) else{throw FocusError.invalidTransition}
        let title=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty,plannedSeconds>0 else{throw FocusError.invalidTask}
        if let goalID,!goals.contains(where:{$0.id==goalID}) {throw FocusError.invalidTask}
        if let domainID,!achievementAtlas.domains.contains(where:{$0.id==domainID}) {throw FocusError.invalidTask}
        if let milestoneID,!achievementAtlas.milestones.contains(where:{$0.id==milestoneID && $0.domainID==domainID}) {throw FocusError.invalidTask}
        var queue=tasks
        queue[index].title=title;queue[index].plannedSeconds=plannedSeconds
        queue[index].goalID=goalID;queue[index].domainID=domainID;queue[index].milestoneID=milestoneID
        try persist(tasks:queue,history:history)
        tasks=queue
    }

    func removeTask(id: UUID) throws {
        let updated = tasks.filter { $0.id != id }
        try persist(tasks: updated, history: history)
        tasks = updated
    }

    @discardableResult
    func startTask(id: UUID) -> Bool {
        guard appState == .idle else {
            inlineMessage = L("一次只能专注一件事：请先打断或放弃当前任务")
            return false
        }
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        if let goalID=tasks[index].goalID {
            var preferences=atlas;preferences.selectedGoalID=goalID
            do {try saveAtlasPreferences(preferences)} catch {inlineMessage=error.localizedDescription;return false}
        }
        if let domainID=tasks[index].domainID ?? achievementAtlas.milestones.first(where:{$0.id==tasks[index].goalID})?.domainID {
            do {try updateAchievementAtlas{$0.activeDomainID=domainID}} catch {inlineMessage=error.localizedDescription;return false}
        }
        activeTask = tasks.remove(at: index)
        startedAt = now()
        segmentStartedAt = sleeping ? nil : startedAt
        appState = .focusing
        inlineMessage = nil
        isExpanded = false
        return true
    }

    func refresh() {
        guard let segmentStartedAt, let activeTask,
              appState == .focusing || appState == .overtime else { return }
        let total = accumulatedSeconds + max(0, now().timeIntervalSince(segmentStartedAt))
        if appState == .focusing {
            elapsedSeconds = min(total, Double(activeTask.plannedSeconds))
            if total >= Double(activeTask.plannedSeconds) {
                accumulatedSeconds = elapsedSeconds
                self.segmentStartedAt = nil
                appState = .timeUp
                isExpanded = true
                if !atlas.muted {playReminder()}
            }
        } else {
            elapsedSeconds = total
            overtimeSeconds = max(0, total - Double(activeTask.plannedSeconds))
        }
    }

    func pause() {
        refresh()
        guard appState == .focusing || appState == .overtime else { return }
        pausedState = appState
        freeze()
        appState = .paused
    }

    func resume() {
        guard appState == .paused else { return }
        appState = pausedState
        segmentStartedAt = sleeping ? nil : now()
    }

    func continueOvertime() {
        guard appState == .timeUp else { return }
        appState = .overtime
        segmentStartedAt = sleeping ? nil : now()
        isExpanded = false
    }

    func interruptForFeedback() {
        refresh()
        guard [.focusing, .paused, .timeUp, .overtime].contains(appState) else { return }
        beforeFeedback = appState
        feedbackOutcome = appState == .timeUp ? .completedOnTime : (appState == .overtime || (appState == .paused && pausedState == .overtime) ? .completedOvertime : .completedEarly)
        freeze()
        endedAt = now()
        appState = .feedback
        isExpanded = true
    }

    func abandon() throws {
        guard let activeTask, [.focusing, .paused, .overtime].contains(appState) else {
            throw FocusError.invalidTransition
        }
        let updated = [activeTask] + tasks
        try persistence.save(snapshot(tasks: updated, history: history))
        tasks = updated
        reset()
    }

    func replaceActiveTask(id: UUID) throws {
        guard tasks.contains(where: { $0.id == id }) else { throw FocusError.invalidTransition }
        let wasExpanded = isExpanded
        try abandon()
        startTask(id: id)
        isExpanded = wasExpanded
    }

    func archive(tags: Set<FeedbackTag>, notes: String) throws {
        guard appState == .feedback, let activeTask, let startedAt, let endedAt else {
            throw FocusError.invalidTransition
        }
        var record = FocusRecord(
            id: UUID(), task: activeTask, startedAt: startedAt, endedAt: endedAt,
            focusedSeconds: elapsedSeconds, overtimeSeconds: overtimeSeconds,
            tags: tags, notes: notes
        )
        record.outcome = feedbackOutcome
        var updatedGoals = goals
        if let goalID=activeTask.goalID, let index=updatedGoals.firstIndex(where:{$0.id==goalID}) {
            if feedbackOutcome != .interrupted { updatedGoals[index].completedSteps = min(updatedGoals[index].targetSteps,updatedGoals[index].completedSteps+1) }
            let goal=updatedGoals[index]
            record.goalTitle=goal.title;record.pathProgress=goal.progress
            record.completedSteps=goal.completedSteps;record.targetSteps=goal.targetSteps
            record.mapPoint=goal.route.point(at:goal.progress)
            record.milestoneTitle=goal.milestones.sorted{$0.progress<$1.progress}.first{$0.progress>=goal.progress}?.title ?? goal.milestones.last?.title
        }
        var updatedWorld=achievementAtlas
        let boundDomain=updatedWorld.domains.first{$0.id==activeTask.domainID}
            ?? updatedWorld.milestones.first{$0.id==activeTask.goalID}.flatMap{m in updatedWorld.domains.first{$0.id==m.domainID}}
        record.domainTitle=boundDomain?.name
        record.achievementTitle=feedbackOutcome == .interrupted ? nil:activeTask.title
        let achievementID=updatedWorld.grow(record:record,advance:boundDomain != nil)
        if let milestone=updatedWorld.milestones.first(where:{$0.id==(activeTask.milestoneID ?? activeTask.goalID)}) {
            record.milestoneTitle=milestone.title;record.completedSteps=milestone.completedSteps
            record.targetSteps=milestone.targetSteps;record.pathProgress=milestone.progress
        }
        if atlas.vaultBookmark != nil,let achievementID,let i=updatedWorld.achievements.firstIndex(where:{$0.id==achievementID}) {
            let formatter=DateFormatter();formatter.dateFormat="yyyy-MM-dd"
            updatedWorld.achievements[i].obsidianPath=atlas.dailyExport ? "OneThing/Daily/\(formatter.string(from:record.endedAt)).md":"OneThing/FocusLog.md"
        }
        var updatedPreferences=atlas
        if feedbackOutcome != .interrupted,let goalID=activeTask.goalID {updatedPreferences.selectedGoalID=goalID}
        let updated = [record] + history
        let updatedTasks = feedbackOutcome == .interrupted && returnInterruptedToQueue ? [activeTask] + tasks : tasks
        let exports = atlas.vaultBookmark == nil ? pendingExports : pendingExports + [record.id]
        try persistence.save(StoredData(tasks:updatedTasks,history:updated,goals:updatedGoals,atlas:updatedPreferences,pendingExports:exports,achievementAtlas:updatedWorld))
        history=updated;tasks=updatedTasks;goals=updatedGoals;atlas=updatedPreferences;pendingExports=exports;achievementAtlas=updatedWorld
        reset()
        retryExports()
        if let achievementID {requestAchievementPlacement(achievementID)}
    }

    func requestAchievementPlacement(_ id:UUID) {
        guard achievementAtlas.pendingAchievements.contains(where:{$0.id==id}) else{return}
        achievementToPresent=id
        showAtlas()
    }

    func interruptTask() {
        interruptForFeedback()
        guard appState == .feedback else { return }
        feedbackOutcome = .interrupted
        returnInterruptedToQueue = true
    }

    func returnFromFeedback() {
        guard appState == .feedback else { return }
        appState=beforeFeedback;endedAt=nil
        if appState == .focusing || appState == .overtime { segmentStartedAt = sleeping ? nil : now() }
        isExpanded=true
    }

    func saveAtlasPreferences(_ value: AtlasPreferences) throws {
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:goals,atlas:value,pendingExports:pendingExports,achievementAtlas:achievementAtlas))
        atlas=value
        if value.muted {NSSound(named:"Glass")?.stop()}
    }

    func saveGoal(_ goal: AtlasGoal) throws {
        guard !goal.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,(1...10000).contains(goal.targetSteps),!goal.route.samples.isEmpty else { throw FocusError.invalidTask }
        var next=goals
        if let i=next.firstIndex(where:{$0.id==goal.id}) { next[i]=goal } else { next.append(goal) }
        var preferences=atlas;preferences.selectedGoalID=goal.id
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:next,atlas:preferences,pendingExports:pendingExports,achievementAtlas:achievementAtlas))
        goals=next;atlas=preferences
    }

    func updateAchievementAtlas(_ change:(inout AchievementAtlas)throws->Void) throws {
        var next=achievementAtlas;try change(&next)
        guard next.achievements.allSatisfy({$0.allows($0.kind)}) else{throw AtlasActionError.focusPlantOnly}
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:goals,atlas:atlas,pendingExports:pendingExports,achievementAtlas:next))
        achievementAtlas=next
    }
    func updateAtlasGoal(_ id:UUID,title:String,targetSteps:Int) throws {
        let title=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let index=achievementAtlas.milestones.firstIndex(where:{$0.id==id}),!title.isEmpty,
              (1...10000).contains(targetSteps),targetSteps>=achievementAtlas.milestones[index].completedSteps else{throw FocusError.invalidGoal}
        var world=achievementAtlas,legacy=goals
        world.milestones[index].title=title;world.milestones[index].targetSteps=targetSteps
        if let i=legacy.firstIndex(where:{$0.id==id}) {
            legacy[i].title=title;legacy[i].targetSteps=targetSteps
            legacy[i].milestones=AtlasGoal.stages(targetSteps)
        }
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:legacy,atlas:atlas,pendingExports:pendingExports,achievementAtlas:world))
        achievementAtlas=world;goals=legacy
    }
    func deleteAtlasGoal(_ id:UUID) throws {
        guard achievementAtlas.milestones.contains(where:{$0.id==id}) else{return}
        var next=achievementAtlas;next.milestones.removeAll{$0.id==id}
        func detach(_ task:FocusTask)->FocusTask {
            var task=task
            if task.milestoneID==id || task.goalID==id {
                task.milestoneID=nil;task.goalID=nil;task.domainID=nil
            }
            return task
        }
        let queue=tasks.map(detach),current=activeTask.map(detach),remainingGoals=goals.filter{$0.id != id}
        var preferences=atlas
        if preferences.selectedGoalID==id {preferences.selectedGoalID=nil}
        try persistence.save(StoredData(tasks:current.map{[$0]+queue} ?? queue,history:history,goals:remainingGoals,atlas:preferences,pendingExports:pendingExports,achievementAtlas:next))
        achievementAtlas=next;tasks=queue;activeTask=current;goals=remainingGoals;atlas=preferences
    }
    func deleteAtlasDomain(_ id:UUID) throws {
        let removed=Set(achievementAtlas.milestones.filter{$0.domainID==id}.map(\.id))
        var next=achievementAtlas;try next.deleteDomain(id)
        func detach(_ task:FocusTask)->FocusTask {
            var task=task
            if task.domainID==id {task.domainID=nil;task.milestoneID=nil}
            if let milestone=task.milestoneID,removed.contains(milestone) {task.milestoneID=nil}
            if let goal=task.goalID,removed.contains(goal) {task.goalID=nil}
            return task
        }
        let queue=tasks.map(detach),current=activeTask.map(detach),remainingGoals=goals.filter{!removed.contains($0.id)}
        var preferences=atlas
        if let selected=preferences.selectedGoalID,removed.contains(selected) {preferences.selectedGoalID=nil}
        try persistence.save(StoredData(tasks:current.map{[$0]+queue} ?? queue,history:history,goals:remainingGoals,atlas:preferences,pendingExports:pendingExports,achievementAtlas:next))
        achievementAtlas=next;tasks=queue;activeTask=current;goals=remainingGoals;atlas=preferences
    }
    @discardableResult func completeAndPlant() throws -> UUID? {
        guard activeTask != nil,appState != .feedback else {throw FocusError.invalidTransition}
        interruptForFeedback()
        try archive(tags:[],notes:"")
        return history.first.flatMap{record in achievementAtlas.achievements.first{$0.recordID==record.id}?.id}
    }

    func deleteHistory(_ ids:Set<UUID>) throws {
        let next=history.filter{!ids.contains($0.id)},exports=pendingExports.filter{!ids.contains($0)}
        // Map landmarks and earned progress remain; recordID retains provenance.
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:next,goals:goals,atlas:atlas,pendingExports:exports,achievementAtlas:achievementAtlas))
        history=next;pendingExports=exports
    }
    func editHistory(_ id:UUID,title:String,notes:String) throws {
        let title=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty,let index=history.firstIndex(where:{$0.id==id}) else{throw FocusError.invalidTask}
        var next=history
        next[index].task.title=title;next[index].notes=notes.trimmingCharacters(in:.whitespacesAndNewlines)
        try persistence.save(snapshot(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:next))
        history=next
    }
    func exportHistoryToObsidian() throws {
        guard atlas.vaultBookmark != nil else{throw ObsidianExporter.ExportError.reauthorize}
        let ids=history.sorted{$0.endedAt<$1.endedAt}.map(\.id)
        let next=pendingExports+ids.filter{!pendingExports.contains($0)}
        try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:goals,atlas:atlas,pendingExports:next,achievementAtlas:achievementAtlas))
        pendingExports=next;retryExports()
    }

    func retryExports() {
        guard atlas.vaultBookmark != nil else { return }
        inlineMessage=nil
        for id in pendingExports {
            guard let record=history.first(where:{$0.id==id}) else { continue }
            do {
                try exporter.append(record,preferences:atlas)
                let next=pendingExports.filter{$0 != id}
                try persistence.save(StoredData(tasks:activeTask.map{[$0]+tasks} ?? tasks,history:history,goals:goals,atlas:atlas,pendingExports:next,achievementAtlas:achievementAtlas))
                pendingExports=next
            } catch { inlineMessage=error.localizedDescription; return }
        }
    }

    private func snapshot(tasks:[FocusTask],history:[FocusRecord])->StoredData {
        StoredData(tasks:tasks,history:history,goals:goals,atlas:atlas,pendingExports:pendingExports,achievementAtlas:achievementAtlas)
    }

    func systemWillSleep() {
        refresh()
        freeze()
        sleeping = true
    }

    func systemDidWake() {
        guard sleeping else { return }
        sleeping = false
        if appState == .focusing || appState == .overtime { segmentStartedAt = now() }
    }

    private func freeze() {
        accumulatedSeconds = elapsedSeconds
        segmentStartedAt = nil
    }

    private func persist(tasks: [FocusTask], history: [FocusRecord]) throws {
        // Unarchived work remains pending after relaunch; partial sessions are not archived.
        try persistence.save(snapshot(tasks: activeTask.map { [$0] + tasks } ?? tasks, history: history))
    }

    private func reset() {
        activeTask = nil
        startedAt = nil
        endedAt = nil
        segmentStartedAt = nil
        accumulatedSeconds = 0
        elapsedSeconds = 0
        overtimeSeconds = 0
        pausedState = .focusing
        inlineMessage = nil
        appState = .idle
        isExpanded = false
    }
}

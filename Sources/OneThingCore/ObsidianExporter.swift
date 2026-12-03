import Foundation

struct ObsidianExporter: ObsidianExporting {
    func append(_ record:FocusRecord,preferences:AtlasPreferences) throws {
        guard let bookmark=preferences.vaultBookmark else { return }
        var stale=false
        let vault=try URL(resolvingBookmarkData:bookmark,options:[.withSecurityScope],relativeTo:nil,bookmarkDataIsStale:&stale)
        guard !stale else { throw ExportError.reauthorize }
        let access=vault.startAccessingSecurityScopedResource()
        defer { if access { vault.stopAccessingSecurityScopedResource() } }
        try Self.append(record,to:vault,daily:preferences.dailyExport)
    }
    static func append(_ record:FocusRecord,to vault:URL,daily:Bool) throws {
        guard vault.isFileURL else { throw ExportError.reauthorize }
        let folder=vault.appendingPathComponent(daily ? "OneThing/Daily":"OneThing",isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let path=folder.appendingPathComponent(daily ? "\(date(record.endedAt,"yyyy-MM-dd")).md":"FocusLog.md")
        let marker="<!-- one-thing:\(record.id.uuidString) -->"
        let existing=FileManager.default.fileExists(atPath:path.path) ? try String(contentsOf:path,encoding:.utf8):""
        if existing.contains(marker) { return }
        let header=existing.isEmpty ? "---\ntype: one-thing-log\napp: One Thing\nschema_version: 2\n---\n":""
        let block=header+markdown(record)+"\n"+marker+"\n"
        if !FileManager.default.fileExists(atPath:path.path) {
            try Data(block.utf8).write(to:path,options:.atomic)
        } else {
            let handle=try FileHandle(forWritingTo:path)
            defer { try? handle.close() }
            try handle.seekToEnd();try handle.write(contentsOf:Data(block.utf8));try handle.synchronize()
        }
    }
    static func markdown(_ r:FocusRecord)->String {
        let outcome=r.outcome ?? (r.overtimeSeconds>0 ? .completedOvertime:.completedOnTime)
        let goal=r.goalTitle.map{ "[["+field($0).replacingOccurrences(of:"]",with:"").replacingOccurrences(of:"[",with:"")+"]]" } ?? ""
        let progress: String
        if let count=r.completedSteps,let total=r.targetSteps { progress="\(count)/\(total) (\(String(format:"%.1f",(r.pathProgress ?? 0)*100))%)" } else {progress=""}
        return """

        ### \(date(r.endedAt,"yyyy-MM-dd HH:mm")) | \(field(r.task.title))
        - todo:: \(field(r.task.title))
        - status:: \(outcome.rawValue)
        - goal:: \(goal)
        - domain:: \(field(r.domainTitle ?? ""))
        - achievement_landmark:: \(field(r.achievementTitle ?? ""))
        - goal_progress:: \(progress)
        - milestone:: \(field(r.milestoneTitle ?? ""))
        - path_progress:: \(r.pathProgress.map{String(format:"%.4f",$0)} ?? "")
        - date:: \(date(r.endedAt,"yyyy-MM-dd"))
        - time_range:: \(date(r.startedAt,"HH:mm")) - \(date(r.endedAt,"HH:mm"))
        - planned_min:: \(r.task.plannedSeconds/60)
        - actual_min:: \(String(format:"%.2f",r.focusedSeconds/60))
        - overtime_min:: \(String(format:"%.2f",r.overtimeSeconds/60))
        - feedback:: \(field(r.notes))
        - tags:: #onething #focus #\(outcome.rawValue)
        """
    }
    private static func date(_ value:Date,_ format:String)->String { let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat=format;return f.string(from:value) }
    private static func field(_ s:String)->String {s.replacingOccurrences(of:"\r",with:"").replacingOccurrences(of:"\n",with:"<br>").replacingOccurrences(of:"<!--",with:"&lt;!--")}
    enum ExportError:LocalizedError {case reauthorize;var errorDescription:String?{"请重新选择 Obsidian 库目录。"}}
}

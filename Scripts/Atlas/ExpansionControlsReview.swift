import AppKit
import SwiftUI
@main struct ExpansionControlsReview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let output=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("ExpansionReview-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        try store.updateAchievementAtlas{w in
            w.addMilestone(title:"完成我的作品",steps:15,kind:.pineTree,at:AtlasPoint(x:d.center.x+70,y:d.center.y-30),domain:d)
            w.plant(title:"完成第一版",note:"做出可以使用的第一版",kind:.academyHall,at:d.center,domain:d)
            _=try w.recordAchievement("新成绩")
        }
        try store.addTask(title:"输出 AI agent 笔记",plannedSeconds:1500)
        _=store.startTask(id:store.tasks[0].id)
        store.isExpanded=true
        let camera=AtlasCamera(center:AtlasPoint(x:-130,y:-10),zoom:0.83)
        let before=store.achievementAtlas
        try render(AchievementAtlasCanvas(world:before,camera:camera,theme:.day,state:.idle),to:output.appendingPathComponent("before.png"),size:NSSize(width:1100,height:780))
        try store.updateAchievementAtlas{try $0.expandDomain(d.id)}
        try render(AchievementAtlasCanvas(world:store.achievementAtlas,camera:camera,theme:.day,state:.idle),to:output.appendingPathComponent("after.png"),size:NSSize(width:1100,height:780))
        for mode:AtlasThemeMode in [.day,.night] {
            var preferences=store.atlas;preferences.theme=mode;try store.saveAtlasPreferences(preferences)
            let suffix=mode == .day ? "day":"night"
            try render(MapView(store:store),to:output.appendingPathComponent("map-\(suffix).png"),size:NSSize(width:1000,height:650))
            try render(MenuBarPopoverContent(store:store,onSizeChange:{_ in}).padding(40),to:output.appendingPathComponent("panel-\(suffix).png"),size:NSSize(width:440,height:500))
        }
        for time in [0.0,1.5,3.0] {
            try render(AtlasAmbientView(world:before,camera:AtlasCamera(center:AtlasPoint(x:d.center.x,y:d.center.y-55),zoom:3),theme:.day,fixedTime:time),to:output.appendingPathComponent("smoke-\(time).png"),size:NSSize(width:260,height:260))
        }
    }
    @MainActor static func render<V:View>(_ view:V,to url:URL,size:NSSize) throws {
        let host=NSHostingView(rootView:view)
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;host.frame=NSRect(origin:.zero,size:size)
        RunLoop.main.run(until:Date().addingTimeInterval(0.4));host.layoutSubtreeIfNeeded()
        let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try bitmap.representation(using:.png,properties:[:])!.write(to:url)
        window.close()
    }
}

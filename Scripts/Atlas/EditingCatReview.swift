import AppKit
import SwiftUI
@main struct EditingCatReview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let output=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("EditingReview-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),automaticallyTick:false)
        let d=store.achievementAtlas.activeDomain
        var goal=UUID()
        try store.updateAchievementAtlas{goal=$0.addMilestone(title:"输出5个AI学习的视频",steps:15,kind:.pineTree,at:d.center,domain:d)}
        try store.addTask(title:"整理视频脚本",plannedSeconds:1500,domainID:d.id,milestoneID:goal)
        try store.addTask(title:"制作第一版视频",plannedSeconds:3600)
        store.isExpanded=true
        try render(IslandView(store:store,presentation:.menuBar).padding(40),to:output.appendingPathComponent("panel.png"),size:NSSize(width:440,height:570))
        try render(TaskEditForm(store:store,task:store.tasks[0],onClose:{}).frame(width:336).padding(24).background(AtlasUIColors(night:false).shell),to:output.appendingPathComponent("task-editor.png"),size:NSSize(width:384,height:240))
        try render(CatComparison(),to:output.appendingPathComponent("cat.png"),size:NSSize(width:800,height:510))
    }
    @MainActor static func render<V:View>(_ view:V,to url:URL,size:NSSize) throws {
        let hosting=NSHostingView(rootView:view)
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=hosting;hosting.frame=NSRect(origin:.zero,size:size)
        RunLoop.main.run(until:Date().addingTimeInterval(0.4));hosting.layoutSubtreeIfNeeded()
        let bitmap=hosting.bitmapImageRepForCachingDisplay(in:hosting.bounds)!
        hosting.cacheDisplay(in:hosting.bounds,to:bitmap)
        try bitmap.representation(using:.png,properties:[:])!.write(to:url)
        window.close()
    }
}

struct CatComparison:View {
    var body:some View {
        VStack(spacing:20){
            Text("面板实际尺寸").font(.system(size:15))
            HStack(spacing:28){
                AtlasTrackView(theme:.day,state:.focusing,progress:0.35).frame(width:334)
                AtlasTrackView(theme:.night,state:.focusing,progress:0.35).frame(width:334)
            }
            Text("驾驶舱细节 · 4 倍").font(.system(size:15))
            HStack(spacing:24){
                CatSaucerView(state:.idle,fixedTime:1,renderScale:4)
                CatSaucerView(state:.focusing,fixedTime:1,renderScale:4)
            }
        }.padding(28).frame(maxWidth:.infinity,maxHeight:.infinity).background(Theme.color(hex:0xEEE9DB))
    }
}

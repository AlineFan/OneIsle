import AppKit
import SwiftUI
@main struct AtlasRender {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let dataURL=URL(fileURLWithPath:CommandLine.arguments.count>2 ? CommandLine.arguments[2]:"/private/tmp/OneThingHIG18Render/data.json")
        try FileManager.default.createDirectory(at:dataURL.deletingLastPathComponent(),withIntermediateDirectories:true)
        try? FileManager.default.removeItem(at:dataURL)
        let store=try FocusStore(persistence:PersistenceManager(fileURL:dataURL),automaticallyTick:false)
        try store.updateAchievementAtlas { world in
            world.seedReferenceVillages()
            world.activeDomainID=world.domains[0].id
        }
        try store.updateAchievementAtlas{w in let d=w.activeDomain;w.addMilestone(title:"One Thing 1.0",steps:25,kind:.academyHall,at:d.center,domain:d)}
        try store.addTask(title:"AI Agent 核心架构梳理",plannedSeconds:3600,domainID:store.achievementAtlas.activeDomainID,milestoneID:store.achievementAtlas.milestones[0].id)
        try store.addTask(title:"整理产品设计笔记",plannedSeconds:1500)
        try store.addTask(title:"配置 Obsidian 自动复盘",plannedSeconds:1500)
        _=store.startTask(id:store.tasks[0].id)
        for theme in AtlasThemeMode.allCases {
            var prefs=store.atlas;prefs.theme=theme;try store.saveAtlasPreferences(prefs)
            try render(MapView(store:store).frame(width:880,height:560),to:folder.appendingPathComponent("map-\(theme.rawValue).png"),size:NSSize(width:880,height:560))
        }
        var prefs=store.atlas;prefs.theme = .day;try store.saveAtlasPreferences(prefs)
        try render(LittleCityDetailSheet(),to:folder.appendingPathComponent("details.png"),size:NSSize(width:1000,height:620))
        try render(AchievementAtlasCanvas(world:store.achievementAtlas,camera:AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:2.4),theme:.day,state:.focusing),to:folder.appendingPathComponent("closeup.png"),size:NSSize(width:1000,height:700))
        store.isExpanded=true
        try render(IslandView(store:store,presentation:.menuBar).padding(36),to:folder.appendingPathComponent("panel.png"),size:NSSize(width:440,height:520))
        store.interruptForFeedback()
        try render(IslandView(store:store,presentation:.menuBar).padding(30),to:folder.appendingPathComponent("panel-feedback.png"),size:NSSize(width:440,height:520))
        store.returnFromFeedback()
        prefs.theme = .night;try store.saveAtlasPreferences(prefs)
        try render(IslandView(store:store,presentation:.menuBar).padding(30),to:folder.appendingPathComponent("panel-night.png"),size:NSSize(width:440,height:520))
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

struct LittleCityDetailSheet:View {
    var body:some View {
        ZStack {
            Theme.color(hex:0xF4EDDD)
            VStack {
                Text("小屋 · 会馆 · 参考图树木").font(.system(size:22,weight:.medium)).padding(.top,24)
                Canvas {c,_ in
                    for (i,name) in ["longhouse","hall"].enumerated() {
                        LittleCityArt.draw(name,at:CGPoint(x:150+Double(i)*290,y:230),rotation:0,roof:AchievementAtlas.roofs[i],unit:55,context:&c)
                        c.draw(Text(["小屋","会馆 · 双层主厅与入口侧翼"][i]).font(.system(size:14)),at:CGPoint(x:150+Double(i)*290,y:265))
                    }
                    for (i,pine) in [true,false].enumerated(){
                        var t=c;t.translateBy(x:700+Double(i)*170,y:235);t.scaleBy(x:3,y:3)
                        RoughInkRenderer.tree(at:.zero,pine:pine,context:&t,palette:AtlasPalette(night:false),seed:71)
                        c.draw(Text(pine ? "松树":"橡树").font(.system(size:14)),at:CGPoint(x:700+Double(i)*170,y:265))
                    }
                }.frame(height:300)
                CatSaucerView(state:.focusing,fixedTime:1,renderScale:4).frame(width:260,height:190)
                Text("原生绘制 · 保留小猫驾驶员").font(.system(size:14)).padding(.bottom,20)
            }
        }
    }
}

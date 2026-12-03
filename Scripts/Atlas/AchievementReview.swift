import AppKit
import SwiftUI
@main struct AtlasRender {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let dataURL=URL(fileURLWithPath:CommandLine.arguments.count>2 ? CommandLine.arguments[2]:"/private/tmp/OneThingAtlas19Fixtures/data.json")
        try FileManager.default.createDirectory(at:dataURL.deletingLastPathComponent(),withIntermediateDirectories:true)
        try? FileManager.default.removeItem(at:dataURL)
        let store=try FocusStore(persistence:PersistenceManager(fileURL:dataURL),automaticallyTick:false)
        try store.updateAchievementAtlas { world in
            let d=world.activeDomain
            world.addMilestone(title:"完成产品原型",steps:10,kind:.pineTree,at:d.center,domain:d,completed:4)
            let records=["完成计时器，实现暂停与恢复","完成第一轮用户访谈并整理记录"]
            for (index,note) in records.enumerated() {
                let id=try world.recordAchievement(note)
                let kind:AchievementKind=index==0 ? .cottage:.oakTree
                var candidates:[AtlasPoint]=[]
                for x in -10..<10 {for y in -5..<5 {candidates.append(AtlasPoint(x:d.center.x+Double(x)*22,y:d.center.y+Double(y)*22))}}
                if let point=candidates.sorted(by:{$0.distance(to:d.center)<$1.distance(to:d.center)}).first(where:{world.achievementPlacementIssue(at:$0,kind:kind)==nil}) {
                    try world.placeAchievement(id,description:note,kind:kind,roof:AchievementAtlas.roofs[index],rotation:0,at:point)
                }
            }
            _=try world.recordAchievement("发布了第一篇产品介绍，准备种一棵纪念树")
        }
        try store.addTask(title:"整理下一阶段计划",plannedSeconds:1500)
        store.isExpanded=true
        for theme in AtlasThemeMode.allCases {
            var prefs=store.atlas;prefs.theme=theme;try store.saveAtlasPreferences(prefs)
            try render(MapView(store:store).frame(width:880,height:560),to:folder.appendingPathComponent("map-\(theme.rawValue).png"),size:NSSize(width:880,height:560))
        }
        var prefs=store.atlas;prefs.theme = .day;try store.saveAtlasPreferences(prefs)
        try render(FestivalReview(),to:folder.appendingPathComponent("milestone-trees.png"),size:NSSize(width:900,height:460))
        try render(AchievementAtlasCanvas(world:store.achievementAtlas,camera:AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:2.4),theme:.day,state:.idle),to:folder.appendingPathComponent("closeup.png"),size:NSSize(width:1000,height:700))
        store.isExpanded=true
        try render(IslandView(store:store,presentation:.menuBar).padding(36),to:folder.appendingPathComponent("panel.png"),size:NSSize(width:440,height:520))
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

struct FestivalReview:View {
    var body:some View {
        ZStack {
            Theme.color(hex:0xF4EDDD)
            VStack(spacing:18){
                Text("里程碑 · 彩旗与节庆装饰的纪念树").font(.system(size:22,weight:.medium))
                Canvas {context,_ in
                    for (i,progress) in [0.0,0.4,1.0].enumerated(){
                        var c=context;c.translateBy(x:150+Double(i)*300,y:180);c.scaleBy(x:2.5,y:2.5)
                        FestivalMilestoneArt.draw(at:.zero,progress:progress,highlighted:false,context:&c,palette:AtlasPalette(night:false))
                        context.draw(Text(["启程 · 0/10","进行中 · 4/10","已达成 · 10/10"][i]).font(.system(size:14)),at:CGPoint(x:150+Double(i)*300,y:235))
                    }
                }.frame(height:270)
                AtlasDescriptionCard(title:"完成第一轮用户访谈",text:"访谈了 5 位用户，整理出 3 个优先解决的问题。").frame(width:330)
            }.padding(28)
        }
    }
}

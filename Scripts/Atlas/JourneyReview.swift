import AppKit
import SwiftUI
@main struct JourneyRender {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("JourneyReview-\(UUID()).json")
        defer {try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),automaticallyTick:false)
        try store.updateAchievementAtlas { w in
            let domains=w.domains
            for (i,d) in domains.enumerated() {
                w.addMilestone(title:["发布第一个版本","完成产品原型","读完一本书"][i],steps:10,kind:.pineTree,at:d.center,domain:d,completed:i==0 ? 3:0)
            }
            w.activeDomainID=domains[0].id
        }
        for theme in AtlasThemeMode.allCases {
            try render(AchievementAtlasCanvas(world:store.achievementAtlas,camera:AtlasCamera(center:AtlasPoint(x:0,y:0),zoom:0.9),theme:theme,state:.idle),to:folder.appendingPathComponent("journey-\(theme.rawValue).png"),size:NSSize(width:1200,height:800))
        }
        try render(MapView(store:store).frame(width:1000,height:700),to:folder.appendingPathComponent("map-panel.png"),size:NSSize(width:1000,height:700))
        try store.updateAchievementAtlas{_=$0.expand(name:"AI agent构建",accent:0x7FA372)}
        try render(AchievementAtlasCanvas(world:store.achievementAtlas,camera:AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:1.1),theme:.day,state:.idle),to:folder.appendingPathComponent("empty-domain.png"),size:NSSize(width:880,height:560))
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

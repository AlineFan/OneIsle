import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class LocalizationTests:XCTestCase {
    func testCatalogsCoverEveryInterfaceKeyAndMatchPlaceholders() throws {
        func catalog(_ language:InterfaceLanguage)throws->[String:String] {
            let url=try XCTUnwrap(Localization.bundles[language]?.url(forResource:"Localizable",withExtension:"strings"))
            return try XCTUnwrap(PropertyListSerialization.propertyList(from:Data(contentsOf:url),format:nil) as? [String:String])
        }
        let chinese=try catalog(.chinese),english=try catalog(.english)
        XCTAssertEqual(Set(chinese.keys),Set(english.keys))
        let pattern=try NSRegularExpression(pattern:"\\{[0-9]+\\}")
        func placeholders(_ value:String)->[String] {pattern.matches(in:value,range:NSRange(value.startIndex...,in:value)).map{(value as NSString).substring(with:$0.range)}.sorted()}
        for (key,value) in english {
            XCTAssertFalse(value.isEmpty,key)
            XCTAssertNil(value.range(of:"[\\p{Han}]",options:.regularExpression),key)
            XCTAssertEqual(placeholders(key),placeholders(value),key)
            XCTAssertEqual(Localization.text(key,language:.chinese),chinese[key])
            XCTAssertEqual(Localization.text(key,language:.english),value)
        }
        let source=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/OneThingCore")
        let calls=try NSRegularExpression(pattern:#"\bL\("((?:[^"\\]|\\.)*)""#)
        for file in try FileManager.default.contentsOfDirectory(at:source,includingPropertiesForKeys:nil) where file.pathExtension=="swift" {
            let text=try String(contentsOf:file,encoding:.utf8)
            for match in calls.matches(in:text,range:NSRange(text.startIndex...,in:text)) {
                let raw=(text as NSString).substring(with:match.range(at:1))
                let key=try JSONDecoder().decode(String.self,from:Data(("\""+raw+"\"").utf8))
                XCTAssertNotNil(english[key],"Missing translation in \(file.lastPathComponent): \(key)")
            }
        }
    }

    func testLanguageChoicePersistsAndUserTextIsNotTranslatedOrInterpolatedAgain() throws {
        let suite="OneIsle-language-test-\(UUID())",defaults=try XCTUnwrap(UserDefaults(suiteName:suite))
        defer{defaults.removePersistentDomain(forName:suite)}
        let preferences=AppLanguage(defaults:defaults)
        XCTAssertEqual(preferences.language,.chinese)
        preferences.language = .english
        XCTAssertEqual(AppLanguage(defaults:defaults).language,.english)
        let name="领域 {1} 100% \"🌲\""
        XCTAssertEqual(Localization.text("里程碑 · {0}",arguments:[name],language:.english),"Milestone · "+name)
        XCTAssertEqual(Localization.text("目标 · {0}/{1} 步",arguments:[3,15],language:.english),"Goal · 3/15 steps")
    }

    @MainActor func testSwitchUpdatesMapCacheAndAppKitWithoutMutatingFocusOrStoredNames() throws {
        _ = NSApplication.shared
        let old=AppLanguage.shared.language;defer{AppLanguage.shared.language=old}
        AppLanguage.shared.language = .chinese
        let session=try IslandPreviewSession(initialState:.focusing,expanded:true),store=session.store
        let controller=AtlasSettingsController(store:store)
        withExtendedLifetime(controller) {
            XCTAssertTrue(NSApp.windows.contains{$0.title=="OneIsle · 设置"})
        }
        let world=store.achievementAtlas,task=store.activeTask,elapsed=store.elapsedSeconds
        var cache=AtlasBridgeCache()
        XCTAssertNotNil(try cache.update(world:world,history:[],theme:.day))
        XCTAssertNil(try cache.update(world:world,history:[],theme:.day))
        AppLanguage.shared.language = .english
        XCTAssertTrue(NSApp.windows.contains{$0.title=="OneIsle · Settings"})
        let json=try XCTUnwrap(cache.update(world:world,history:[],theme:.day))
        let payload=try JSONDecoder().decode(AtlasBridgeWorld.self,from:Data(json.utf8))
        XCTAssertEqual(payload.originTitle,"Starting point")
        XCTAssertEqual(payload.domains.map(\.name),world.domains.map(\.name))
        XCTAssertNil(try cache.update(world:world,history:[],theme:.day))
        XCTAssertEqual(ApplicationMenu.make().items[0].submenu?.items[0].title,"Quit OneIsle")
        XCTAssertEqual(store.achievementAtlas,world);XCTAssertEqual(store.activeTask,task);XCTAssertEqual(store.elapsedSeconds,elapsed)
        XCTAssertEqual(AchievementKind.cottage.title,"Cottage")
        XCTAssertEqual(AchievementKind.academyHall.title,"Town hall")
        AppLanguage.shared.language = .chinese
        XCTAssertEqual(AchievementKind.cottage.title,"小屋")
    }

    @MainActor func testLiveLanguageChangeKeepsAchievementDraftInSmallMapWindow() async throws {
        _ = NSApplication.shared
        let old=AppLanguage.shared.language;defer{AppLanguage.shared.language=old}
        AppLanguage.shared.language = .chinese
        let session=try IslandPreviewSession(initialState:.idle,expanded:true),store=session.store
        var id=UUID()
        try store.updateAchievementAtlas {world in
            id=try world.recordAchievement("我的新成绩")
            try world.editAchievement(id,description:"我的新成绩",kind:.cottage,roof:AchievementAtlas.roofs[0])
        }
        let saved=store.achievementAtlas
        store.requestAchievementPlacement(id)
        let host=NSHostingView(rootView:MapView(store:store))
        let window=NSWindow(contentRect:NSRect(x:-3000,y:0,width:760,height:512),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
        defer{window.close()}
        try await Task.sleep(for:.milliseconds(500));host.layoutSubtreeIfNeeded()
        func editor(_ view:NSView)->NSTextView? {
            if let text=view as? NSTextView{return text}
            return view.subviews.compactMap{editor($0)}.first
        }
        let field=try XCTUnwrap(editor(host))
        field.insertText("，未保存的补充",replacementRange:NSRange(location:field.string.utf16.count,length:0))
        let draft=field.string
        for language in InterfaceLanguage.allCases {
            AppLanguage.shared.language=language
            try await Task.sleep(for:.milliseconds(250));host.layoutSubtreeIfNeeded()
            XCTAssertTrue(editor(host) === field,"Changing language must preserve the editor and draft")
            XCTAssertEqual(field.string,draft)
            XCTAssertEqual(store.achievementAtlas,saved)
            if let path=ProcessInfo.processInfo.environment["PANEL_CAPTURE"] {
                let url=URL(fileURLWithPath:path);try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
                let bitmap=try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds));host.cacheDisplay(in:host.bounds,to:bitmap)
                try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:url.appendingPathComponent("map-small-\(language.rawValue).png"))
            }
        }
    }

    @MainActor func testRewardLabelsFitFourColumnsInBothLanguagesAndThemes() async throws {
        _ = NSApplication.shared
        let old=AppLanguage.shared.language;defer{AppLanguage.shared.language=old}
        for language in InterfaceLanguage.allCases {for night in [false,true] {for kind in [AchievementKind.pineTree,.cottage,.festivalTree] {for compact in [false,true] {
            AppLanguage.shared.language=language
            let root=AtlasRewardPicker(selection:.constant(kind),focus:false,night:night,roof:AchievementAtlas.roofs[0],previewHeight:compact ? 24:52)
                .frame(width:316).padding(14).background(night ? Color.black:Color.white).fixedSize()
            let host=NSHostingView(rootView:root)
            let window=NSWindow(contentRect:NSRect(x:-3000,y:0,width:344,height:400),styleMask:.borderless,backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false;window.contentView=host;window.orderFront(nil)
            defer{window.close()}
            try await Task.sleep(for:.milliseconds(100));host.layoutSubtreeIfNeeded()
            let size=host.fittingSize
            XCTAssertEqual(size.width,344,accuracy:1)
            XCTAssertLessThanOrEqual(size.height,compact ? 250:335)
            window.setContentSize(size);host.layoutSubtreeIfNeeded()
            if let path=ProcessInfo.processInfo.environment["PANEL_CAPTURE"] {
                let directory=URL(fileURLWithPath:path);try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                let bitmap=try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in:host.bounds));host.cacheDisplay(in:host.bounds,to:bitmap)
                try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:directory.appendingPathComponent("picker-\(language.rawValue)-\(night)-\(kind.rawValue)-\(compact).png"))
            }
        }}}}
    }
}

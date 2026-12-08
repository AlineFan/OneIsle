import AppKit
import SwiftUI

@MainActor
final class AtlasSettingsController {
    private let window:NSWindow
    init(store:FocusStore){
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:440,height:360),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title=L("OneIsle · 设置");window.isReleasedWhenClosed=false
        window.contentView=NSHostingView(rootView:AtlasSettingsView(store:store));window.center()
        NotificationCenter.default.addObserver(self,selector:#selector(updateTitle),name:AppLanguage.changed,object:nil)
    }
    deinit {NotificationCenter.default.removeObserver(self)}
    @objc private func updateTitle(){window.title=L("OneIsle · 设置")}
    func show(){NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)}
}
struct AtlasSettingsView:View {
    @Bindable var store:FocusStore
    @State private var message:String?
    private var vaultURL:URL? {
        guard let bookmark=store.atlas.vaultBookmark else{return nil}
        var stale=false
        return try? URL(resolvingBookmarkData:bookmark,options:[.withSecurityScope],relativeTo:nil,bookmarkDataIsStale:&stale)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:24) {
            HStack {
                Text(L("界面语言"))
                Spacer()
                Picker(L("界面语言"),selection:Binding(get:{AppLanguage.shared.language},set:{AppLanguage.shared.language=$0})) {
                    ForEach(InterfaceLanguage.allCases,id:\.self){language in Text(language.title).tag(language)}
                }.labelsHidden().pickerStyle(.segmented).frame(width:180)
            }
            HStack(spacing:16){
                AtlasIconButton(L("白昼"),symbol:"sun.max",primary:store.atlas.theme == .day){save{$0.theme = .day}}
                AtlasIconButton(L("月夜"),symbol:"moon",primary:store.atlas.theme == .night){save{$0.theme = .night}}
                Spacer()
                AtlasIconButton(store.atlas.muted ? L("取消静音"):L("静音"),symbol:store.atlas.muted ? "speaker.slash":"speaker.wave.2"){save{$0.muted.toggle()}}
            }
            VStack(alignment:.leading,spacing:12){
                HStack {
                    Image(systemName:"folder").foregroundStyle(.secondary)
                    Text(vaultURL?.lastPathComponent ?? "Obsidian").lineLimit(1)
                    Spacer()
                    AtlasIconButton(L("选择"),symbol:"folder.badge.plus"){selectVault()}
                    if store.atlas.vaultBookmark != nil {AtlasIconButton(L("断开"),symbol:"xmark"){save{$0.vaultBookmark=nil}}}
                }
                if let url=vaultURL {Text(url.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(2)}
                HStack {
                    Toggle(isOn:Binding(get:{store.atlas.dailyExport},set:{value in save{$0.dailyExport=value}})){Image(systemName:"calendar")}
                        .toggleStyle(.switch).fixedSize().help(L("按日期归档")).accessibilityLabel(L("按日期归档"))
                    Text(store.atlas.dailyExport ? "YYYY-MM-DD.md":"FocusLog.md").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    AtlasIconButton(L("导出"),symbol:"square.and.arrow.up"){
                        do{try store.exportHistoryToObsidian();message=store.inlineMessage ?? L("已导出")}catch{message=error.localizedDescription}
                    }.disabled(store.atlas.vaultBookmark == nil || store.history.isEmpty)
                    if !store.pendingExports.isEmpty {AtlasIconButton(L("重试"),symbol:"arrow.clockwise",badge:store.pendingExports.count){store.retryExports();message=store.inlineMessage ?? L("已写入")}.disabled(store.atlas.vaultBookmark == nil)}
                }
            }
            if let message {Text(message).font(.caption).foregroundStyle(.secondary)}
            Spacer(minLength:0)
        }.padding(24).frame(width:440,height:360)
            .background(Theme.color(hex:store.atlas.theme == .night ? 0x161B23:0xFAFAF7))
            .environment(\.colorScheme,store.atlas.theme == .night ? .dark:.light)
            .environment(\.locale,AppLanguage.shared.language.locale)
    }

    private func save(_ edit:(inout AtlasPreferences)->Void) {do{var p=store.atlas;edit(&p);try store.saveAtlasPreferences(p);message=nil}catch{message=error.localizedDescription}}
    private func selectVault(){
        let panel=NSOpenPanel();panel.canChooseDirectories=true;panel.canChooseFiles=false;panel.allowsMultipleSelection=false;panel.prompt=L("选择")
        guard panel.runModal() == .OK,let url=panel.url else{return}
        do{
            let bookmark=try url.bookmarkData(options:.withSecurityScope,includingResourceValuesForKeys:nil,relativeTo:nil)
            var preferences=store.atlas;preferences.vaultBookmark=bookmark
            try store.saveAtlasPreferences(preferences)
            store.retryExports();message=store.inlineMessage
        }catch{message=error.localizedDescription}
    }
}

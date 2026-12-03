import AppKit
import SwiftUI

@MainActor
final class AtlasSettingsController {
    private let window:NSWindow
    init(store:FocusStore){
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:400,height:280),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title="One Thing · 设置";window.isReleasedWhenClosed=false
        window.contentView=NSHostingView(rootView:AtlasSettingsView(store:store));window.center()
    }
    func show(){NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)}
}
struct AtlasSettingsView:View {
    @Bindable var store:FocusStore
    @State private var error:String?
    var body:some View {
        Form {
            Picker("地图主题",selection:Binding(get:{store.atlas.theme},set:{theme in save{ $0.theme=theme }})) {
                Text("白昼").tag(AtlasThemeMode.day);Text("月夜").tag(AtlasThemeMode.night)
            }
            Section("Obsidian") {
                Button(store.atlas.vaultBookmark == nil ? "选择本地库…":"重新选择本地库…"){selectVault()}
                Toggle("按日期分别归档",isOn:Binding(get:{store.atlas.dailyExport},set:{value in save{$0.dailyExport=value}}))
                if store.atlas.vaultBookmark != nil {
                    Text("已连接本地库").font(.caption).foregroundStyle(.secondary)
                    Button("重试待导出记录（\(store.pendingExports.count)）"){store.retryExports();error=store.inlineMessage}.disabled(store.pendingExports.isEmpty)
                }
            }
            if let error {Text(error).font(.caption).foregroundStyle(.red)}
        }.formStyle(.grouped).padding(8).frame(width:400,height:280)
    }
    private func save(_ edit:(inout AtlasPreferences)->Void) {do{var p=store.atlas;edit(&p);try store.saveAtlasPreferences(p);error=nil}catch{self.error=error.localizedDescription}}
    private func selectVault(){
        let panel=NSOpenPanel();panel.canChooseDirectories=true;panel.canChooseFiles=false;panel.allowsMultipleSelection=false;panel.prompt="选择库"
        guard panel.runModal() == .OK,let url=panel.url else{return}
        do{let bookmark=try url.bookmarkData(options:.withSecurityScope,includingResourceValuesForKeys:nil,relativeTo:nil);save{$0.vaultBookmark=bookmark};store.retryExports()}
        catch{self.error=error.localizedDescription}
    }
}

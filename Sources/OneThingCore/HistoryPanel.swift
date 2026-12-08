import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct HistoryPanel:View {
    @Bindable var store:FocusStore
    @State private var deleting:Set<UUID>=[]
    @State private var deletionName=""
    @State private var confirmDelete=false
    @State private var editing:UUID?
    @State private var title=""
    @State private var notes=""
    @State private var notesFocused=false
    @State private var message:String?
    private var colors:AtlasUIColors {AtlasUIColors(night:store.atlas.theme == .night)}
    var body:some View {
        VStack(spacing:0){
            HStack(spacing:6){
                Spacer()
                AtlasIconButton(L("导出"),symbol:"square.and.arrow.up",size:24){export(store.history)}.disabled(store.history.isEmpty)
                AtlasIconButton(L("删除"),symbol:"trash",destructive:true,size:24){requestDelete(Set(store.history.map(\.id)),name:L("全部历史记录（{0} 条）", store.history.count))}.disabled(store.history.isEmpty)
                AtlasIconButton(L("Obsidian 设置"),symbol:"gearshape",size:24){store.showSettings()}
            }.padding(.horizontal,10).padding(.vertical,5)
            if let message {Text(message).font(.system(size:10.5)).foregroundStyle(colors.secondary).padding(.horizontal,10)}
            if let editing {
                VStack(spacing:8){
                    TextField(L("名称"),text:$title).textFieldStyle(.roundedBorder).accessibilityLabel(L("记录名称"))
                    PlainTextEditor(text:$notes,isFocused:$notesFocused,label:L("复盘内容")).frame(height:70).modifier(AtlasCard(radius:9))
                    HStack{Spacer();AtlasIconButton(L("取消"),symbol:"xmark",size:24){self.editing=nil}
                        AtlasIconButton(L("保存"),symbol:"checkmark",primary:true,size:24){perform{try store.editHistory(editing,title:title,notes:notes);self.editing=nil}}.disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
                }.padding(10)
                Spacer(minLength:0)
            } else {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0){
                        if store.history.isEmpty {Image(systemName:"clock").font(.system(size:24,weight:.light)).foregroundStyle(colors.secondary).frame(maxWidth:.infinity).padding(20).accessibilityLabel(L("暂无完成记录"))}
                        ForEach(store.history){record in
                            VStack(alignment:.leading,spacing:4){
                                HStack(spacing:6){
                                    AtlasOutcomeBadge(outcome:record.outcome ?? .completedOnTime)
                                    Text(record.task.title).font(.system(size:12,weight:.medium)).lineLimit(1).help(record.task.title)
                                    Spacer(minLength:0)
                                    Menu {
                                        Button(L("编辑"),systemImage:"pencil"){editing=record.id;title=record.task.title;notes=record.notes;message=nil}
                                        Button(L("导出"),systemImage:"square.and.arrow.up"){export([record])}
                                        Button(L("删除"),systemImage:"trash",role:.destructive){requestDelete([record.id],name:record.task.title)}
                                    } label:{Image(systemName:"ellipsis").frame(width:24,height:24)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("记录操作")).accessibilityLabel(L("{0} · 记录操作", record.task.title))
                                }
                                Text("\(record.endedAt.formatted(.dateTime.year().month().day().hour().minute().locale(AppLanguage.shared.language.locale))) · \(max(1,Int(ceil(record.focusedSeconds/60))))m").font(.system(size:10)).foregroundStyle(colors.tertiary)
                                if !record.notes.isEmpty {Text(record.notes).font(.system(size:11.5)).foregroundStyle(colors.secondary).lineSpacing(3)}
                            }.padding(.horizontal,11).padding(.vertical,7)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
        }.frame(maxHeight:.infinity)
            .alert(L("确认删除？"),isPresented:$confirmDelete){
                Button(L("取消"),role:.cancel){}
                Button(L("删除"),role:.destructive){perform{try store.deleteHistory(deleting);if let editing,deleting.contains(editing){self.editing=nil}}}
            } message:{Text(deletionName)}
    }
    private func requestDelete(_ ids:Set<UUID>,name:String){deleting=ids;deletionName=name;confirmDelete=true}
    private func perform(_ action:()throws->Void){do{message=nil;try action()}catch{message=error.localizedDescription}}
    private func export(_ records:[FocusRecord]){
        let panel=NSSavePanel();panel.allowedContentTypes=[UTType(filenameExtension:"md") ?? .plainText]
        panel.nameFieldStringValue="OneIsle-History.md";panel.prompt=L("导出")
        guard panel.runModal() == .OK,let url=panel.url else{return}
        perform{try HistoryMarkdown.write(records,to:url);message=L("已导出")}
    }
}

enum HistoryMarkdown {
    static func write(_ records:[FocusRecord],to url:URL) throws {
        let content=L("# OneIsle · 专注记录\n")+records.sorted{$0.endedAt<$1.endedAt}.map{ObsidianExporter.markdown($0)}.joined(separator:"\n")+"\n"
        try content.write(to:url,atomically:true,encoding:.utf8)
    }
}

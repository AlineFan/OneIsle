import SwiftUI

enum PanelTab:CaseIterable {
    case map,todo,milestones,history
    var title:String {switch self {case .map:return L("舆图");case .todo:return L("待办");case .milestones:return L("目标与里程碑");case .history:return L("历史")}}
    var symbol:String {switch self {case .map:return "map";case .todo:return "checklist";case .milestones:return "flag";case .history:return "clock"}}
}

enum PanelTimer {
    static func text(seconds:Int,overtime:Bool=false)->String {
        let value=max(0,seconds),hours=value/3600,minutes=value%3600/60
        let time=hours>0 ? String(format:"%d:%02d:%02d",hours,minutes,value%60):String(format:"%02d:%02d",minutes,value%60)
        return (overtime ? "+":"")+time
    }
}

struct PanelReviewButtonStyle:ButtonStyle {
    let colors:AtlasUIColors
    var fill:Color?=nil
    var height:CGFloat=28
    var fontSize:CGFloat=12.5
    var weight:Font.Weight = .medium
    @State private var hovered=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:fontSize,weight:weight))
            .foregroundStyle(fill == nil ? (hovered ? colors.text:colors.secondary):.white)
            .padding(.horizontal,fill == nil ? 0:14).frame(height:height)
            .background(fill ?? .clear,in:Capsule()).contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7:1).onHover{hovered=$0}
    }
}

struct PanelActionStyle:ButtonStyle {
    let tint:Color
    let fill:Color
    let quiet:Bool
    let danger:Color
    @State private var hovered=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.foregroundStyle(quiet && hovered ? danger:tint)
            .background(quiet ? (hovered ? danger.opacity(0.1):.clear):fill,in:Circle())
            .opacity(configuration.isPressed ? 0.65:1)
            .contentShape(Circle()).onHover{hovered=$0}
    }
}

// The prototype calls both goals and milestones “milestones”. Keep the app's
// existing distinction: focus advances goals; checkpoints are completed manually.
struct PanelMilestonesView:View {
    @Bindable var store:FocusStore
    @State private var editing:AtlasEntity?
    @State private var title=""
    @State private var steps=15
    @State private var deleting:AtlasEntity?
    @State private var showDelete=false
    @State private var error:String?
    private var colors:AtlasUIColors {AtlasUIColors(night:store.atlas.theme == .night)}
    private var goals:[DomainMilestone] {store.achievementAtlas.milestones.filter{$0.domainID==store.achievementAtlas.activeDomainID}}
    private var checkpoints:[AtlasCheckpoint] {store.achievementAtlas.checkpoints.filter{$0.domainID==store.achievementAtlas.activeDomainID}}
    var body:some View {
        VStack(spacing:0){
            if let editing {
                VStack(alignment:.leading,spacing:10){
                    TextField(L("名称"),text:$title).textFieldStyle(.roundedBorder).accessibilityLabel(L("编辑名称")).onSubmit(save)
                    if editing.kind == .milestone {
                        Stepper(L("目标 {0} 步", steps),value:$steps,in:max(1,goals.first{$0.id==editing.id}?.completedSteps ?? 0)...10000).font(.system(size:12))
                    }
                    HStack{Spacer();icon(L("取消"),"xmark"){self.editing=nil};icon(L("保存"),"checkmark",action:save).disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
                }.padding(12)
            } else {
                HStack{Spacer();icon(L("在地图中添加"),"plus"){store.showAtlas()}}.padding(.horizontal,10).padding(.top,5)
                ScrollView {
                    VStack(spacing:0){
                        if goals.isEmpty && checkpoints.isEmpty {Image(systemName:"flag").font(.system(size:24,weight:.light)).foregroundStyle(colors.secondary).padding(20).accessibilityLabel(L("暂无目标或里程碑"))}
                        ForEach(goals){goal in
                            row(title:goal.title,symbol:"flag",detail:"\(goal.completedSteps)/\(goal.targetSteps)",entity:AtlasEntity(kind:.milestone,id:goal.id))
                        }
                        ForEach(checkpoints){checkpoint in
                            HStack(spacing:0){
                                Button {perform{try store.updateAchievementAtlas{world in if let i=world.checkpoints.firstIndex(where:{$0.id==checkpoint.id}) {world.checkpoints[i].completed.toggle()}}}} label:{Image(systemName:checkpoint.completed ? "checkmark.circle.fill":"circle").foregroundStyle(checkpoint.completed ? colors.sage:colors.secondary).frame(width:28,height:32)}
                                    .buttonStyle(.plain).help(checkpoint.completed ? L("撤销完成"):L("完成")).accessibilityLabel(checkpoint.completed ? L("撤销完成"):L("完成"))
                                row(title:checkpoint.title,symbol:nil,detail:"",entity:AtlasEntity(kind:.checkpoint,id:checkpoint.id))
                            }.padding(.leading,4)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
            if let error {Text(error).font(.system(size:10)).foregroundStyle(colors.red).padding(8)}
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            .onChange(of:store.achievementAtlas.activeDomainID){_,_ in editing=nil;deleting=nil;showDelete=false;error=nil}
            .alert(L("确认删除？"),isPresented:$showDelete){Button(L("取消"),role:.cancel){};Button(L("删除"),role:.destructive,action:delete)} message:{Text(deleting.flatMap{store.achievementAtlas.description(for:$0)?.title} ?? "")}
    }
    private func row(title:String,symbol:String?,detail:String,entity:AtlasEntity)->some View {
        HStack(spacing:7){
            if let symbol {Image(systemName:symbol).foregroundStyle(colors.sage)}
            Text(title).font(.system(size:12)).lineLimit(1).help(title)
            Spacer(minLength:0)
            Text(detail).font(.system(size:10)).monospacedDigit().foregroundStyle(colors.secondary)
            icon(L("编辑"),"pencil"){edit(entity)}
        }.padding(.horizontal,10).frame(height:36).contentShape(Rectangle())
            .contextMenu{Button(L("编辑")){edit(entity)};Button(L("删除"),role:.destructive){deleting=entity;showDelete=true}}
    }
    private func icon(_ title:String,_ symbol:String,action:@escaping()->Void)->some View {
        Button(action:action){Image(systemName:symbol).font(.system(size:11)).frame(width:24,height:24)}.buttonStyle(.plain).foregroundStyle(colors.secondary).help(title).accessibilityLabel(title)
    }
    private func edit(_ entity:AtlasEntity){
        title=store.achievementAtlas.description(for:entity)?.title ?? ""
        steps=goals.first{$0.id==entity.id}?.targetSteps ?? 15
        editing=entity;error=nil
    }
    private func save(){
        guard let editing else{return}
        perform {
            if editing.kind == .milestone {try store.updateAtlasGoal(editing.id,title:title,targetSteps:steps)}
            else if let checkpoint=checkpoints.first(where:{$0.id==editing.id}) {try store.updateAchievementAtlas{try $0.saveCheckpoint(id:checkpoint.id,title:title,at:checkpoint.position,domainID:checkpoint.domainID)}}
            else {throw FocusError.invalidGoal}
            self.editing=nil
        }
    }
    private func delete(){
        guard let deleting else{return}
        perform {
            if deleting.kind == .milestone {try store.deleteAtlasGoal(deleting.id)}
            else {try store.updateAchievementAtlas{$0.checkpoints.removeAll{$0.id==deleting.id}}}
            self.deleting=nil
        }
    }
    private func perform(_ operation:()throws->Void){do {try operation();error=nil}catch{self.error=error.localizedDescription}}
}

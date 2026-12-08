import SwiftUI

struct TaskEditForm:View {
    @Bindable var store:FocusStore
    let onClose:()->Void
    @State private var draft:FocusTask
    @State private var minutes:Double
    @State private var error:String?
    init(store:FocusStore,task:FocusTask,onClose:@escaping()->Void){
        self.store=store;self.onClose=onClose
        _draft=State(initialValue:task);_minutes=State(initialValue:Double(task.plannedSeconds)/60)
    }
    private var colors:AtlasUIColors {AtlasUIColors(night:store.atlas.theme == .night)}
    private var bindingTitle:String {
        if let m=store.achievementAtlas.milestones.first(where:{$0.id==(draft.milestoneID ?? draft.goalID)}) {return m.title}
        return store.achievementAtlas.domains.first{$0.id==draft.domainID}?.name ?? L("不绑定目标")
    }
    private var canSave:Bool {
        !draft.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && minutes.isFinite && minutes>=1.0/60 && minutes<Double(Int.max/60)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            TextField(L("待办名称"),text:$draft.title).textFieldStyle(.roundedBorder).accessibilityLabel(L("编辑待办名称"))
            HStack {
                Image(systemName:"timer").accessibilityHidden(true)
                TextField(L("分钟"),value:$minutes,format:.number).textFieldStyle(.roundedBorder).frame(width:70).accessibilityLabel(L("编辑预计分钟"))
                Text("min").foregroundStyle(colors.secondary);Spacer()
            }
            Menu {
                Button(L("不绑定目标")){bind(domain:nil,milestone:nil)}
                ForEach(store.achievementAtlas.domains){d in
                    Section(d.name){
                        Button(L("仅绑定领域")){bind(domain:d.id,milestone:nil)}
                        ForEach(store.achievementAtlas.milestones.filter{$0.domainID==d.id}){m in
                            Button("\(m.title) · \(m.completedSteps)/\(m.targetSteps)"){bind(domain:d.id,milestone:m.id)}
                        }
                    }
                }
            } label:{Label(bindingTitle,systemImage:"flag").lineLimit(1)}.menuStyle(.borderlessButton).accessibilityLabel(L("编辑目标绑定"))
            if let error {Text(error).font(.system(size:10.5)).foregroundStyle(colors.red)}
            HStack {
                Spacer();AtlasIconButton(L("取消"),symbol:"xmark",action:onClose)
                AtlasIconButton(L("保存"),symbol:"checkmark",primary:true,action:save).disabled(!canSave)
            }
        }.font(.system(size:12)).padding(12)
    }
    private func bind(domain:UUID?,milestone:UUID?){draft.domainID=domain;draft.milestoneID=milestone;draft.goalID=nil}
    private func save(){
        guard canSave else{return}
        do {
            try store.updateTask(id:draft.id,title:draft.title,plannedSeconds:Int((minutes*60).rounded()),goalID:draft.goalID,domainID:draft.domainID,milestoneID:draft.milestoneID)
            onClose()
        } catch {self.error=error.localizedDescription}
    }
}

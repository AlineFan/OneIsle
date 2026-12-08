import AppKit
import SwiftUI

@MainActor
final class MapWindowController:NSObject,NSWindowDelegate {
    private let window:NSWindow
    private let store:FocusStore
    init(store:FocusStore){
        self.store=store
        let screen=NSScreen.main?.visibleFrame.size ?? CGSize(width:1280,height:850)
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:min(880,screen.width-40),height:min(560,screen.height-40)),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        super.init()
        window.title="OneIsle";window.minSize=CGSize(width:760,height:540);window.isReleasedWhenClosed=false;window.delegate=self
        window.contentView=NSHostingView(rootView:MapView(store:store,onClose:{[weak self] in self?.close()}))
        window.center()
    }
    func show(){store.isAtlasPresented=true;NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)}
    private func close(){window.orderOut(nil);store.isAtlasPresented=false}
    func windowWillClose(_ notification:Notification){store.isAtlasPresented=false}
}

struct MapView:View {
    @Bindable var store:FocusStore
    var onClose:()->Void = {}
    @State private var camera=AtlasCamera(center:AtlasPoint(x:15,y:30),zoom:1.05)
    @State private var selected:AtlasEntity?
    @State private var hovered:AtlasEntity?
    @State private var pointer:CGPoint?
    @State private var form:Form?
    @State private var achievementID:UUID?
    @State private var description=""
    @State private var artwork:AchievementKind = .pineTree
    @State private var descriptionFocused=false
    @State private var roof:UInt32=0xC4523A
    @State private var rotation=0
    @State private var editingMilestoneID:UUID?
    @State private var milestoneTitle=""
    @State private var milestoneSteps=15
    @State private var placing=false
    @State private var placingMilestone=false
    @State private var deletingDomain:UUID?
    @State private var confirmDelete=false
    @State private var renamingDomain:UUID?
    @State private var domainName=""
    @State private var showRename=false
    @State private var toast:String?
    @State private var viewportSize=CGSize(width:880,height:560)
    enum Form {case achievement,milestone,checkpoint}
    @State private var checkpointID:UUID?
    @State private var placingCheckpoint=false
    private var colors:AtlasUIColors {AtlasUIColors(night:store.atlas.theme == .night)}
    private var editingPlaced:Bool {store.achievementAtlas.achievements.contains{$0.id==achievementID && $0.isPlaced}}
    private var pending:[MapAchievement] {store.achievementAtlas.pendingAchievements}
    private var focusRewards:[MapAchievement] {pending.filter(\.isFocusReward)}
    private var manualRewards:[MapAchievement] {pending.filter{!$0.isFocusReward}}
    private var isFocusReward:Bool {store.achievementAtlas.achievements.first{$0.id==achievementID}?.isFocusReward ?? false}
    var body:some View {
        GeometryReader {geometry in
            ZStack(alignment:.topLeading){
                LittleCityAtlasWebView(world:store.achievementAtlas,history:store.history,theme:store.atlas.theme,camera:camera,muted:store.atlas.muted,placing:placing,onEvent:handleWebEvent)
                HStack{leftToolbar;Spacer(minLength:8);rightToolbar}.padding(12)
                if placing {placementBanner.frame(maxWidth:.infinity).padding(.top,53)}
                VStack{Spacer();domainDock.padding(.bottom,12)}.frame(maxWidth:.infinity)
                if let form {VStack(spacing:0){editor(form);Spacer(minLength:0)}.frame(width:form == .achievement ? 344:286,height:max(100,geometry.size.height-124),alignment:.top).position(x:geometry.size.width-(form == .achievement ? 184:155),y:62+max(100,geometry.size.height-124)/2)}
                if selected != nil && form==nil && !placing {VStack{Spacer();HStack{Spacer();inspector.frame(width:260)}}.padding(.trailing,12).padding(.bottom,54)}
                if let hovered,let pointer,!placing,form==nil,let info=store.achievementAtlas.description(for:hovered) {
                    AtlasDescriptionCard(title:info.title,text:info.text)
                        .frame(width:230).position(x:min(max(127,pointer.x+126),geometry.size.width-127),y:min(max(100,pointer.y-58),geometry.size.height-110)).allowsHitTesting(false)
                }
                if let toast {VStack{Spacer();Text(toast).font(.system(size:11)).padding(9).background(colors.shell,in:Capsule()).onTapGesture{self.toast=nil}.padding(.bottom,57)}.frame(maxWidth:.infinity)}
            }.clipped().onAppear{viewportSize=geometry.size;camera=domainCamera(store.achievementAtlas.activeDomain);presentRequestedAchievement()}.onChange(of:geometry.size){_,size in viewportSize=size}
        }.foregroundStyle(colors.text).environment(\.colorScheme,store.atlas.theme == .night ? .dark:.light).environment(\.locale,AppLanguage.shared.language.locale)
            .onChange(of:store.achievementToPresent,initial:true){_,_ in presentRequestedAchievement()}
            .onChange(of:store.isAtlasPresented){_,open in if !open {placing=false;form=nil;selected=nil;hovered=nil}}
            .background(Button(L("关闭地图"),action:cancel).keyboardShortcut(.cancelAction).hidden())
            .background(Button(L("旋转")){if placing && !placingMilestone {rotation=(rotation+1)%4}}.keyboardShortcut("r",modifiers:[]).hidden())
            .alert(L("重命名领域"),isPresented:$showRename){
                TextField(L("领域名称"),text:$domainName)
                Button(L("取消"),role:.cancel){}
                Button(L("保存"),action:renameDomain).disabled(domainName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            .alert(L("确认删除？"),isPresented:$confirmDelete){
                Button(L("取消"),role:.cancel){}
                Button(L("删除"),role:.destructive){deleteDomain()}
            } message:{Text(deletionMessage)}
    }
    private var leftToolbar:some View {
        HStack(spacing:5){
            AtlasIconButton(L("缩小"),symbol:"minus"){zoom(1/1.28)}
            Text(String(format:"%.1fx",camera.zoom)).font(.system(size:10.5)).monospacedDigit()
            AtlasIconButton(L("放大"),symbol:"plus"){zoom(1.28)}
            Menu {
                Button(L("启程点")){resetSelection();camera=AtlasCamera(center:store.achievementAtlas.journeyOrigin,zoom:1.15)}
                Divider()
                if store.achievementAtlas.milestones.isEmpty {Text(L("暂无目标"))}
                ForEach(store.achievementAtlas.milestones){m in Button("⚑ \(m.title) · \(m.completedSteps)/\(m.targetSteps)"){locate(AtlasEntity(kind:.milestone,id:m.id),at:m.position,domain:m.domainID)}}
                ForEach(store.achievementAtlas.checkpoints){m in Button(L("里程碑 · {0}", m.title)){locate(AtlasEntity(kind:.checkpoint,id:m.id),at:m.position,domain:m.domainID)}}
                Divider()
                ForEach(store.achievementAtlas.achievements.filter(\.isPlaced)){a in Button(a.title){locate(AtlasEntity(kind:.achievement,id:a.id),at:a.position,domain:a.domainID)}}
            } label:{Image(systemName:"scope").frame(width:28,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("定位")).accessibilityLabel(L("定位"))
        }.padding(5).modifier(AtlasCard(radius:22))
    }
    private var rightToolbar:some View {
        HStack(spacing:6){
            if let first=focusRewards.first {AtlasIconButton(L("专注植物"),symbol:"leaf",badge:focusRewards.count){openAchievement(first)}}
            AtlasIconButton(manualRewards.isEmpty ? L("新成绩"):L("待放置成绩"),symbol:"trophy",primary:true,badge:manualRewards.isEmpty ? nil:manualRewards.count,showsPlus:false){openAchievement(manualRewards.first)}
            Menu {
                Button(L("目标"),systemImage:"flag"){resetSelection();form = .milestone;editingMilestoneID=nil;milestoneTitle="";milestoneSteps=15}
                Button(L("里程碑"),systemImage:"flag.checkered"){resetSelection();checkpointID=nil;milestoneTitle="";form = .checkpoint}
                Button(L("领域"),systemImage:"map"){resetSelection();perform{try store.updateAchievementAtlas{w in _=w.expand(name:"",accent:AchievementAtlas.pigments[w.domains.count%AchievementAtlas.pigments.count])};camera=domainCamera(store.achievementAtlas.activeDomain)}}
            } label:{Image(systemName:"plus").frame(width:28,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("新增")).accessibilityLabel(L("新增"))
            Menu {
                Button(store.atlas.muted ? L("取消静音"):L("静音"),systemImage:store.atlas.muted ? "speaker.slash":"speaker.wave.2"){perform{var p=store.atlas;p.muted.toggle();try store.saveAtlasPreferences(p)}}
                Button(L("昼夜切换"),systemImage:store.atlas.theme == .day ? "moon":"sun.max"){perform{var p=store.atlas;p.theme=p.theme == .day ? .night:.day;try store.saveAtlasPreferences(p)}}
                Button(L("扩展"),systemImage:"arrow.up.left.and.arrow.down.right",action:expandDomain)
                Divider()
                Button(L("重命名")){requestRename(store.achievementAtlas.activeDomainID)}
                Button(L("删除"),role:.destructive){requestDelete(store.achievementAtlas.activeDomainID)}
                Divider()
                Button(L("设置…"),systemImage:"gearshape"){store.showSettings()}
            } label:{Image(systemName:"gearshape").frame(width:28,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("地图设置")).accessibilityLabel(L("地图设置"))
            AtlasIconButton(L("关闭地图"),symbol:"xmark",action:onClose)
        }.padding(5).modifier(AtlasCard(radius:22))
    }
    private var domainDock:some View {
        ScrollView(.horizontal){HStack(spacing:4){ForEach(store.achievementAtlas.domains){d in
            Button{resetSelection();perform{try store.updateAchievementAtlas{$0.activeDomainID=d.id}};camera=domainCamera(d)} label:{
                HStack(spacing:6){Circle().fill(Theme.color(hex:d.accent)).frame(width:6,height:6);Text(d.name).font(.custom("Songti SC",size:11.5))}.padding(.horizontal,11).frame(height:26)
                    .foregroundStyle(d.id==store.achievementAtlas.activeDomainID ? colors.activeText:colors.text).background(d.id==store.achievementAtlas.activeDomainID ? colors.active:.clear,in:Capsule())
            }.buttonStyle(.plain).contextMenu{Button(L("扩展")){expandDomain(d.id)};Button(L("重命名")){requestRename(d.id)};Button(L("删除"),role:.destructive){requestDelete(d.id)}}
        }}.padding(4)}.scrollIndicators(.hidden).fixedSize(horizontal:false,vertical:true).frame(maxWidth:min(viewportSize.width-24,CGFloat(store.achievementAtlas.domains.count)*155)).modifier(AtlasCard(radius:22))
    }
    private var placementBanner:some View {
        HStack(spacing:8){
            Text(placingCheckpoint ? L("点击陆地选择位置，自动归属所在领域"):(placingMilestone ? L("点击当前领域的陆地选择位置"):(artwork == .dock ? L("点击海岸旁的水面放置码头"):L("选择空地"))))
            if !placingMilestone && !placingCheckpoint {AtlasIconButton(L("旋转 · R"),symbol:"rotate.right"){rotation=(rotation+1)%4};AtlasIconButton(L("编辑"),symbol:"pencil"){placing=false;form = .achievement}}
            AtlasIconButton(L("取消"),symbol:"xmark"){placing=false;pointer=nil}
        }.font(.system(size:11,weight:.medium)).buttonStyle(.plain).padding(9).background(colors.shell,in:Capsule()).fixedSize()
    }
    @ViewBuilder private func editor(_ type:Form)->some View {
        VStack(alignment:.leading,spacing:type == .achievement ? 8:10){
            HStack{Text(type == .achievement ? (isFocusReward ? L("专注"):L("成绩")):(type == .checkpoint ? L("里程碑"):(editingMilestoneID == nil ? L("新建目标"):L("编辑目标")))).font(.system(size:14,weight:.semibold));Spacer();if type == .achievement {achievementMenu};AtlasIconButton(L("关闭"),symbol:"xmark",size:24){form=nil}}
            if type == .achievement {
                ZStack(alignment:.topLeading){
                    if description.isEmpty {Text(isFocusReward ? L("专注记录"):L("记下这次成绩…")).font(.system(size:12)).foregroundStyle(colors.secondary).padding(.top,4).allowsHitTesting(false)}
                    PlainTextEditor(text:$description,isFocused:$descriptionFocused,label:isFocusReward ? L("专注记录"):L("成绩描述"))
                }.frame(height:48).padding(6).modifier(AtlasCard(radius:9,strong:true))
                AtlasRewardPicker(selection:$artwork,focus:isFocusReward,night:store.atlas.theme == .night,roof:roof,previewHeight:max(24,min(52,24+(viewportSize.height-512)/3)))
                if !artwork.isPlant && !artwork.isDecoration && ![.road,.dock,.marble,.fountain].contains(artwork) {swatches}
                HStack{
                    if let id=achievementID,store.achievementAtlas.achievements.contains(where:{$0.id==id}) {
                        AtlasIconButton(L("删除成绩"),symbol:"trash",destructive:true){requestDeleteAchievement(id)}
                    }
                    Spacer();AtlasIconButton(editingPlaced ? L("保存"):L("选择位置"),symbol:editingPlaced ? "checkmark":"mappin.and.ellipse",primary:true,action:beginAchievement).disabled(description.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
            } else if type == .checkpoint {
                TextField(L("里程碑名称"),text:$milestoneTitle).textFieldStyle(.roundedBorder)
                HStack {Spacer()
                    AtlasIconButton(checkpointID == nil ? L("选择位置"):L("保存"),symbol:checkpointID == nil ? "mappin.and.ellipse":"checkmark",primary:true){
                        if let id=checkpointID,let m=store.achievementAtlas.checkpoints.first(where:{$0.id==id}) {
                            perform{try store.updateAchievementAtlas{try $0.saveCheckpoint(id:id,title:milestoneTitle,at:m.position,domainID:m.domainID)};form=nil}
                        } else {placing=true;placingCheckpoint=true;placingMilestone=false;form=nil}
                    }.disabled(milestoneTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            } else {
                TextField(L("目标名称"),text:$milestoneTitle).textFieldStyle(.roundedBorder).accessibilityLabel(L("目标名称"))
                Stepper(L("目标 {0} 步", milestoneSteps),value:$milestoneSteps,in:max(1,store.achievementAtlas.milestones.first{$0.id==editingMilestoneID}?.completedSteps ?? 0)...10000).font(.system(size:12))
                HStack{Spacer()
                    AtlasIconButton(editingMilestoneID == nil ? L("选择位置"):L("保存"),symbol:editingMilestoneID == nil ? "mappin.and.ellipse":"checkmark",primary:true){
                        if let id=editingMilestoneID {perform{try store.updateAtlasGoal(id,title:milestoneTitle,targetSteps:milestoneSteps);form=nil;editingMilestoneID=nil}}
                        else {form=nil;placing=true;placingMilestone=true}
                    }.disabled(milestoneTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
            }
        }.padding(14).modifier(AtlasCard(radius:16,strong:true))
    }
    private var achievementMenu:some View {
        Menu {
            if !isFocusReward {Button(L("新建")){chooseAchievement(nil)}}
            ForEach(pending.filter{$0.isFocusReward==isFocusReward}){a in Button(a.title){chooseAchievement(a)}}
        } label:{Image(systemName:"tray").frame(width:24,height:24)}
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(isFocusReward ? L("待放置植物"):L("待放置成绩")).accessibilityLabel(isFocusReward ? L("待放置植物"):L("待放置成绩"))
    }
    private var swatches:some View {HStack{ForEach(AchievementAtlas.roofs,id:\.self){value in Button{roof=value} label:{Circle().fill(Theme.color(hex:value)).frame(width:18,height:18).overlay(Circle().strokeBorder(roof==value ? colors.text:.clear,lineWidth:2))}.buttonStyle(.plain).accessibilityLabel(String(format:L("屋顶 #%06X"),value))}}}
    @ViewBuilder private var inspector:some View {
        if let selected,let info=store.achievementAtlas.description(for:selected) {
            VStack(alignment:.leading,spacing:9){
                HStack{
                    if selected.kind == .achievement,let a=store.achievementAtlas.achievements.first(where:{$0.id==selected.id}) {Image(systemName:a.isFocusReward ? "leaf":"trophy").accessibilityLabel(a.isFocusReward ? L("专注"):L("成绩"))}
                    Text(info.title).font(.system(size:13,weight:.semibold));Spacer();AtlasIconButton(L("关闭"),symbol:"xmark",size:24){self.selected=nil}
                }
                if info.text != info.title {Text(info.text).font(.system(size:12)).foregroundStyle(colors.secondary).fixedSize(horizontal:false,vertical:true)}
                if selected.kind == .achievement,let a=store.achievementAtlas.achievements.first(where:{$0.id==selected.id}) {Text(a.completedAt.formatted(.dateTime.year().month().day().locale(AppLanguage.shared.language.locale))+(a.minutes>0 ? L(" · {0} 分钟", a.minutes):"")).font(.system(size:10.5)).foregroundStyle(colors.tertiary)}
                if selected.kind == .milestone,let m=store.achievementAtlas.milestones.first(where:{$0.id==selected.id}) {ProgressView(value:m.progress).tint(colors.red);EmptyView()}
                HStack(spacing:6){
                    Spacer()
                    if selected.kind == .achievement {
                        AtlasIconButton(L("编辑"),symbol:"pencil"){if let a=store.achievementAtlas.achievements.first(where:{$0.id==selected.id}) {openAchievement(a)}}
                        AtlasIconButton(L("删除成绩"),symbol:"trash",destructive:true){requestDeleteAchievement(selected.id)}
                    }
                    if selected.kind == .milestone {
                        AtlasIconButton(L("编辑目标"),symbol:"pencil"){
                            guard let m=store.achievementAtlas.milestones.first(where:{$0.id==selected.id}) else{return}
                            editingMilestoneID=m.id;milestoneTitle=m.title;milestoneSteps=m.targetSteps;form = .milestone
                        }
                        AtlasIconButton(L("删除目标"),symbol:"trash",destructive:true){perform{try store.deleteAtlasGoal(selected.id);self.selected=nil;self.hovered=nil}}
                    }
                    if selected.kind == .checkpoint,let m=store.achievementAtlas.checkpoints.first(where:{$0.id==selected.id}) {
                        AtlasIconButton(m.completed ? L("撤销完成"):L("完成"),symbol:m.completed ? "arrow.uturn.backward":"checkmark",primary:!m.completed){perform{try store.updateAchievementAtlas{w in if let i=w.checkpoints.firstIndex(where:{$0.id==m.id}) {w.checkpoints[i].completed.toggle()}}}}
                        AtlasIconButton(L("编辑"),symbol:"pencil"){checkpointID=m.id;milestoneTitle=m.title;form = .checkpoint}
                        AtlasIconButton(L("删除"),symbol:"trash",destructive:true){perform{try store.updateAchievementAtlas{$0.checkpoints.removeAll{$0.id==m.id}};resetSelection()}}
                    }
                    if selected.kind == .city {AtlasIconButton(L("删除物件"),symbol:"trash",destructive:true){perform{try store.updateAchievementAtlas{$0.cityPieces.removeAll{$0.id==selected.id}};self.selected=nil}}}
                }
            }.padding(13).modifier(AtlasCard(radius:14,strong:true))
        }
    }
    private func presentRequestedAchievement(){
        guard let id=store.achievementToPresent,let a=pending.first(where:{$0.id==id}) else{return}
        perform {
            if store.achievementAtlas.activeDomainID != a.domainID {try store.updateAchievementAtlas{$0.activeDomainID=a.domainID}}
            camera=domainCamera(store.achievementAtlas.activeDomain)
            openAchievement(a)
            store.achievementToPresent=nil
        }
    }
    private func openAchievement(_ a:MapAchievement?){resetSelection();chooseAchievement(a);form = .achievement}
    private func chooseAchievement(_ a:MapAchievement?){achievementID=a?.id;description=a.map{$0.note.isEmpty ? $0.title:$0.note} ?? "";artwork=a?.kind ?? .pineTree;roof=a?.roofColor ?? AchievementAtlas.roofs[0];rotation=a?.rotation ?? 0}
    private func beginAchievement(){perform{
        if editingPlaced,let id=achievementID {
            try store.updateAchievementAtlas{w in
                try w.editAchievement(id,description:description,kind:artwork,roof:roof)
            };form=nil;return
        }
        if achievementID==nil {var id:UUID?;try store.updateAchievementAtlas{id=try $0.recordAchievement(description)};achievementID=id}
        form=nil;placing=true;placingMilestone=false;pointer=nil
    }}
    private func handleWebEvent(_ event:AtlasBridgeEvent){
        switch event.event {
        case "hover":hovered=event.entity;if let p=event.screen,p.count==2,p.allSatisfy(\.isFinite) {pointer=CGPoint(x:p[0],y:p[1])} else {pointer=nil}
        case "select":if let entity=event.entity,store.achievementAtlas.description(for:entity) != nil {selected=entity;hovered=nil}
        case "mapClick":if let point=event.atlasPoint {place(at:point)} else {toast=L("请在陆地上选择位置。")}
        case "domainClick":if let id=event.domainId.flatMap(UUID.init(uuidString:)),store.achievementAtlas.domains.contains(where:{$0.id==id}) {perform{try store.updateAchievementAtlas{$0.activeDomainID=id}};selected=nil}
        case "cameraEnd":if let point=event.atlasPoint,let zoom=event.zoom,zoom.isFinite,zoom>0 {camera=AtlasCamera(center:point,zoom:zoom)}
        case "error":toast=event.message
        default:break
        }
    }
    private func place(at point:AtlasPoint){
        if placing {
            perform {
                if placingCheckpoint {
                    var id:UUID?
                    try store.updateAchievementAtlas{id=try $0.placeCheckpoint(title:milestoneTitle,at:point)}
                    selected=id.map{AtlasEntity(kind:.checkpoint,id:$0)}
                } else if placingMilestone {
                    let d=store.achievementAtlas.activeDomain
                    guard AtlasDomainGeometry.contains(point,in:d) else{toast=L("请在「{0}」的陆地上放置目标，或先切换领域。", d.name);return}
                    if let issue=store.achievementAtlas.achievementPlacementIssue(at:point,kind:.pineTree) {throw issue}
                    var id:UUID?;try store.updateAchievementAtlas{id=$0.addMilestone(title:milestoneTitle,steps:milestoneSteps,kind:.pineTree,at:point,domain:d)}
                    selected=id.map{AtlasEntity(kind:.milestone,id:$0)}
                } else if let id=achievementID {
                    try store.updateAchievementAtlas{try $0.placeAchievement(id,description:description,kind:artwork,roof:roof,rotation:rotation,at:point)}
                    selected=AtlasEntity(kind:.achievement,id:id)
                }
                placing=false;pointer=nil;hovered=nil;toast=nil
            }
        } else {selected=store.achievementAtlas.hit(point,zoom:camera.zoom);hovered=nil}
    }
    private func expandDomain(){expandDomain(store.achievementAtlas.activeDomainID)}
    private func expandDomain(_ id:UUID){
        resetSelection()
        perform {
            try store.updateAchievementAtlas{try $0.expandDomain(id);$0.activeDomainID=id}
            let domain=store.achievementAtlas.activeDomain
            camera=domainCamera(domain)

        }
    }
    private func domainCamera(_ domain:MapDomain)->AtlasCamera {
        let bounds=domain.bounds
        let zoom=min(1.15,max(0.48,min((viewportSize.width-100)/bounds.width,(viewportSize.height-140)/bounds.height)))
        return AtlasCamera(center:AtlasPoint(x:bounds.midX,y:bounds.midY),zoom:zoom)
    }
    private func locate(_ entity:AtlasEntity,at point:AtlasPoint,domain:UUID){resetSelection();selected=entity;camera=AtlasCamera(center:point,zoom:1.7);perform{try store.updateAchievementAtlas{$0.activeDomainID=domain}}}
    private func resetSelection(){placingCheckpoint=false;placing=false;form=nil;selected=nil;hovered=nil;pointer=nil;toast=nil}
    private func cancel(){if placing {placing=false;pointer=nil} else if form != nil {form=nil} else if selected != nil {selected=nil} else {onClose()}}
    private func requestRename(_ id:UUID){
        guard let domain=store.achievementAtlas.domains.first(where:{$0.id==id}) else{return}
        renamingDomain=id;domainName=domain.name;showRename=true
    }
    private func renameDomain(){
        guard let id=renamingDomain else{return}
        perform{try store.updateAchievementAtlas{try $0.renameDomain(id,to:domainName)}}
    }
    private func requestDeleteAchievement(_ id:UUID){
        perform{
            try store.updateAchievementAtlas{try $0.deleteAchievement(id)}
            resetSelection();achievementID=nil
        }
    }
    private func requestDelete(_ id:UUID){guard store.achievementAtlas.domains.count>1 else{toast=AtlasActionError.lastDomain.localizedDescription;return};deletingDomain=id;confirmDelete=true}
    private var deletionMessage:String {
        store.achievementAtlas.domains.first{$0.id==deletingDomain}?.name ?? L("此领域")
    }
    private func deleteDomain(){guard let id=deletingDomain else{return};perform{try store.deleteAtlasDomain(id);resetSelection();achievementID=nil;camera=AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:1.05)}}
    private func zoom(_ factor:Double){camera.zoom(by:factor,anchor:CGPoint(x:viewportSize.width/2,y:viewportSize.height/2),size:viewportSize)}
    private func perform(_ action:()throws->Void){do{try action()}catch{toast=error.localizedDescription}}
}

struct AtlasDescriptionCard:View {
    let title:String
    let text:String
    var body:some View {
        VStack(alignment:.leading,spacing:5){Text(title).font(.system(size:12,weight:.semibold)).lineLimit(2);Text(text).font(.system(size:11)).lineLimit(6).fixedSize(horizontal:false,vertical:true)}.frame(maxWidth:.infinity,alignment:.leading).padding(10).modifier(AtlasCard(radius:12,strong:true))
    }
}

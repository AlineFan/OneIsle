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
        window.title="One Thing · 成就舆图";window.minSize=CGSize(width:760,height:540);window.isReleasedWhenClosed=false;window.delegate=self
        window.contentView=NSHostingView(rootView:MapView(store:store,onClose:{[weak self] in self?.close()}))
        window.center()
    }
    func show(){store.isAtlasPresented=true;NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)}
    private func close(){window.orderOut(nil);store.isAtlasPresented=false}
    func windowWillClose(_ notification:Notification){store.isAtlasPresented=false}
}

struct MapView:View {
    @Bindable var store:FocusStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expansionInk:Path?
    @State private var expansionOpacity=0.0
    @State private var expansionID=UUID()
    var onClose:()->Void = {}
    @State private var camera=AtlasCamera(center:AtlasPoint(x:15,y:30),zoom:1.05)
    @State private var dragStart:AtlasCamera?
    @State private var selected:AtlasEntity?
    @State private var hovered:AtlasEntity?
    @State private var pointer:CGPoint?
    @State private var form:Form?
    @State private var achievementID:UUID?
    @State private var description=""
    @State private var artwork:AchievementKind = .pineTree
    @State private var roof:UInt32=0xC4523A
    @State private var rotation=0
    @State private var editingMilestoneID:UUID?
    @State private var milestoneTitle=""
    @State private var milestoneSteps=15
    @State private var placing=false
    @State private var placingMilestone=false
    @State private var deletingDomain:UUID?
    @State private var confirmDelete=false
    @State private var deletingGoal:UUID?
    @State private var confirmDeleteGoal=false
    @State private var deletingAchievement:UUID?
    @State private var confirmDeleteAchievement=false
    @State private var renamingDomain:UUID?
    @State private var domainName=""
    @State private var showRename=false
    @State private var toast:String?
    @State private var viewportSize=CGSize(width:880,height:560)
    enum Form {case achievement,milestone,checkpoint}
    @State private var checkpointID:UUID?
    @State private var placingCheckpoint=false
    @State private var deletingCheckpoint:UUID?
    @State private var confirmDeleteCheckpoint=false
    private var colors:AtlasUIColors {AtlasUIColors(night:store.atlas.theme == .night)}
    private var editingPlaced:Bool {store.achievementAtlas.achievements.contains{$0.id==achievementID && $0.isPlaced}}
    private var pending:[MapAchievement] {store.achievementAtlas.pendingAchievements}
    private var ghost:MapAchievement? {
        guard placing,!placingMilestone,!placingCheckpoint,let id=achievementID,let pointer,
              var a=store.achievementAtlas.achievements.first(where:{$0.id==id && !$0.isPlaced}) else{return nil}
        a.position=camera.world(pointer,size:viewportSize);a.kind=artwork;a.roofColor=roof;a.rotation=rotation
        return a
    }
    private var ghostValid:Bool {ghost.map{store.achievementAtlas.achievementPlacementIssue(at:$0.position,kind:$0.kind,excluding:$0.id)==nil} ?? false}
    var body:some View {
        GeometryReader {geometry in
            ZStack(alignment:.topLeading){
                AchievementAtlasCanvas(world:store.achievementAtlas,camera:camera,theme:store.atlas.theme,state:store.appState,selected:selected,hovered:hovered,achievementPreview:ghost,achievementPreviewValid:ghostValid)
                AtlasPointerSurface(onTap:tap,onDrag:{delta,ended in
                    pointer=nil;hovered=nil
                    if dragStart==nil {dragStart=camera}
                    if let start=dragStart {camera.center=AtlasPoint(x:start.center.x-delta.width/start.zoom,y:start.center.y-delta.height/start.zoom)}
                    if ended {dragStart=nil}
                },onZoom:{factor,point in camera.zoom(by:factor,anchor:point,size:viewportSize)},onHover:{point in
                    pointer=point
                    hovered=placing ? nil:point.flatMap{store.achievementAtlas.hit(camera.world($0,size:viewportSize),zoom:camera.zoom)}
                    if placing {NSCursor.crosshair.set()} else if hovered != nil {NSCursor.pointingHand.set()} else {NSCursor.openHand.set()}
                })
                if let expansionInk {
                    Canvas {context,size in
                        context.translateBy(x:size.width/2,y:size.height/2);context.scaleBy(x:camera.zoom,y:camera.zoom);context.translateBy(x:-camera.center.x,y:-camera.center.y)
                        context.fill(expansionInk,with:.color(colors.sage.opacity(0.3)))
                    }.opacity(expansionOpacity).allowsHitTesting(false)
                    .task(id:expansionID){
                        expansionOpacity=1
                        try? await Task.sleep(for:.milliseconds(40))
                        guard !Task.isCancelled else{return}
                        withAnimation(.easeOut(duration:1.2)){expansionOpacity=0}
                    }
                }
                HStack{leftToolbar;Spacer(minLength:8);rightToolbar}.padding(12)
                if placing {placementBanner.frame(maxWidth:.infinity).padding(.top,53)}
                VStack{Spacer();domainDock.padding(.bottom,12)}.frame(maxWidth:.infinity)
                if let form {editor(form).frame(width:286).position(x:geometry.size.width-155,y:230)}
                if selected != nil && form==nil && !placing {VStack{Spacer();HStack{Spacer();inspector.frame(width:260)}}.padding(.trailing,12).padding(.bottom,54)}
                if let hovered,let pointer,!placing,form==nil,let info=store.achievementAtlas.description(for:hovered) {
                    AtlasDescriptionCard(title:info.title,text:info.text)
                        .frame(width:230).position(x:min(max(127,pointer.x+126),geometry.size.width-127),y:min(max(100,pointer.y-58),geometry.size.height-110)).allowsHitTesting(false)
                }
                if let toast {VStack{Spacer();Text(toast).font(.system(size:11)).padding(9).background(colors.shell,in:Capsule()).onTapGesture{self.toast=nil}.padding(.bottom,57)}.frame(maxWidth:.infinity)}
            }.clipped().onAppear{viewportSize=geometry.size;camera=AtlasCamera(center:.mix(store.achievementAtlas.journeyOrigin,store.achievementAtlas.activeDomain.center,0.5),zoom:0.85)}.onChange(of:geometry.size){_,size in viewportSize=size}
        }.foregroundStyle(colors.text).environment(\.colorScheme,store.atlas.theme == .night ? .dark:.light)
            .onChange(of:store.isAtlasPresented){_,open in if !open {placing=false;form=nil;selected=nil;hovered=nil}}
            .background(Button("关闭地图",action:cancel).keyboardShortcut(.cancelAction).hidden())
            .background(Button("旋转"){if placing && !placingMilestone {rotation=(rotation+1)%4}}.keyboardShortcut("r",modifiers:[]).hidden())
            .alert("确认删除？",isPresented:$confirmDeleteCheckpoint){
                Button("取消",role:.cancel){}
                Button("删除",role:.destructive){perform{try store.updateAchievementAtlas{$0.checkpoints.removeAll{$0.id==deletingCheckpoint}};resetSelection()}}
            } message:{Text(store.achievementAtlas.checkpoints.first{$0.id==deletingCheckpoint}?.title ?? "里程碑")}
            .alert("重命名领域",isPresented:$showRename){
                TextField("领域名称",text:$domainName)
                Button("取消",role:.cancel){}
                Button("保存",action:renameDomain).disabled(domainName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            .alert("确认删除？",isPresented:$confirmDelete){
                Button("取消",role:.cancel){}
                Button("删除",role:.destructive){deleteDomain()}
            } message:{Text(deletionMessage)}
            .alert("确认删除？",isPresented:$confirmDeleteGoal){
                Button("取消",role:.cancel){}
                Button("删除",role:.destructive){
                    guard let id=deletingGoal else{return}
                    perform{try store.deleteAtlasGoal(id);selected=nil;hovered=nil;deletingGoal=nil}
                }
            } message:{
                Text(store.achievementAtlas.milestones.first{$0.id==deletingGoal}?.title ?? "此目标")
            }
            .alert("确认删除？",isPresented:$confirmDeleteAchievement){
                Button("取消",role:.cancel){}
                Button("删除",role:.destructive){deleteAchievement()}
            } message:{Text(achievementDeletionMessage)}
    }
    private var leftToolbar:some View {
        HStack(spacing:5){
            AtlasIconButton("昼夜切换",symbol:store.atlas.theme == .day ? "moon":"sun.max"){perform{var p=store.atlas;p.theme=p.theme == .day ? .night:.day;try store.saveAtlasPreferences(p)}}
            AtlasIconButton("缩小",symbol:"minus"){zoom(1/1.28)}
            Text(String(format:"%.1fx",camera.zoom)).font(.system(size:10.5)).monospacedDigit()
            AtlasIconButton("放大",symbol:"plus"){zoom(1.28)}
            Menu {
                Button("启程点"){resetSelection();camera=AtlasCamera(center:store.achievementAtlas.journeyOrigin,zoom:1.15)}
                Divider()
                if store.achievementAtlas.milestones.isEmpty {Text("暂无目标")}
                ForEach(store.achievementAtlas.milestones){m in Button("⚑ \(m.title) · \(m.completedSteps)/\(m.targetSteps)"){locate(AtlasEntity(kind:.milestone,id:m.id),at:m.position,domain:m.domainID)}}
                ForEach(store.achievementAtlas.checkpoints){m in Button("里程碑 · \(m.title)"){locate(AtlasEntity(kind:.checkpoint,id:m.id),at:m.position,domain:m.domainID)}}
                Divider()
                ForEach(store.achievementAtlas.achievements.filter(\.isPlaced)){a in Button(a.title){locate(AtlasEntity(kind:.achievement,id:a.id),at:a.position,domain:a.domainID)}}
            } label:{Image(systemName:"scope").frame(width:28,height:28)}.menuStyle(.borderlessButton).fixedSize().help("定位").accessibilityLabel("定位")
        }.padding(5).modifier(AtlasCard(radius:22))
    }
    private var rightToolbar:some View {
        HStack(spacing:6){
            AtlasIconButton(pending.isEmpty ? "新成绩":"待放置成绩",symbol:"trophy",primary:true,badge:pending.isEmpty ? nil:pending.count,showsPlus:pending.isEmpty){openAchievement(pending.first)}
            AtlasIconButton("里程碑",symbol:"flag.checkered",showsPlus:true){resetSelection();checkpointID=nil;milestoneTitle="";form = .checkpoint}
            AtlasIconButton("新目标",symbol:"flag",showsPlus:true){resetSelection();form = .milestone;editingMilestoneID=nil;milestoneTitle="";milestoneSteps=15}
            AtlasIconButton("扩展当前领域",symbol:"arrow.up.left.and.arrow.down.right",action:expandDomain)
            Menu {
                Toggle("节日装饰",isOn:Binding(get:{store.achievementAtlas.festiveEnabled},set:{value in perform{try store.updateAchievementAtlas{$0.festiveOverride=value}}}))
                Button("随里程碑自动开启"){perform{try store.updateAchievementAtlas{$0.festiveOverride=nil}}}
                Divider()
                Button("新建领域"){resetSelection();perform{try store.updateAchievementAtlas{w in _=w.expand(name:"",accent:AchievementAtlas.pigments[w.domains.count%AchievementAtlas.pigments.count])};camera=domainCamera(store.achievementAtlas.activeDomain)}}
            } label:{Image(systemName:"gearshape").frame(width:28,height:28)}.menuStyle(.borderlessButton).fixedSize().help("地图设置").accessibilityLabel("地图设置")
            Divider().frame(height:18)
            AtlasIconButton("重命名领域",symbol:"pencil"){requestRename(store.achievementAtlas.activeDomainID)}
            AtlasIconButton("删除领域",symbol:"trash",destructive:true){requestDelete(store.achievementAtlas.activeDomainID)}
            AtlasIconButton("关闭地图",symbol:"xmark",action:onClose)
        }.padding(5).modifier(AtlasCard(radius:22))
    }
    private var domainDock:some View {
        ScrollView(.horizontal){HStack(spacing:4){ForEach(store.achievementAtlas.domains){d in
            Button{resetSelection();perform{try store.updateAchievementAtlas{$0.activeDomainID=d.id}};camera=domainCamera(d)} label:{
                HStack(spacing:6){Circle().fill(Theme.color(hex:d.accent)).frame(width:6,height:6);Text(d.name).font(.custom("Songti SC",size:11.5))}.padding(.horizontal,11).frame(height:26)
                    .foregroundStyle(d.id==store.achievementAtlas.activeDomainID ? colors.activeText:colors.text).background(d.id==store.achievementAtlas.activeDomainID ? colors.active:.clear,in:Capsule())
            }.buttonStyle(.plain).contextMenu{Button("扩展"){expandDomain(d.id)};Button("重命名"){requestRename(d.id)};Button("删除",role:.destructive){requestDelete(d.id)}}
        }}.padding(4)}.scrollIndicators(.hidden).fixedSize(horizontal:false,vertical:true).frame(maxWidth:min(viewportSize.width-24,CGFloat(store.achievementAtlas.domains.count)*155)).modifier(AtlasCard(radius:22))
    }
    private var placementBanner:some View {
        HStack(spacing:8){
            Text(placingCheckpoint ? "点击陆地选择位置，自动归属所在领域":(placingMilestone ? "点击当前领域的陆地选择位置":"选择一处空地 · 每条成绩只能放置一次"))
            if !placingMilestone && !placingCheckpoint {AtlasIconButton("旋转 · R",symbol:"rotate.right"){rotation=(rotation+1)%4};AtlasIconButton("编辑",symbol:"pencil"){placing=false;form = .achievement}}
            AtlasIconButton("取消",symbol:"xmark"){placing=false;pointer=nil}
        }.font(.system(size:11,weight:.medium)).buttonStyle(.plain).padding(9).background(colors.shell,in:Capsule()).fixedSize()
    }
    @ViewBuilder private func editor(_ type:Form)->some View {
        VStack(alignment:.leading,spacing:10){
            HStack{Text(type == .achievement ? "记录一项成绩":(type == .checkpoint ? "里程碑":(editingMilestoneID == nil ? "新建目标":"编辑目标"))).font(.system(size:14,weight:.semibold));Spacer();AtlasIconButton("关闭",symbol:"xmark",size:24){form=nil}}
            if type == .achievement {
                Menu {
                    Button("手动记录新成绩"){chooseAchievement(nil)}
                    ForEach(pending){a in Button(a.title){chooseAchievement(a)}}
                } label:{Text(achievementID.flatMap{id in store.achievementAtlas.achievements.first{$0.id==id}?.title} ?? "手动记录新成绩").lineLimit(1)}.menuStyle(.borderlessButton)
                Text("写一句实际完成了什么，放置后悬浮可查看。").font(.system(size:11)).foregroundStyle(colors.secondary)
                TextEditor(text:$description).font(.system(size:12)).scrollContentBackground(.hidden).frame(height:66).padding(6).modifier(AtlasCard(radius:9,strong:true)).accessibilityLabel("成绩描述")
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:3),spacing:5){ForEach(AchievementKind.allCases,id:\.self){kind in Button(kind.title){artwork=kind}.buttonStyle(AtlasToolStyle(primary:artwork==kind))}}
                if !artwork.isPlant {swatches}
                Text("取消选址后，成绩仍保留在待放置列表。").font(.system(size:10.5)).foregroundStyle(colors.tertiary)
                HStack{
                    if let id=achievementID,store.achievementAtlas.achievements.contains(where:{$0.id==id}) {
                        AtlasIconButton("删除成绩",symbol:"trash",destructive:true){requestDeleteAchievement(id)}
                    }
                    Spacer();AtlasIconButton(editingPlaced ? "保存":"选择位置",symbol:editingPlaced ? "checkmark":"mappin.and.ellipse",primary:true,action:beginAchievement).disabled(description.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
            } else if type == .checkpoint {
                TextField("里程碑名称",text:$milestoneTitle).textFieldStyle(.roundedBorder)
                HStack {Spacer();AtlasIconButton("取消",symbol:"xmark"){form=nil}
                    AtlasIconButton(checkpointID == nil ? "选择位置":"保存",symbol:checkpointID == nil ? "mappin.and.ellipse":"checkmark",primary:true){
                        if let id=checkpointID,let m=store.achievementAtlas.checkpoints.first(where:{$0.id==id}) {
                            perform{try store.updateAchievementAtlas{try $0.saveCheckpoint(id:id,title:milestoneTitle,at:m.position,domainID:m.domainID)};form=nil}
                        } else {placing=true;placingCheckpoint=true;placingMilestone=false;form=nil}
                    }.disabled(milestoneTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            } else {
                TextField("目标名称",text:$milestoneTitle).textFieldStyle(.roundedBorder).accessibilityLabel("目标名称")
                Stepper("目标 \(milestoneSteps) 步",value:$milestoneSteps,in:max(1,store.achievementAtlas.milestones.first{$0.id==editingMilestoneID}?.completedSteps ?? 0)...10000).font(.system(size:12))
                Text("所属领域：\(store.achievementAtlas.activeDomain.name)。目标用带旗帜的高塔表示；完成绑定专注会推进进度。").font(.system(size:11)).foregroundStyle(colors.secondary)
                HStack{Spacer();AtlasIconButton("取消",symbol:"xmark"){form=nil;editingMilestoneID=nil}
                    AtlasIconButton(editingMilestoneID == nil ? "选择位置":"保存",symbol:editingMilestoneID == nil ? "mappin.and.ellipse":"checkmark",primary:true){
                        if let id=editingMilestoneID {perform{try store.updateAtlasGoal(id,title:milestoneTitle,targetSteps:milestoneSteps);form=nil;editingMilestoneID=nil}}
                        else {form=nil;placing=true;placingMilestone=true}
                    }.disabled(milestoneTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
            }
        }.padding(14).modifier(AtlasCard(radius:16,strong:true))
    }
    private var swatches:some View {HStack{ForEach(AchievementAtlas.roofs,id:\.self){value in Button{roof=value} label:{Circle().fill(Theme.color(hex:value)).frame(width:18,height:18).overlay(Circle().strokeBorder(roof==value ? colors.text:.clear,lineWidth:2))}.buttonStyle(.plain).accessibilityLabel(String(format:"屋顶 #%06X",value))}}}
    @ViewBuilder private var inspector:some View {
        if let selected,let info=store.achievementAtlas.description(for:selected) {
            VStack(alignment:.leading,spacing:9){
                HStack{Text(info.title).font(.system(size:13,weight:.semibold));Spacer();AtlasIconButton("关闭",symbol:"xmark",size:24){self.selected=nil}}
                Text(info.text).font(.system(size:12)).foregroundStyle(colors.secondary).fixedSize(horizontal:false,vertical:true)
                if selected.kind == .achievement,let a=store.achievementAtlas.achievements.first(where:{$0.id==selected.id}) {Text(a.completedAt.formatted(.dateTime.year().month().day())+(a.minutes>0 ? " · \(a.minutes) 分钟":"")).font(.system(size:10.5)).foregroundStyle(colors.tertiary)}
                if selected.kind == .milestone,let m=store.achievementAtlas.milestones.first(where:{$0.id==selected.id}) {ProgressView(value:m.progress).tint(colors.red);Text("完成绑定到此目标的专注任务，自动推进一步。").font(.system(size:11)).foregroundStyle(colors.tertiary)}
                HStack(spacing:6){
                    Spacer()
                    if selected.kind == .achievement {
                        AtlasIconButton("编辑",symbol:"pencil"){if let a=store.achievementAtlas.achievements.first(where:{$0.id==selected.id}) {openAchievement(a)}}
                        AtlasIconButton("删除成绩",symbol:"trash",destructive:true){requestDeleteAchievement(selected.id)}
                    }
                    if selected.kind == .milestone {
                        AtlasIconButton("编辑目标",symbol:"pencil"){
                            guard let m=store.achievementAtlas.milestones.first(where:{$0.id==selected.id}) else{return}
                            editingMilestoneID=m.id;milestoneTitle=m.title;milestoneSteps=m.targetSteps;form = .milestone
                        }
                        AtlasIconButton("删除目标",symbol:"trash",destructive:true){deletingGoal=selected.id;confirmDeleteGoal=true}
                    }
                    if selected.kind == .checkpoint,let m=store.achievementAtlas.checkpoints.first(where:{$0.id==selected.id}) {
                        AtlasIconButton(m.completed ? "撤销完成":"完成",symbol:m.completed ? "arrow.uturn.backward":"checkmark",primary:!m.completed){perform{try store.updateAchievementAtlas{w in if let i=w.checkpoints.firstIndex(where:{$0.id==m.id}) {w.checkpoints[i].completed.toggle()}}}}
                        AtlasIconButton("编辑",symbol:"pencil"){checkpointID=m.id;milestoneTitle=m.title;form = .checkpoint}
                        AtlasIconButton("删除",symbol:"trash",destructive:true){deletingCheckpoint=m.id;confirmDeleteCheckpoint=true}
                    }
                    if selected.kind == .city {AtlasIconButton("删除物件",symbol:"trash",destructive:true){perform{try store.updateAchievementAtlas{$0.cityPieces.removeAll{$0.id==selected.id}};self.selected=nil}}}
                }
            }.padding(13).modifier(AtlasCard(radius:14,strong:true))
        }
    }
    private func openAchievement(_ a:MapAchievement?){resetSelection();chooseAchievement(a);form = .achievement}
    private func chooseAchievement(_ a:MapAchievement?){achievementID=a?.id;description=a.map{$0.note.isEmpty ? $0.title:$0.note} ?? "";artwork=a?.kind ?? .pineTree;roof=a?.roofColor ?? AchievementAtlas.roofs[0];rotation=0}
    private func beginAchievement(){perform{
        if editingPlaced,let id=achievementID {
            try store.updateAchievementAtlas{w in
                guard let i=w.achievements.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingAchievement}
                if let issue=w.achievementPlacementIssue(at:w.achievements[i].position,kind:artwork,excluding:id){throw issue}
                let note=description.trimmingCharacters(in:.whitespacesAndNewlines)
                guard !note.isEmpty else{throw AtlasActionError.emptyRecord}
                w.achievements[i].title=String(note.prefix(40));w.achievements[i].note=note;w.achievements[i].kind=artwork;w.achievements[i].roofColor=roof
            };form=nil;return
        }
        if achievementID==nil {var id:UUID?;try store.updateAchievementAtlas{id=try $0.recordAchievement(description)};achievementID=id}
        form=nil;placing=true;placingMilestone=false;pointer=nil
    }}
    private func tap(_ screen:CGPoint){
        let point=camera.world(screen,size:viewportSize)
        if placing {
            perform {
                if placingCheckpoint {
                    var id:UUID?
                    try store.updateAchievementAtlas{id=try $0.placeCheckpoint(title:milestoneTitle,at:point)}
                    selected=id.map{AtlasEntity(kind:.checkpoint,id:$0)}
                } else if placingMilestone {
                    let d=store.achievementAtlas.activeDomain
                    guard AtlasDomainGeometry.contains(point,in:d) else{toast="请在「\(d.name)」的陆地上放置目标，或先切换领域。";return}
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
            guard let old=store.achievementAtlas.domains.first(where:{$0.id==id}) else{return}
            try store.updateAchievementAtlas{try $0.expandDomain(id);$0.activeDomainID=id}
            let domain=store.achievementAtlas.activeDomain
            camera=domainCamera(domain)
            if !reduceMotion {
                expansionInk=Path(AtlasDomainGeometry.landPath(domain.landPolygons).subtracting(AtlasDomainGeometry.landPath(old.landPolygons)))
                expansionID=UUID()
            }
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
    private func requestDeleteAchievement(_ id:UUID){deletingAchievement=id;confirmDeleteAchievement=true}
    private var achievementDeletionMessage:String {
        store.achievementAtlas.achievements.first{$0.id==deletingAchievement}?.title ?? "此成绩"
    }
    private func deleteAchievement(){
        guard let id=deletingAchievement else{return}
        perform{
            try store.updateAchievementAtlas{try $0.deleteAchievement(id)}
            resetSelection();achievementID=nil;deletingAchievement=nil
        }
    }
    private func requestDelete(_ id:UUID){guard store.achievementAtlas.domains.count>1 else{toast=AtlasActionError.lastDomain.localizedDescription;return};deletingDomain=id;confirmDelete=true}
    private var deletionMessage:String {
        store.achievementAtlas.domains.first{$0.id==deletingDomain}?.name ?? "此领域"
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

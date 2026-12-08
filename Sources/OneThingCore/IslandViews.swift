import SwiftUI

enum PanelPresentationStyle { case popover, floatingPanel }

struct IslandView: View {
    @Bindable var store: FocusStore
    var presentation: PanelPresentationStyle = .floatingPanel
    var fixedAnimationFrame: Int?
    @State private var selectedTab: PanelTab = .todo
    @State private var editingTask:FocusTask?
    @State private var newDomainID: UUID?
    @State private var newMilestoneID: UUID?
    @State private var confirmingTaskID: UUID?
    @State private var newTitle = ""
    @State private var newMinutes = 25
    @State private var feedback = ""
    @State private var errorMessage: String?
    @State private var shakeTrigger = 0
    @FocusState private var feedbackFocused: Bool
    @FocusState private var newTaskFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expanded: Bool {
        store.isExpanded || store.appState == .timeUp || store.appState == .feedback
    }
    private var colors: AtlasUIColors { AtlasUIColors(night: store.atlas.theme == .night) }
    var body: some View {
        let motionReduced = reduceMotion
        panelContent
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakeTrigger) { view, offset in
            view.offset(x: motionReduced ? 0 : offset)
        } keyframes: { _ in
            LinearKeyframe(-7, duration: 0.068)
            LinearKeyframe(6, duration: 0.076)
            LinearKeyframe(-4, duration: 0.076)
            LinearKeyframe(2, duration: 0.076)
            LinearKeyframe(0, duration: 0.084)
        }
        .animation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.86), value: expanded)
        .animation(reduceMotion ? nil : .spring(response:0.26,dampingFraction:0.88), value: captureExpanded)
        .font(Theme.bodyFont).foregroundStyle(colors.text)
        .environment(\.colorScheme, store.atlas.theme == .night ? .dark : .light)
        .environment(\.locale,AppLanguage.shared.language.locale)
        .onAppear {syncBinding();selectedTab=store.activeTask == nil ? .todo:.map}
        .onChange(of:store.activeTask?.id){_,id in selectedTab=id == nil ? .todo:.map}
        .onChange(of:store.achievementAtlas.activeDomainID){_,_ in editingTask=nil;confirmingTaskID=nil;syncBinding()}
        .onChange(of:store.achievementAtlas.domains.map(\.id)){_,ids in if let id=newDomainID,!ids.contains(id) {syncBinding()}}
        .onChange(of: store.isExpanded) { _, isExpanded in
            if !isExpanded { confirmingTaskID = nil;editingTask=nil;newTaskFocused=false }
        }
        .onChange(of: store.appState) { _, state in
            confirmingTaskID = nil
            errorMessage = nil
            if state == .feedback { feedback = ""; feedbackFocused = true }
        }
    }

    @ViewBuilder private var panelContent:some View {
        switch presentation {
        case .popover:
            // NSPopover owns its material, arrow, border, corners and shadow.
            content.ignoresSafeArea()
        case .floatingPanel:
            let shape=UnevenRoundedRectangle(topLeadingRadius:0,bottomLeadingRadius:24,bottomTrailingRadius:24,topTrailingRadius:0)
            content.background(expanded ? panelShell:colors.shell)
                .clipShape(shape)
                .overlay(shape.strokeBorder(colors.border,lineWidth:0.5).allowsHitTesting(false))
        }
    }

    private var content:some View {
        VStack(spacing: 0) {
            if expanded { hero.padding([.horizontal,.top],10) } else { header }
            if expanded {
                drawer
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: 376)
    }

    private var header:some View {
        VStack(spacing:8){
            AtlasTrackView(theme:store.atlas.theme,state:store.appState,progress:min(1,store.elapsedSeconds/Double(max(1,store.activeTask?.plannedSeconds ?? 1))),height:44)
                .contentShape(Rectangle()).onTapGesture(perform:toggleExpanded)
            HStack(spacing:6){
                Circle().fill(store.activeTask == nil ? colors.tertiary:(store.appState == .paused ? colors.tertiary:(store.appState == .timeUp || store.appState == .overtime ? colors.amber:colors.sage))).frame(width:6.5,height:6.5)
                Text(store.activeTask?.title ?? L("等待专注")).font(.system(size:13,weight:.medium)).lineLimit(1).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle()).onTapGesture(perform:toggleExpanded)
                Text(store.timerText).font(.system(size:12.5,weight:.semibold)).monospacedDigit().foregroundStyle(store.appState == .overtime || store.appState == .timeUp ? colors.amber:colors.secondary)
                if store.activeTask != nil && store.appState != .feedback && store.appState != .timeUp {
                    if store.appState != .overtime {microButton(store.appState == .paused ? "play.fill":"pause.fill",title:store.appState == .paused ? L("继续"):L("暂停")){store.appState == .paused ? store.resume():store.pause()}}
                    microButton("checkmark",title:L("完成"),color:colors.sage){store.interruptForFeedback()}
                    microButton("nosign",title:L("中断"),color:colors.red){store.interruptTask()}
                }
            }.frame(height:26).padding(.horizontal,3)
        }.padding(.horizontal,10).padding(.top,10).padding(.bottom,9)
    }
    private func toggleExpanded(){guard store.appState != .timeUp,store.appState != .feedback else{return};store.isExpanded.toggle()}
    private func microButton(_ icon:String,title:String,color:Color?=nil,action:@escaping()->Void)->some View {
        Button(action:action){Image(systemName:icon).font(.system(size:10,weight:.semibold)).frame(width:24,height:24)}
            .buttonStyle(.plain).foregroundStyle(color ?? colors.secondary).help(title).accessibilityLabel(title)
    }

    private var panelShell:Color {Theme.color(hex:store.atlas.theme == .night ? 0x161B23:0xFAFAF7)}
    private var heroSurface:Color {presentation == .popover ? .clear:panelShell}
    private var focusGreen:Color {Theme.color(hex:store.atlas.theme == .night ? 0x4DC95E:0x389E47)}
    private var captureExpanded:Bool {newTaskFocused || !newTitle.isEmpty}
    private var progress:Double {min(1,store.elapsedSeconds/Double(max(1,store.activeTask?.plannedSeconds ?? 1)))}
    private var hero:some View {
        VStack(alignment:.leading,spacing:0){
            AtlasTrackView(theme:store.atlas.theme,state:store.appState,progress:progress,height:44,cornerRadius:10)
                .contentShape(Rectangle()).onTapGesture(perform:toggleExpanded).help(L("收起面板"))
            if let task=store.activeTask {
                VStack(alignment:.leading,spacing:9){
                    Text(task.title).font(.system(size:18,weight:.semibold)).lineLimit(2).fixedSize(horizontal:false,vertical:true).help(bindingLabel(domainID:task.domainID,milestoneID:task.milestoneID ?? task.goalID))
                    if store.appState == .feedback {feedbackForm}
                    else {
                        HStack(alignment:.center,spacing:6){
                            Text(PanelTimer.text(seconds:store.appState == .overtime ? Int(store.overtimeSeconds):store.remainingSeconds,overtime:store.appState == .overtime))
                                .font(.system(size:32,weight:.medium,design:.rounded)).monospacedDigit().tracking(-1)
                                .foregroundStyle(store.appState == .timeUp || store.appState == .overtime ? colors.amber:(store.appState == .paused ? colors.secondary:colors.text))
                                .minimumScaleFactor(0.8).lineLimit(1).layoutPriority(1)
                            Spacer(minLength:2)
                            if store.appState == .timeUp {heroButton("plus",title:L("继续超时"),tint:colors.amber){store.continueOvertime()}}
                            else if store.appState != .overtime {heroButton(store.appState == .paused ? "play.fill":"pause.fill",title:store.appState == .paused ? L("继续"):L("暂停")){store.appState == .paused ? store.resume():store.pause()}}
                            heroButton("checkmark",title:L("完成"),tint:.white,fill:focusGreen,size:34){store.interruptForFeedback()}
                            heroButton("nosign",title:L("中断"),quiet:true){store.interruptTask()}
                        }
                    }
                }.padding(14)
            } else {
                EmptyView()
            }
        }
    }
    private func heroButton(_ icon:String,title:String,tint:Color?=nil,fill:Color?=nil,size:CGFloat=32,quiet:Bool=false,action:@escaping()->Void)->some View {
        Button(action:action){Image(systemName:icon).font(.system(size:13,weight:.semibold)).frame(width:size,height:size)}
            .buttonStyle(PanelActionStyle(tint:tint ?? colors.secondary,fill:fill ?? .clear,quiet:quiet,danger:colors.red))
            .help(title).accessibilityLabel(title)
    }
    private var drawer:some View {
        VStack(spacing:10){
            VStack(spacing:6){
                HStack(spacing:3){ForEach(PanelTab.allCases,id:\.self){tab in
                    Button {selectedTab=tab;confirmingTaskID=nil;editingTask=nil;newTaskFocused=false} label:{
                        Image(systemName:tab.symbol)
                            .frame(maxWidth:.infinity).frame(height:28)
                            .overlay(alignment:.bottom){Capsule().fill(selectedTab==tab ? colors.text:.clear).frame(width:14,height:2)}
                            .contentShape(RoundedRectangle(cornerRadius:10))
                    }.buttonStyle(.plain).font(.system(size:12)).foregroundStyle(selectedTab==tab ? colors.text:colors.tertiary).help(tab.title).accessibilityLabel(tab.title).accessibilityAddTraits(selectedTab==tab ? .isSelected:[])
                }}.padding(3)
                ZStack {
                    VStack(spacing:2){miniMap;Button {selectedTab = .todo} label:{HStack(spacing:8){Image(systemName:"checklist");Text(store.visibleTasks.first?.title ?? "").font(.system(size:11)).lineLimit(1);Spacer(minLength:0);Image(systemName:"chevron.right").font(.system(size:9))}.foregroundStyle(colors.secondary).padding(.horizontal,7).frame(height:32).contentShape(Rectangle())}.buttonStyle(.plain).help(L("查看待办"))}
                        .opacity(selectedTab == .map ? 1:0).allowsHitTesting(selectedTab == .map).accessibilityHidden(selectedTab != .map)
                    switch selectedTab {
                    case .map:Color.clear.allowsHitTesting(false)
                    case .todo:
                        VStack(spacing:0){if let task=editingTask {TaskEditForm(store:store,task:task,onClose:{editingTask=nil}).id(task.id)} else {queueList}}
                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top).background(heroSurface,in:RoundedRectangle(cornerRadius:12))
                    case .milestones:PanelMilestonesView(store:store).background(heroSurface,in:RoundedRectangle(cornerRadius:12))
                    case .history:historyList.background(heroSurface,in:RoundedRectangle(cornerRadius:12))
                    }
                }.frame(height:182)
            }
            addBar
            if let errorMessage {Text(errorMessage).font(.system(size:11)).foregroundStyle(colors.red)}
        }.padding(10)
    }
    private var miniMap:some View {
        ZStack(alignment:.top){
            LittleCityAtlasWebView(world:store.achievementAtlas,history:store.history,theme:store.atlas.theme,camera:AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:0.48),mini:true,muted:store.atlas.muted,isVisible:selectedTab == .map,onEvent:{event in if event.event=="openMap" {store.showAtlas()}})
                .accessibilityLabel(L("打开大地图"))
            HStack(spacing:4){
                Menu {
                    ForEach(store.achievementAtlas.domains){domain in
                        Button(domain.name){perform{try store.updateAchievementAtlas{$0.activeDomainID=domain.id}}}
                    }
                } label:{
                    HStack(spacing:4){Circle().fill(Theme.color(hex:store.achievementAtlas.activeDomain.accent)).frame(width:5,height:5);Text(store.achievementAtlas.activeDomain.name).font(.custom("Songti SC",size:10.5)).lineLimit(1);Image(systemName:"chevron.down").font(.system(size:8))}
                        .padding(.horizontal,7).frame(height:23).background(colors.shell,in:Capsule())
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("切换领域"))
                Spacer(minLength:0)
                microButton("arrow.up.left.and.arrow.down.right",title:L("大地图")){store.showAtlas()}
            }.padding(7)
            if !store.achievementAtlas.pendingAchievements.isEmpty && store.appState != .timeUp {
                VStack{Spacer();HStack(spacing:6){
                    ForEach([true,false],id:\.self){focus in
                        let rewards=store.achievementAtlas.pendingAchievements.filter{$0.isFocusReward==focus}
                        if let first=rewards.first {AtlasIconButton(focus ? L("专注植物"):L("待放置成绩"),symbol:focus ? "leaf":"trophy",badge:rewards.count){store.requestAchievementPlacement(first.id)}}
                    }
                }}.padding(7)
            }
        }.frame(height:148).clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).strokeBorder(colors.borderHover,lineWidth:0.5))
    }
    private func syncBinding(){newDomainID=store.achievementAtlas.activeDomainID;newMilestoneID=defaultMilestone(in:newDomainID)}
    private func defaultMilestone(in id:UUID?)->UUID? {
        let list=store.achievementAtlas.milestones.filter{$0.domainID==id}
        return (list.first{$0.progress<1} ?? list.last)?.id
    }
    private var queueList:some View {
        ScrollView {
            VStack(spacing:0){
                if store.visibleTasks.isEmpty {Image(systemName:"checkmark").font(.system(size:20,weight:.light)).foregroundStyle(colors.secondary).frame(maxWidth:.infinity).frame(height:90).accessibilityLabel(L("暂无待办"))}
                ForEach(store.visibleTasks){task in
                    HStack(spacing:8){
                        Button{selectTask(task.id)} label:{HStack(spacing:8){Image(systemName:"play.fill").font(.system(size:10)).foregroundStyle(colors.secondary);Text(task.title).font(.system(size:12)).lineLimit(1);Spacer(minLength:0)}.frame(height:36).contentShape(Rectangle())}.buttonStyle(.plain)
                        if confirmingTaskID==task.id {
                            Button(L("替换")){perform{try store.replaceActiveTask(id:task.id);store.isExpanded=true};confirmingTaskID=nil}
                                .buttonStyle(PanelReviewButtonStyle(colors:colors,fill:colors.red,height:24,fontSize:11.5,weight:.semibold))
                            AtlasIconButton(L("取消替换"),symbol:"xmark",size:22){confirmingTaskID=nil}
                        } else {
                            if let domain=store.achievementAtlas.domains.first(where:{$0.id==task.domainID}) {Circle().fill(Theme.color(hex:domain.accent)).frame(width:5,height:5).help(bindingLabel(domainID:task.domainID,milestoneID:task.milestoneID))}
                            Text(shortDuration(Double(task.plannedSeconds))).font(.system(size:10.5)).monospacedDigit().foregroundStyle(colors.secondary).onTapGesture{selectTask(task.id)}
                            Menu {
                                Button(L("编辑"),systemImage:"pencil"){editingTask=task;confirmingTaskID=nil}
                                Button(L("删除"),systemImage:"trash",role:.destructive){perform{try store.removeTask(id:task.id)}}
                            } label:{Image(systemName:"ellipsis").frame(width:24,height:24)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(L("编辑或删除")).accessibilityLabel(L("编辑或删除待办"))
                        }
                    }.padding(.horizontal,10).frame(height:36).background(confirmingTaskID==task.id ? colors.red.opacity(0.07):.clear)
                        .contextMenu{Button(L("编辑")){editingTask=task;confirmingTaskID=nil};Button(L("删除"),role:.destructive){perform{try store.removeTask(id:task.id)}}}
                }
            }
        }.scrollIndicators(.hidden).frame(maxHeight:.infinity)
    }
    private var addBar:some View {
        VStack(spacing:6){
            HStack(spacing:8){
                TextField(L("新任务…"),text:$newTitle).textFieldStyle(.plain).font(.system(size:12)).focused($newTaskFocused).onSubmit(addTask).accessibilityLabel(L("新任务名称"))
                Button(action:addTask){Image(systemName:"return").font(.system(size:11)).frame(width:22,height:22)}.buttonStyle(.plain).disabled(newTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityLabel(L("添加任务"))
            }
            if captureExpanded {HStack(spacing:6){
                Menu {
                    Button(L("不绑定目标")){newDomainID=nil;newMilestoneID=nil}
                    Divider()
                    ForEach(store.achievementAtlas.domains){domain in
                        let all=store.achievementAtlas.milestones.filter{$0.domainID==domain.id}
                        let pending=all.filter{$0.progress<1}
                        let targets=pending.isEmpty ? Array(all.suffix(1)):pending
                        if targets.isEmpty {Button(domain.name){newDomainID=domain.id;newMilestoneID=nil}}
                        ForEach(targets){m in Button("\(domain.name) · \(m.title)  \(m.completedSteps)/\(m.targetSteps)"){newDomainID=domain.id;newMilestoneID=m.id}}
                    }
                } label:{
                    HStack(spacing:4){Circle().fill(newDomainID == nil ? colors.tertiary:Theme.color(hex:store.achievementAtlas.domains.first{$0.id==newDomainID}?.accent ?? 0x7FA372)).frame(width:5,height:5);Text(bindingLabel(domainID:newDomainID,milestoneID:newMilestoneID)).font(.system(size:10)).lineLimit(1)}
                }.menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true).accessibilityLabel(L("绑定领域与目标"))
                Spacer(minLength:0)
                HStack(spacing:1){ForEach([25,60,120],id:\.self){minutes in
                    Button(minutes == 25 ? "25m":"\(minutes/60)h"){newMinutes=minutes}.buttonStyle(.plain).font(.system(size:10,weight:.semibold)).foregroundStyle(newMinutes==minutes ? colors.activeText:colors.secondary).padding(.horizontal,5.5).frame(height:18).background(newMinutes==minutes ? colors.active:.clear,in:RoundedRectangle(cornerRadius:5)).accessibilityLabel(L("预计 {0} 分钟", minutes))
                }}.padding(2).background(colors.chip,in:RoundedRectangle(cornerRadius:7)).fixedSize()
            }}
        }.padding(.horizontal,10).padding(.vertical,7)
    }
    private func bindingLabel(domainID:UUID?,milestoneID:UUID?)->String {
        guard let domain=store.achievementAtlas.domains.first(where:{$0.id==domainID}) else{return L("绑定目标")}
        return domain.name + (store.achievementAtlas.milestones.first{$0.id==milestoneID}.map{" · \($0.title)"} ?? "")
    }
    private var historyList:some View {HistoryPanel(store:store)}
    private var feedbackForm:some View {
        VStack(spacing:9){
            HStack {
                AtlasOutcomeBadge(outcome:store.feedbackOutcome);Spacer()
                Text("\(shortDuration(store.elapsedSeconds)) / \(shortDuration(Double(store.activeTask?.plannedSeconds ?? 0)))"+(store.overtimeSeconds>0 ? " (+\(shortDuration(store.overtimeSeconds)))":""))
                    .font(.system(size:10.5)).monospacedDigit().foregroundStyle(colors.secondary)
            }
            ZStack(alignment:.topLeading){
                if feedback.isEmpty {Text(store.feedbackOutcome == .interrupted ? L("中断原因…"):L("写一句复盘…")).foregroundStyle(colors.tertiary).padding(.horizontal,11).padding(.vertical,9)}
                PlainTextEditor(text:$feedback,isFocused:Binding(get:{feedbackFocused},set:{feedbackFocused=$0}),label:L("复盘内容")).padding(.horizontal,6).padding(.vertical,4)
            }.font(.system(size:12.5)).frame(height:66).modifier(AtlasCard(radius:11))
            HStack(spacing:10){
                if store.feedbackOutcome == .interrupted {
                    HStack(spacing:6){
                        Toggle(L("放回待办"),isOn:$store.returnInterruptedToQueue).labelsHidden()
                            .toggleStyle(.switch).controlSize(.mini).tint(colors.red)
                        Button(L("放回待办")){store.returnInterruptedToQueue.toggle()}
                            .buttonStyle(.plain).font(.system(size:12)).foregroundStyle(colors.secondary)
                    }
                } else {feedbackBackButton}
                Spacer(minLength:0)
                if store.feedbackOutcome == .interrupted {feedbackBackButton}
                Button(store.feedbackOutcome == .interrupted ? L("确认中断"):(feedback.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? L("完成"):L("保存")),action:archive)
                    .buttonStyle(PanelReviewButtonStyle(colors:colors,fill:store.feedbackOutcome == .interrupted ? colors.red:focusGreen))
                    .contentTransition(.opacity)
                    .animation(reduceMotion ? nil:.easeInOut(duration:0.15),value:feedback.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    .keyboardShortcut(.return,modifiers:.command)
            }
        }.onAppear{feedbackFocused=true}
    }
    private var feedbackBackButton:some View {
        Button(L("返回")){store.returnFromFeedback()}
            .buttonStyle(PanelReviewButtonStyle(colors:colors,weight:.regular))
    }

    private func selectTask(_ id: UUID) {
        if store.appState == .idle {
            if store.startTask(id: id) { store.isExpanded = true; selectedTab = .map }
        } else if store.appState != .feedback && store.appState != .timeUp { confirmingTaskID = id; shakeTrigger += 1 }
    }
    private func addTask() {
        guard !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        perform { try store.addTask(title: newTitle, plannedSeconds: newMinutes * 60, domainID:newDomainID,milestoneID:newMilestoneID); newTitle = "";newTaskFocused=false }
    }
    private func archive() {
        perform { try store.archive(tags: [], notes: feedback.trimmingCharacters(in: .whitespacesAndNewlines)); feedback = "" }
    }
    private func perform(_ operation: () throws -> Void) {
        do { try operation(); errorMessage = nil }
        catch { errorMessage = error.localizedDescription }
    }
    private func shortDuration(_ seconds: Double) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return minutes >= 60 && minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes)m"
    }
}

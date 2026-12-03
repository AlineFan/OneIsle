import SwiftUI

enum IslandPresentation { case notch, menuBar }

struct IslandView: View {
    @Bindable var store: FocusStore
    var presentation: IslandPresentation = .notch
    var fixedAnimationFrame: Int?
    @State private var showHistory = false
    @State private var editingTask:FocusTask?
    @State private var newDomainID: UUID?
    @State private var newMilestoneID: UUID?
    @State private var confirmingTaskID: UUID?
    @State private var newTitle = ""
    @State private var newMinutes = 25
    @State private var feedback = ""
    @State private var errorMessage: String?
    @State private var hoveredHeader = false
    @State private var shakeTrigger = 0
    @State private var historyHeight: CGFloat = 48
    @FocusState private var feedbackFocused: Bool
    @FocusState private var newTaskFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expanded: Bool {
        store.isExpanded || store.appState == .timeUp || store.appState == .feedback
    }
    private var colors: AtlasUIColors { AtlasUIColors(night: store.atlas.theme == .night) }
    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: presentation == .notch ? 0 : 20,
                               bottomLeadingRadius: presentation == .notch ? 24 : 20,
                               bottomTrailingRadius: presentation == .notch ? 24 : 20,
                               topTrailingRadius: presentation == .notch ? 0 : 20)
    }

    var body: some View {
        let motionReduced = reduceMotion
        VStack(spacing: 0) {
            header
            if expanded {
                drawer
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: 356)
        .background(colors.shell).clipShape(shape)
        .overlay(shape.strokeBorder(store.appState == .timeUp ? colors.amber.opacity(0.55) : colors.ink.opacity(0.14), lineWidth: 1)
            .mask(Rectangle().padding(.top, presentation == .notch ? 1 : 0)))
        .shadow(color: .black.opacity(store.atlas.theme == .night ? 0.72:0.24), radius: presentation == .notch ? 30 : 35, x: 0, y: presentation == .notch ? 24 : 28)
        .shadow(color: .black.opacity(store.atlas.theme == .night ? 0.45:0.10), radius: 8, x: 0, y: 4)
        .background { if store.appState == .timeUp { amberGlow } }
        .scaleEffect(hoveredHeader && !expanded && presentation == .notch && !reduceMotion ? 1.008 : 1, anchor: .top)
        .offset(y: hoveredHeader && !expanded && presentation == .notch && !reduceMotion ? 1.5 : 0)
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakeTrigger) { view, offset in
            view.offset(x: motionReduced ? 0 : offset)
        } keyframes: { _ in
            LinearKeyframe(-7, duration: 0.068)
            LinearKeyframe(6, duration: 0.076)
            LinearKeyframe(-4, duration: 0.076)
            LinearKeyframe(2, duration: 0.076)
            LinearKeyframe(0, duration: 0.084)
        }
        .animation(reduceMotion ? nil : Theme.spring, value: expanded)
        .animation(reduceMotion ? nil : Theme.spring, value: hoveredHeader)
        .font(Theme.bodyFont).foregroundStyle(colors.text)
        .environment(\.colorScheme, store.atlas.theme == .night ? .dark : .light)
        .onAppear {syncBinding()}
        .onChange(of:store.achievementAtlas.activeDomainID){_,_ in editingTask=nil;confirmingTaskID=nil;syncBinding()}
        .onChange(of:store.achievementAtlas.domains.map(\.id)){_,ids in if let id=newDomainID,!ids.contains(id) {syncBinding()}}
        .onChange(of: store.isExpanded) { _, isExpanded in
            if !isExpanded { confirmingTaskID = nil;editingTask=nil }
        }
        .onChange(of: store.appState) { _, state in
            confirmingTaskID = nil
            errorMessage = nil
            if state == .feedback { feedback = ""; feedbackFocused = true }
        }
    }

    private var header:some View {
        VStack(spacing:8){
            AtlasTrackView(theme:store.atlas.theme,state:store.appState,progress:min(1,store.elapsedSeconds/Double(max(1,store.activeTask?.plannedSeconds ?? 1))),height:44)
                .contentShape(Rectangle()).onTapGesture(perform:toggleExpanded)
            HStack(spacing:6){
                Circle().fill(store.activeTask == nil ? colors.tertiary:(store.appState == .paused ? colors.tertiary:(store.appState == .timeUp || store.appState == .overtime ? colors.amber:colors.sage))).frame(width:6.5,height:6.5)
                Text(store.activeTask?.title ?? "等待专注").font(.system(size:13,weight:.medium)).lineLimit(1).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle()).onTapGesture(perform:toggleExpanded)
                Text(store.timerText).font(.system(size:12.5,weight:.semibold)).monospacedDigit().foregroundStyle(store.appState == .overtime || store.appState == .timeUp ? colors.amber:colors.secondary)
                if store.activeTask != nil && store.appState != .feedback && store.appState != .timeUp {
                    if store.appState != .overtime {microButton(store.appState == .paused ? "play.fill":"pause.fill",title:store.appState == .paused ? "继续":"暂停"){store.appState == .paused ? store.resume():store.pause()}}
                    microButton("checkmark",title:"完成",color:colors.sage){store.interruptForFeedback()}
                    microButton("nosign",title:"中断",color:colors.red){store.interruptTask()}
                }
            }.frame(height:26).padding(.horizontal,3)
        }.padding(.horizontal,10).padding(.top,10).padding(.bottom,9).onHover{hoveredHeader=$0}
    }
    private func toggleExpanded(){guard store.appState != .timeUp,store.appState != .feedback else{return};store.isExpanded.toggle()}
    private func microButton(_ icon:String,title:String,color:Color?=nil,action:@escaping()->Void)->some View {
        Button(action:action){Image(systemName:icon).font(.system(size:10,weight:.semibold)).frame(width:24,height:24).background(colors.chip,in:Circle())}
            .buttonStyle(.plain).foregroundStyle(color ?? colors.secondary).help(title).accessibilityLabel(title)
    }

    private var amberGlow: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion || fixedAnimationFrame != nil)) { timeline in
            let wave = reduceMotion || fixedAnimationFrame != nil ? 0 : (1 - cos(timeline.date.timeIntervalSinceReferenceDate * .pi * 2 / 2.2)) / 2
            shape.fill(colors.amber.opacity(0.22 + 0.16 * wave)).blur(radius: 12 + 8 * wave)
        }.accessibilityHidden(true)
    }

    private var drawer:some View {
        VStack(spacing:10){
            if store.appState == .feedback {feedbackForm} else {miniMap}
            VStack(spacing:5){
                HStack {
                    Text(editingTask != nil ? "编辑待办":(showHistory ? "记录":"待办"));Text("\(showHistory ? store.history.count:store.visibleTasks.count)").monospacedDigit().opacity(0.7)
                    Spacer()
                    microButton("clock",title:showHistory ? "待办":"历史记录"){showHistory.toggle();confirmingTaskID=nil;editingTask=nil}
                }.font(.system(size:11,weight:.semibold)).foregroundStyle(colors.tertiary).padding(.horizontal,4).frame(height:20)
                VStack(spacing:0){
                    if let task=editingTask {TaskEditForm(store:store,task:task,onClose:{editingTask=nil}).id(task.id)}
                    else if showHistory {historyList} else {queueList;Divider();addBar}
                }.background(colors.strong,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).strokeBorder(colors.border,lineWidth:0.5))
            }
            if let errorMessage {Text(errorMessage).font(.system(size:11)).foregroundStyle(colors.red)}
        }.padding(10).overlay(alignment:.top){Rectangle().fill(colors.border).frame(height:0.5)}
    }
    private var miniMap:some View {
        ZStack(alignment:.top){
            LittleCityAtlasWebView(world:store.achievementAtlas,history:store.history,theme:store.atlas.theme,camera:AtlasCamera(center:store.achievementAtlas.activeDomain.center,zoom:0.48),mini:true,onEvent:{event in if event.event=="openMap" {store.showAtlas()}})
                .accessibilityLabel("打开大地图")
            HStack(spacing:4){
                Button(action:cycleDomain){
                    HStack(spacing:4){Circle().fill(Theme.color(hex:store.achievementAtlas.activeDomain.accent)).frame(width:5,height:5);Text(store.achievementAtlas.activeDomain.name).font(.custom("Songti SC",size:10.5)).lineLimit(1);Text(domainProgress).font(.system(size:9.5)).monospacedDigit().foregroundStyle(colors.secondary)}
                        .padding(.horizontal,7).frame(height:23).background(colors.shell,in:Capsule())
                }.buttonStyle(.plain).help("切换领域")
                Spacer(minLength:0)
                microButton(store.atlas.theme == .day ? "sun.max":"moon",title:"昼夜切换"){toggleTheme()}
                microButton("arrow.up.left.and.arrow.down.right",title:"大地图"){store.showAtlas()}
            }.padding(7)
            if !store.achievementAtlas.pendingAchievements.isEmpty && store.appState != .timeUp {
                VStack{Spacer();AtlasIconButton("待放置成绩",symbol:"trophy",badge:store.achievementAtlas.pendingAchievements.count){store.showAtlas()}}.padding(7)
            }
            if store.appState == .timeUp {VStack{Spacer();timeUpActions}.padding(7)}
        }.frame(height:128).clipShape(RoundedRectangle(cornerRadius:14)).overlay(RoundedRectangle(cornerRadius:14).strokeBorder(colors.borderHover,lineWidth:0.5))
    }
    private var domainProgress:String {
        let list=store.achievementAtlas.milestones.filter{$0.domainID==store.achievementAtlas.activeDomainID}
        return "\(list.reduce(0){$0+$1.completedSteps})/\(list.reduce(0){$0+$1.targetSteps})"
    }
    private func syncBinding(){newDomainID=store.achievementAtlas.activeDomainID;newMilestoneID=defaultMilestone(in:newDomainID)}
    private func defaultMilestone(in id:UUID?)->UUID? {
        let list=store.achievementAtlas.milestones.filter{$0.domainID==id}
        return (list.first{$0.progress<1} ?? list.last)?.id
    }
    private func cycleDomain(){
        let list=store.achievementAtlas.domains,index=list.firstIndex{$0.id==store.achievementAtlas.activeDomainID} ?? 0
        perform{try store.updateAchievementAtlas{$0.activeDomainID=list[(index+1)%list.count].id}}
    }
    private var queueList:some View {
        ScrollView {
            VStack(spacing:0){
                if store.visibleTasks.isEmpty {Text("暂无待办").font(.system(size:11.5)).foregroundStyle(colors.tertiary).frame(maxWidth:.infinity).frame(height:40)}
                ForEach(store.visibleTasks){task in
                    HStack(spacing:8){
                        Button{selectTask(task.id)} label:{HStack(spacing:8){Image(systemName:"circle").font(.system(size:11)).foregroundStyle(colors.tertiary);Text(task.title).font(.system(size:12)).lineLimit(1);Spacer(minLength:0)}.contentShape(Rectangle())}.buttonStyle(.plain)
                        if confirmingTaskID==task.id {
                            AtlasIconButton("替换当前任务",symbol:"arrow.triangle.2.circlepath",primary:true,size:24){perform{try store.replaceActiveTask(id:task.id)};confirmingTaskID=nil}
                            microButton("xmark",title:"取消替换"){confirmingTaskID=nil}
                        } else {
                            if let domain=store.achievementAtlas.domains.first(where:{$0.id==task.domainID}) {Circle().fill(Theme.color(hex:domain.accent)).frame(width:5,height:5).help(bindingLabel(domainID:task.domainID,milestoneID:task.milestoneID))}
                            Text(shortDuration(Double(task.plannedSeconds))).font(.system(size:10.5)).monospacedDigit().foregroundStyle(colors.secondary).onTapGesture{selectTask(task.id)}
                            microButton("pencil",title:"编辑待办"){editingTask=task;confirmingTaskID=nil}
                        }
                    }.padding(.horizontal,10).frame(height:36).background(confirmingTaskID==task.id ? colors.red.opacity(0.07):.clear)
                        .overlay(alignment:.bottom){if task.id != store.visibleTasks.last?.id {Rectangle().fill(colors.border).frame(height:0.5).padding(.leading,30).padding(.trailing,10)}}
                        .contextMenu{Button("编辑"){editingTask=task;confirmingTaskID=nil};Button("删除",role:.destructive){perform{try store.removeTask(id:task.id)}}}
                }
            }
        }.scrollIndicators(.hidden).frame(height:min(112,max(40,CGFloat(store.visibleTasks.count)*36)))
    }
    private var addBar:some View {
        VStack(spacing:6){
            HStack(spacing:8){
                Image(systemName:"plus").font(.system(size:11)).foregroundStyle(colors.tertiary)
                TextField("新任务…",text:$newTitle).textFieldStyle(.plain).font(.system(size:12)).focused($newTaskFocused).onSubmit(addTask).accessibilityLabel("新任务名称")
                Button(action:addTask){Image(systemName:"return").font(.system(size:11)).frame(width:22,height:22)}.buttonStyle(.plain).disabled(newTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityLabel("添加任务")
            }
            HStack(spacing:6){
                Menu {
                    Button("不绑定目标"){newDomainID=nil;newMilestoneID=nil}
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
                }.menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true).accessibilityLabel("绑定领域与目标")
                Spacer(minLength:0)
                HStack(spacing:1){ForEach([25,60,120],id:\.self){minutes in
                    Button(minutes == 25 ? "25m":"\(minutes/60)h"){newMinutes=minutes}.buttonStyle(.plain).font(.system(size:10,weight:.semibold)).foregroundStyle(newMinutes==minutes ? colors.activeText:colors.secondary).padding(.horizontal,5.5).frame(height:18).background(newMinutes==minutes ? colors.active:.clear,in:RoundedRectangle(cornerRadius:5)).accessibilityLabel("预计 \(minutes) 分钟")
                }}.padding(2).background(colors.chip,in:RoundedRectangle(cornerRadius:7)).fixedSize()
            }
        }.padding(.horizontal,10).padding(.vertical,8)
    }
    private func bindingLabel(domainID:UUID?,milestoneID:UUID?)->String {
        guard let domain=store.achievementAtlas.domains.first(where:{$0.id==domainID}) else{return "绑定目标"}
        return domain.name + (store.achievementAtlas.milestones.first{$0.id==milestoneID}.map{" · \($0.title)"} ?? "")
    }
    private var historyList:some View {
        ScrollView {
            VStack(spacing:0){ForEach(store.history){record in
                VStack(alignment:.leading,spacing:4){
                    HStack(spacing:8){
                        AtlasOutcomeBadge(outcome:record.outcome ?? (record.overtimeSeconds>0 ? .completedOvertime:.completedOnTime))
                        Text(record.task.title).font(.system(size:12,weight:.medium)).lineLimit(1)
                        Spacer(minLength:0)
                        Text("\(shortDuration(record.focusedSeconds)) · \(record.endedAt.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute(.twoDigits)))")
                            .font(.system(size:10.5)).monospacedDigit().foregroundStyle(colors.secondary).fixedSize()
                    }
                    if !record.notes.isEmpty {Text(record.notes).font(.system(size:11.5)).foregroundStyle(colors.secondary).lineSpacing(3)}
                }.padding(.horizontal,11).padding(.vertical,9)
            }}.background(GeometryReader{geometry in Color.clear.preference(key:HistoryHeightKey.self,value:geometry.size.height)})
        }.onPreferenceChange(HistoryHeightKey.self){historyHeight=$0}.frame(height:min(112,max(40,historyHeight))).scrollIndicators(.hidden)
    }
    private var timeUpActions:some View {
        HStack(spacing:8){
            Button {store.continueOvertime()} label:{Image(systemName:"play.fill")}.buttonStyle(AtlasButtonStyle(kind:.amber,iconOnly:true,height:30)).help("继续超时").accessibilityLabel("继续超时")
            AtlasIconButton("完成",symbol:"checkmark",primary:true,size:30){store.interruptForFeedback()}
        }.padding(10).modifier(AtlasCard(radius:16,strong:true)).overlay(RoundedRectangle(cornerRadius:16).strokeBorder(colors.amber.opacity(0.36),lineWidth:0.5))
    }
    private var feedbackForm:some View {
        VStack(spacing:9){
            HStack {
                AtlasOutcomeBadge(outcome:store.feedbackOutcome);Spacer()
                Text("\(shortDuration(store.elapsedSeconds)) / \(shortDuration(Double(store.activeTask?.plannedSeconds ?? 0)))"+(store.overtimeSeconds>0 ? " (+\(shortDuration(store.overtimeSeconds)))":""))
                    .font(.system(size:10.5)).monospacedDigit().foregroundStyle(colors.secondary)
            }
            ZStack(alignment:.topLeading){
                if feedback.isEmpty {Text(store.feedbackOutcome == .interrupted ? "中断原因…":"写一句复盘…").foregroundStyle(colors.tertiary).padding(.horizontal,11).padding(.vertical,9)}
                TextEditor(text:$feedback).scrollContentBackground(.hidden).scrollIndicators(.hidden).padding(.horizontal,6).padding(.vertical,4)
                    .focused($feedbackFocused).accessibilityLabel("复盘内容")
            }.font(.system(size:12.5)).frame(height:66).modifier(AtlasCard(radius:11))
            HStack(spacing:8){
                if store.feedbackOutcome == .interrupted {
                    HStack(spacing:7){
                        Button {store.returnInterruptedToQueue.toggle()} label:{
                            Capsule().fill(store.returnInterruptedToQueue ? colors.red:colors.chip).frame(width:28,height:16)
                                .overlay(alignment:store.returnInterruptedToQueue ? .trailing:.leading){Circle().fill(.white).frame(width:12,height:12).padding(2)}
                        }.buttonStyle(.plain).accessibilityLabel("放回待办").accessibilityValue(store.returnInterruptedToQueue ? "开启":"关闭")
                        Text("放回待办").font(.system(size:11.5)).foregroundStyle(colors.secondary)
                    }
                } else {AtlasIconButton("返回",symbol:"arrow.uturn.backward"){store.returnFromFeedback()}}
                Spacer(minLength:0)
                if store.feedbackOutcome == .interrupted {AtlasIconButton("返回",symbol:"arrow.uturn.backward"){store.returnFromFeedback()}}
                AtlasIconButton("跳过复盘",symbol:"forward.end"){archive(skip:true)}
                AtlasIconButton("归档",symbol:"checkmark",primary:true){archive(skip:false)}.keyboardShortcut(.return,modifiers:.command)
            }.font(.system(size:12,weight:.medium))
        }.padding(12).modifier(AtlasCard(radius:16,strong:true)).onAppear{feedbackFocused=true}
    }
    private func toggleTheme(){perform{var p=store.atlas;p.theme=p.theme == .day ? .night:.day;try store.saveAtlasPreferences(p)}}

    private func selectTask(_ id: UUID) {
        if store.appState == .idle {
            if store.startTask(id: id) { store.isExpanded = true; showHistory = false }
        } else if store.appState != .feedback && store.appState != .timeUp { confirmingTaskID = id; shakeTrigger += 1 }
    }
    private func addTask() {
        guard !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        perform { try store.addTask(title: newTitle, plannedSeconds: newMinutes * 60, domainID:newDomainID,milestoneID:newMilestoneID); newTitle = "" }
    }
    private func archive(skip: Bool) {
        perform { try store.archive(tags: [], notes: skip ? "" : feedback.trimmingCharacters(in: .whitespacesAndNewlines)); feedback = "" }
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

private struct HistoryHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 48
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct IslandGlyph: View {
    enum Kind { case play, pause, check, close, plus, history }
    let kind: Kind
    var size: CGFloat = 12
    init(_ kind: Kind, size: CGFloat = 12) { self.kind = kind; self.size = size }
    var body: some View {
        Canvas { context, bounds in
            context.scaleBy(x: bounds.width / 16, y: bounds.height / 16)
            var path = Path()
            switch kind {
            case .play:
                path.move(to: CGPoint(x: 4.5, y: 3.2)); path.addLine(to: CGPoint(x: 13, y: 8))
                path.addLine(to: CGPoint(x: 4.5, y: 12.8)); path.closeSubpath()
            case .pause:
                for x in [4, 9] { path.addRoundedRect(in: CGRect(x: x, y: 3, width: 3, height: 10), cornerSize: CGSize(width: 1, height: 1)) }
            case .check:
                path.move(to: CGPoint(x: 3.5, y: 8.5)); path.addLine(to: CGPoint(x: 6.5, y: 11.5)); path.addLine(to: CGPoint(x: 12.5, y: 5))
            case .close:
                path.move(to: CGPoint(x: 4, y: 4)); path.addLine(to: CGPoint(x: 12, y: 12))
                path.move(to: CGPoint(x: 12, y: 4)); path.addLine(to: CGPoint(x: 4, y: 12))
            case .plus:
                path.move(to: CGPoint(x: 8, y: 3)); path.addLine(to: CGPoint(x: 8, y: 13))
                path.move(to: CGPoint(x: 3, y: 8)); path.addLine(to: CGPoint(x: 13, y: 8))
            case .history:
                path.addEllipse(in: CGRect(x: 2.5, y: 2.5, width: 11, height: 11))
                path.move(to: CGPoint(x: 8, y: 5)); path.addLine(to: CGPoint(x: 8, y: 8.2)); path.addLine(to: CGPoint(x: 10.2, y: 9.5))
            }
            if kind == .play || kind == .pause { context.fill(path, with: .foreground) }
            else { context.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: kind == .check ? 2.2 : 1.8, lineCap: .round, lineJoin: .round)) }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

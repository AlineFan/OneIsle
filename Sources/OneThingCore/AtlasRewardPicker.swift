import AppKit
import SwiftUI

/// Names identify the upstream assets; source determines the available catalog.
struct AtlasRewardPicker:View {
    @Binding var selection:AchievementKind
    let focus:Bool
    let night:Bool
    let roof:UInt32
    var previewHeight:CGFloat=52
    @State private var category=0
    private var colors:AtlasUIColors {AtlasUIColors(night:night)}
    private var choices:[AchievementKind] {
        if focus || category==0 {return AchievementKind.focusChoices}
        return AchievementKind.allCases.filter{group($0)==category}
    }
    private func group(_ kind:AchievementKind)->Int {kind.isDecoration ? 2:(kind.isPlant ? 0:1)}
    var body:some View {
        VStack(spacing:8){
            if !focus {
                HStack(spacing:6){
                    ForEach(0..<3){index in
                        Button{category=index} label:{
                            HStack(spacing:5){
                                Image(systemName:["leaf","building.2","party.popper"][index]).font(.system(size:13))
                                Text([L("植物"),L("建筑"),L("庆典")][index]).font(.system(size:11,weight:.medium))
                            }.frame(maxWidth:.infinity).frame(height:30)
                                .foregroundStyle(category==index ? colors.text:colors.secondary)
                                .background(category==index ? colors.chip:.clear,in:RoundedRectangle(cornerRadius:9))
                        }.buttonStyle(.plain).help([L("植物"),L("建筑"),L("庆典")][index])
                            .accessibilityLabel([L("植物"),L("建筑"),L("庆典")][index]).accessibilityAddTraits(category==index ? .isSelected:[])
                    }
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:4),spacing:6){
                ForEach(choices,id:\.self){kind in
                    Button{selection=kind} label:{
                        VStack(spacing:2){
                            AtlasRewardPreview(kind:kind,focus:focus,night:night,roof:roof).frame(height:previewHeight)
                            Text(kind.title).font(.system(size:10.5,weight:.medium)).foregroundStyle(colors.text)
                                .lineLimit(1).minimumScaleFactor(0.85).frame(height:14)
                        }.padding(.vertical,3).frame(maxWidth:.infinity)
                            .background(selection==kind ? colors.chip:.clear,in:RoundedRectangle(cornerRadius:11))
                            .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(selection==kind ? colors.text.opacity(0.65):.clear,lineWidth:1.5))
                            .contentShape(RoundedRectangle(cornerRadius:11))
                    }.buttonStyle(RewardChoiceStyle()).help(kind.title).accessibilityLabel(kind.title)
                        .accessibilityAddTraits(selection==kind ? .isSelected:[])
                }
            }
        }.onAppear{category=group(selection)}.onChange(of:selection){_,value in category=group(value)}
    }
}

enum AtlasRewardAssets {
    private static var cache:[String:NSImage]=[:]
    static func name(_ kind:AchievementKind,focus:Bool,night:Bool,roof:UInt32)->String {
        let chosenRoof=AchievementAtlas.roofs.contains(roof) ? roof:AchievementAtlas.roofs[0]
        let color = !focus && [.cottage,.academyHall,.barn].contains(kind) ? String(format:"-%06X",chosenRoof):""
        return "reward-\(kind.rawValue)-\(focus ? "focus":"manual")-\(night ? "night":"day")\(color)"
    }
    static func image(_ kind:AchievementKind,focus:Bool,night:Bool,roof:UInt32)->NSImage? {
        let key=name(kind,focus:focus,night:night,roof:roof)
        if let image=cache[key] {return image}
        #if SWIFT_PACKAGE
        let url=Bundle.module.url(forResource:key,withExtension:"png")
        #else
        let url=Bundle.main.url(forResource:key,withExtension:"png")
        #endif
        guard let url,let image=NSImage(contentsOf:url) else{return nil}
        cache[key]=image
        return image
    }
}

struct AtlasRewardPreview:View {
    let kind:AchievementKind
    let focus:Bool
    let night:Bool
    let roof:UInt32
    var body:some View {
        Group {
            if let image=AtlasRewardAssets.image(kind,focus:focus,night:night,roof:roof) {
                Image(nsImage:image).resizable().interpolation(.high).scaledToFit()
            } else {Image(systemName:"photo.badge.exclamationmark")}
        }.padding(3).allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct RewardChoiceStyle:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration:Configuration)->some View {
        configuration.label.opacity(configuration.isPressed ? 0.7:1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97:1)
    }
}

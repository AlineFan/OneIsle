import SwiftUI

// one_thing_apple_hig (1).html tokens; map pigments remain in AtlasPalette.
struct AtlasUIColors {
    let night:Bool
    private func color(_ day:UInt32,_ dark:UInt32)->Color {Theme.color(hex:night ? dark:day)}
    var shell:Color {color(0xFAF7F0,0x161B23).opacity(night ? 0.92:0.94)}
    var header:Color {color(0xFBF8F0,0x151D27).opacity(night ? 0.95:0.96)}
    var card:Color {color(0xFAF6EC,0x111923).opacity(night ? 0.82:0.86)}
    var strong:Color {color(0xFFFDF8,0x1E2530).opacity(night ? 0.94:0.95)}
    var hover:Color {color(0xFFFDF8,0x1A2431).opacity(night ? 0.86:0.92)}
    var ink:Color {color(0x3A2E22,0xF0E2C6)}
    var border:Color {ink.opacity(night ? 0.11:0.10)}
    var borderHover:Color {ink.opacity(night ? 0.24:0.22)}
    var text:Color {color(0x221A12,0xF4EFE2)}
    var secondary:Color {color(0x2A2118,0xF2EAD6).opacity(0.58)}
    var tertiary:Color {color(0x2A2118,0xF2EAD6).opacity(0.34)}
    var chip:Color {color(0x3A2E22,0xF2E8D2).opacity(night ? 0.09:0.06)}
    var active:Color {color(0x2A2118,0xF0E6CE)}
    var activeText:Color {color(0xFAF6EC,0x141B24)}
    var red:Color {color(0xC44A32,0xE86D54)}
    var amber:Color {color(0xC97C16,0xF5AD3C)}
    var sage:Color {color(0x4D8858,0x67C27B)}
    var cobalt:Color {color(0x3E739E,0x6CB0E3)}
    func outcome(_ value:FocusOutcome)->Color {
        switch value {case .completedEarly:return cobalt;case .completedOnTime:return sage;case .completedOvertime:return amber;case .interrupted:return red}
    }
}
struct AtlasCard:ViewModifier {
    var radius:CGFloat=13
    var strong=false
    @Environment(\.colorScheme) private var scheme
    func body(content:Content)->some View {
        let colors=AtlasUIColors(night:scheme == .dark)
        content.background(strong ? colors.strong:colors.card,in:RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(colors.border,lineWidth:0.5))
    }
}
struct AtlasButtonStyle:ButtonStyle {
    enum Kind {case normal,primary,amber,danger,selected}
    var kind:Kind = .normal
    var iconOnly=false
    var height:CGFloat=30
    var horizontalPadding:CGFloat=11
    var fontSize:CGFloat=12
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @State private var hovering=false
    func makeBody(configuration:Configuration)->some View {
        let c=AtlasUIColors(night:scheme == .dark)
        let foreground=kind == .primary ? Theme.color(hex:0xFFFBF4) : (kind == .selected ? c.activeText : (kind == .amber ? c.amber : (kind == .danger && hovering ? c.red:c.text)))
        let background=kind == .primary ? c.red : (kind == .selected ? c.active : (kind == .amber ? c.amber.opacity(0.14) : (hovering ? c.hover:c.strong)))
        configuration.label.font(.system(size:fontSize,weight:kind == .primary ? .semibold:.medium))
            .foregroundStyle(foreground).padding(.horizontal,iconOnly ? 0:horizontalPadding)
            .frame(width:iconOnly ? height:nil,height:height)
            .background(background,in:Capsule())
            .overlay(Capsule().strokeBorder(kind == .primary || kind == .selected ? .clear : (hovering ? c.borderHover:c.border),lineWidth:0.5))
            .shadow(color:.black.opacity(0.07),radius:2,y:1)
            .contentShape(Capsule()).scaleEffect(configuration.isPressed && !reduceMotion ? 0.94:1)
            .opacity(enabled ? 1:0.45).onHover{hovering=$0}
            .animation(reduceMotion ? nil:.easeOut(duration:0.15),value:configuration.isPressed)
    }
}
struct AtlasOutcomeBadge:View {
    let outcome:FocusOutcome
    @Environment(\.colorScheme) private var scheme
    var body:some View {
        let c=AtlasUIColors(night:scheme == .dark),color=c.outcome(outcome)
        Text(outcome == .interrupted ? "已中断" : (outcome == .completedOnTime ? "已完成":outcome.title))
            .font(.system(size:10,weight:.semibold)).foregroundStyle(color)
            .padding(.horizontal,6).padding(.vertical,1.5).background(color.opacity(0.14),in:Capsule()).fixedSize()
    }
}

struct AtlasIconButton:View {
    let title:String
    let symbol:String
    var primary=false
    var destructive=false
    var size:CGFloat=28
    var badge:Int?=nil
    var showsPlus=false
    let action:()->Void
    init(_ title:String,symbol:String,primary:Bool=false,destructive:Bool=false,size:CGFloat=28,badge:Int?=nil,showsPlus:Bool=false,action:@escaping()->Void){
        self.title=title;self.symbol=symbol;self.primary=primary;self.destructive=destructive
        self.size=size;self.badge=badge;self.showsPlus=showsPlus;self.action=action
    }
    var body:some View {
        Button(role:destructive ? .destructive:nil,action:action){Image(systemName:symbol)}
            .buttonStyle(AtlasButtonStyle(kind:primary ? .primary:(destructive ? .danger:.normal),iconOnly:true,height:size,fontSize:12))
            .overlay(alignment:.topTrailing){
                if let badge,badge>0 {
                    Text(badge>99 ? "99+":"\(badge)").font(.system(size:8,weight:.semibold))
                        .foregroundStyle(.white).padding(.horizontal,3).frame(minWidth:12,minHeight:12)
                        .background(Theme.color(hex:0xC44A32),in:Capsule()).offset(x:4,y:-4).allowsHitTesting(false).accessibilityHidden(true)
                } else if showsPlus {
                    Image(systemName:"plus.circle.fill").font(.system(size:10,weight:.semibold))
                        .symbolRenderingMode(.palette).foregroundStyle(.white,Theme.color(hex:0x4D8858))
                        .offset(x:3,y:2).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .help(title).accessibilityLabel(title).accessibilityValue(badge.map{String($0)} ?? "")
    }
}

struct AtlasToolStyle:ButtonStyle {
    var primary=false
    var icon=false
    @Environment(\.colorScheme) private var scheme
    @State private var hovered=false
    func makeBody(configuration:Configuration)->some View {
        let c=AtlasUIColors(night:scheme == .dark)
        configuration.label.font(.system(size:11,weight:primary ? .semibold:.medium)).foregroundStyle(primary ? Theme.color(hex:0xFFFBF4):c.text)
            .padding(.horizontal,icon ? 0:9).frame(width:icon ? 24:nil,height:24)
            .background(primary ? c.red:(hovered ? c.chip:.clear),in:Capsule())
            .contentShape(Capsule()).scaleEffect(configuration.isPressed ? 0.95:1).onHover{hovered=$0}
    }
}

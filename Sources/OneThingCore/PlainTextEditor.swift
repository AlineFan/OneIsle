import AppKit
import SwiftUI

// A native multiline input without the reserved scrollbar gutter of TextEditor.
struct PlainTextEditor:NSViewRepresentable {
    @Binding var text:String
    @Binding var isFocused:Bool
    var label:String
    func makeCoordinator()->Coordinator {Coordinator(self)}
    func makeNSView(context:Context)->NSScrollView {
        let scroll=NSScrollView()
        scroll.hasVerticalScroller=false;scroll.hasHorizontalScroller=false
        scroll.borderType = .noBorder;scroll.drawsBackground=false
        scroll.automaticallyAdjustsContentInsets=false
        let input=InputView()
        input.isRichText=false;input.importsGraphics=false;input.allowsUndo=true
        input.drawsBackground=false;input.font = .systemFont(ofSize:12.5);input.textColor = .labelColor
        input.isVerticallyResizable=true;input.isHorizontallyResizable=false
        input.autoresizingMask=[.width];input.textContainer?.widthTracksTextView=true
        input.textContainer?.heightTracksTextView=false
        input.textContainer?.containerSize=NSSize(width:0,height:CGFloat.greatestFiniteMagnitude)
        input.textContainerInset=NSSize(width:0,height:4)
        input.setAccessibilityLabel(label);input.delegate=context.coordinator
        scroll.documentView=input
        return scroll
    }
    func updateNSView(_ scroll:NSScrollView,context:Context) {
        context.coordinator.parent=self
        guard let input=scroll.documentView as? InputView else{return}
        if input.string != text {input.string=text}
        input.wantsFocus=isFocused
        if isFocused,input.window?.firstResponder !== input {input.window?.makeFirstResponder(input)}
    }
    final class InputView:NSTextView {
        var wantsFocus=false
        override func viewDidMoveToWindow(){super.viewDidMoveToWindow();if wantsFocus {window?.makeFirstResponder(self)}}
    }
    final class Coordinator:NSObject,NSTextViewDelegate {
        var parent:PlainTextEditor
        init(_ parent:PlainTextEditor){self.parent=parent}
        func textDidChange(_ notification:Notification){if let input=notification.object as? NSTextView {parent.text=input.string}}
        func textDidBeginEditing(_ notification:Notification){parent.isFocused=true}
        func textDidEndEditing(_ notification:Notification){parent.isFocused=false}
    }
}

import AppKit
import SwiftUI

struct AtlasPointerSurface:NSViewRepresentable {
    var onTap:(CGPoint)->Void
    var onDrag:(CGSize,Bool)->Void
    var onZoom:(Double,CGPoint)->Void
    var onHover:(CGPoint?)->Void
    var onErase:((CGPoint)->Void)?
    func makeNSView(context:Context)->Surface {Surface()}
    func updateNSView(_ view:Surface,context:Context){view.handlers=self}
    final class Surface:NSView {
        var handlers:AtlasPointerSurface?
        private var start=CGPoint.zero
        private var moved=false
        private var tracking:NSTrackingArea?
        override var isFlipped:Bool {true}
        override var acceptsFirstResponder:Bool {true}
        override func updateTrackingAreas(){
            super.updateTrackingAreas();if let tracking{removeTrackingArea(tracking)}
            tracking=NSTrackingArea(rect:bounds,options:[.mouseMoved,.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],owner:self,userInfo:nil);addTrackingArea(tracking!)
        }
        override func mouseDown(with event:NSEvent){start=convert(event.locationInWindow,from:nil);moved=false}
        override func mouseDragged(with event:NSEvent){
            let p=convert(event.locationInWindow,from:nil),delta=CGSize(width:p.x-start.x,height:p.y-start.y)
            if hypot(delta.width,delta.height)>4 {moved=true}
            if moved {NSCursor.closedHand.set();handlers?.onDrag(delta,false)}
        }
        override func mouseUp(with event:NSEvent){
            let p=convert(event.locationInWindow,from:nil)
            if moved {handlers?.onDrag(CGSize(width:p.x-start.x,height:p.y-start.y),true)} else {handlers?.onTap(p)}
            NSCursor.openHand.set()
        }
        override func rightMouseUp(with event:NSEvent){handlers?.onErase?(convert(event.locationInWindow,from:nil))}
        override func scrollWheel(with event:NSEvent){if event.scrollingDeltaY != 0 {handlers?.onZoom(event.scrollingDeltaY>0 ? 1.12:1/1.12,convert(event.locationInWindow,from:nil))}}
        override func magnify(with event:NSEvent){handlers?.onZoom(max(0.5,1+event.magnification),convert(event.locationInWindow,from:nil))}
        override func mouseMoved(with event:NSEvent){handlers?.onHover(convert(event.locationInWindow,from:nil))}
        override func mouseExited(with event:NSEvent){handlers?.onHover(nil);NSCursor.arrow.set()}
    }
}

import SwiftUI
import WebKit

struct LittleCityAtlasWebView:NSViewRepresentable {
    let world:AchievementAtlas
    var history:[FocusRecord]=[]
    let theme:AtlasThemeMode
    var camera:AtlasCamera
    var mini=false
    var muted=false
    var isVisible=true
    var placing=false
    var language=AppLanguage.shared.language
    var onEvent:(AtlasBridgeEvent)->Void = {_ in}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static var resourceURL:URL? {
        if let url=Bundle.main.url(forResource:"index",withExtension:"html",subdirectory:"LittleCityAtlas"){return url}
        #if SWIFT_PACKAGE
        return Bundle.module.url(forResource:"index",withExtension:"html",subdirectory:"LittleCityAtlas")
        #else
        return URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Sources/OneThingCore/LittleCityAtlas/index.html")
        #endif
    }
    func makeCoordinator()->Coordinator {Coordinator(self)}
    func makeNSView(context:Context)->WKWebView {
        let configuration=WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(WKUserScript(source:"try { localStorage.setItem('little-city.sound', '\(muted ? "off":"on")'); } catch (_) {}",injectionTime:.atDocumentStart,forMainFrameOnly:true))
        configuration.userContentController.add(context.coordinator,name:"atlas")
        let view=WKWebView(frame:.zero,configuration:configuration)
        view.isHidden = !isVisible
        view.navigationDelegate=context.coordinator
        view.setValue(false,forKey:"drawsBackground")
        context.coordinator.webView=view
        if let url=Self.resourceURL {view.loadFileURL(url,allowingReadAccessTo:url.deletingLastPathComponent())}
        else {context.coordinator.fail(L("地图资源未打包，请重新构建应用。"))}
        return view
    }
    func updateNSView(_ view:WKWebView,context:Context){view.isHidden = !isVisible;context.coordinator.parent=self;context.coordinator.sync()}
    static func dismantleNSView(_ view:WKWebView,coordinator:Coordinator){
        view.configuration.userContentController.removeScriptMessageHandler(forName:"atlas")
        view.stopLoading();view.loadHTMLString("",baseURL:nil);coordinator.webView=nil
    }
    @MainActor final class Coordinator:NSObject,WKScriptMessageHandler,WKNavigationDelegate {
        var parent:LittleCityAtlasWebView
        weak var webView:WKWebView?
        var ready=false
        private var worldCache=AtlasBridgeCache()
        private var lastCamera:AtlasCamera?,lastMini:Bool?,lastPlacing:Bool?,lastReduced:Bool?,lastMuted:Bool?
        init(_ parent:LittleCityAtlasWebView){self.parent=parent}
        func fail(_ message:String){parent.onEvent(AtlasBridgeEvent(event:"error",message:message))}
        private func send(_ command:[String:Any]) {
            guard let view=webView else{return}
            do {
                let json=String(decoding:try JSONSerialization.data(withJSONObject:command),as:UTF8.self)
                let argument=String(decoding:try JSONEncoder().encode(json),as:UTF8.self)
                view.evaluateJavaScript("window.__atlas.invoke(\(argument))"){[weak self] _,error in if let error {self?.fail(error.localizedDescription)}}
            }catch{fail(error.localizedDescription)}
        }
        func sync(){
            guard ready else{return}
            do {
                if lastMuted != parent.muted {lastMuted=parent.muted;send(["cmd":"setMuted","muted":parent.muted])}
                if let payload=try worldCache.update(world:parent.world,history:parent.history,theme:parent.theme) {
                    send(["cmd":"syncWorld","world":try JSONSerialization.jsonObject(with:Data(payload.utf8))])
                }
                if lastMini != parent.mini {lastMini=parent.mini;send(["cmd":"setCameraMode","mode":parent.mini ? "mini":"full"])}
                if lastCamera != parent.camera {lastCamera=parent.camera;send(["cmd":"setCamera","point":[parent.camera.center.x,parent.camera.center.y],"zoom":parent.camera.zoom])}
                if lastPlacing != parent.placing {lastPlacing=parent.placing;send(["cmd":"setPlacement","enabled":parent.placing])}
                if lastReduced != parent.reduceMotion {lastReduced=parent.reduceMotion;send(["cmd":"setReducedMotion","enabled":parent.reduceMotion])}
            }catch{fail(error.localizedDescription)}
        }
        func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
            guard message.name=="atlas",message.frameInfo.isMainFrame,message.webView===webView else{return}
            do {
                let data=try JSONSerialization.data(withJSONObject:message.body)
                let event=try JSONDecoder().decode(AtlasBridgeEvent.self,from:data)
                if event.event=="ready" {guard event.version==1 else{fail(L("地图桥接版本不兼容。"));return};ready=true;sync()}
                if event.event=="cameraEnd",let point=event.atlasPoint,let zoom=event.zoom,zoom.isFinite,zoom>0 {lastCamera=AtlasCamera(center:point,zoom:zoom)}
                parent.onEvent(event)
            }catch{fail(L("地图事件无效：{0}", error.localizedDescription))}
        }
        func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
            let allowed=action.request.url?.standardizedFileURL==LittleCityAtlasWebView.resourceURL?.standardizedFileURL
            decisionHandler(allowed ? .allow:.cancel)
        }
        func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){fail(error.localizedDescription)}
        func webView(_ webView:WKWebView,didFail navigation:WKNavigation!,withError error:Error){fail(error.localizedDescription)}
        func webViewWebContentProcessDidTerminate(_ webView:WKWebView){ready=false;worldCache=AtlasBridgeCache();lastCamera=nil;lastMini=nil;lastPlacing=nil;lastReduced=nil;lastMuted=nil;webView.reload()}
    }
}

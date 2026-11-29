import AppKit
import WebKit

@MainActor final class Probe: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var url = URL(string: "https://riftlet-fixture.invalid/draft")!
    var returned = false
    let responseHTML: String
    init(_ html: String) { responseHTML = html }
    func applicationDidFinishLaunching(_ note: Notification) {
        let conf = WKWebViewConfiguration()
        conf.websiteDataStore = .nonPersistent()
        conf.userContentController.add(self, name: "riftletReceipt")
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 680, height: 460), configuration: conf)
        web.navigationDelegate = self
        window = NSWindow(contentRect: web.frame, styleMask: [.titled,.closable], backing: .buffered, defer: false)
        window.contentView = web
        window.title = "Riftlet owned synthetic WebKit QA"
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        web.loadSimulatedRequest(URLRequest(url: url), responseHTML: responseHTML)
        DispatchQueue.main.asyncAfter(deadline: .now() + 19) {
            if !self.returned { print("ERROR no simulated WebKit receipt"); fflush(nil); exit(23) }
        }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Only the app-supplied simulated initial load is eligible; all other
        // navigations and all reporting are local to this fixture's WebView.
        decisionHandler(navigationAction.request.url == url ? .allow : .cancel)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard !returned, message.frameInfo.isMainFrame, message.name == "riftletReceipt",
              let body = message.body as? String, body.utf8.count < 4096 else { return }
        returned = true
        print("RECEIPT \(body)"); fflush(nil); NSApp.stop(nil)
        NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0,
                           windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0).map {
            NSApp.postEvent($0, atStart: false)
        }
    }
}
@main struct Entry {
    @MainActor static func main() throws {
        let html = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
        let p = Probe(html)
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.delegate = p
        withExtendedLifetime(p) { app.run() }
    }
}

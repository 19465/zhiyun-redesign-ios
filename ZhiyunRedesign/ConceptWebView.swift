import SwiftUI
import WebKit

/// 用 WKWebView 打开工程内的 HTML 概念稿，并挂上与原生一致的 JSBridge。
struct ConceptWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        let handler = JSBridge()
        cfg.userContentController.add(handler, name: JSBridge.name)
        context.coordinator.bridge = handler

        let web = WKWebView(frame: .zero, configuration: cfg)
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0.027, green: 0.039, blue: 0.063, alpha: 1)
        web.scrollView.backgroundColor = web.backgroundColor
        handler.attach(web)
        context.coordinator.web = web

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else if let dir = Bundle.main.url(forResource: "web", withExtension: nil) {
            let url = dir.appendingPathComponent("index.html")
            web.loadFileURL(url, allowingReadAccessTo: dir)
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator {
        var bridge: JSBridge?
        var web: WKWebView?
    }
}

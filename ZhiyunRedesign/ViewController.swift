import UIKit
import WebKit

class ViewController: UIViewController, WKNavigationDelegate {
    private var webView: WKWebView!
    private var bridge: JSBridge!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.027, green: 0.039, blue: 0.063, alpha: 1)

        let config = WKWebViewConfiguration()
        let userContent = config.userContentController

        webView = WKWebView(frame: view.bounds, configuration: config)
        let bridge = JSBridge(webView: webView)
        userContent.add(bridge, name: JSBridge.name)
        self.bridge = bridge

        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        view.addSubview(webView)

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html") else {
            return
        }
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let script = """
        window.__zhiyunCallback = function(requestId, payload) {
            if (window.ZhiyunBridge && window.ZhiyunBridge.onResult) {
                window.ZhiyunBridge.onResult(requestId, payload);
            }
            var ev = new CustomEvent('zhiyun:result', {detail:{requestId:requestId, payload:payload}});
            window.dispatchEvent(ev);
        };
        window.ZhiyunNative = {
            send: function(action, data, callback) {
                var requestId = 'req_' + Date.now() + '_' + Math.floor(Math.random()*10000);
                window.ZhiyunBridge = window.ZhiyunBridge || {};
                window.ZhiyunBridge.onResult = callback;
                var msg = Object.assign({}, data || {}, {action: action, requestId: requestId});
                try {
                    window.webkit.messageHandlers.zhiyun.postMessage(msg);
                } catch (e) {
                    console.error('ZhiyunNative send failed', e);
                }
                return requestId;
            }
        };
        """
        webView.evaluateJavaScript(script, completionHandler: nil)
    }
}

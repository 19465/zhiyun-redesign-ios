import Foundation
import WebKit

// MARK: - JS 桥：把原生车控协议暴露给 WKWebView 里的概念稿 HTML
// HTML 端调用：window.webkit.messageHandlers.zhiyun.postMessage({action, ...})
// 动作清单：
//   sendCommand  {instruction, subType, passwordType}
//   carStatus    {}
//   authority    {}
//   signSCode    {params, timestamp}   -> 返回 SCode（纯算法演示）
//   aesEncrypt   {plain, key}          -> 返回 base64（纯算法演示）

final class JSBridge: NSObject, WKScriptMessageHandler {

    static let name = "zhiyun"

    private weak var webView: WKWebView?

    init(webView: WKWebView) {
        self.webView = webView
        super.init()
    }

    /// 允许先注册 messageHandler、后绑定 webView（UIViewRepresentable 需要）
    override init() {
        self.webView = nil
        super.init()
    }

    func attach(_ web: WKWebView) {
        self.webView = web
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == JSBridge.name,
              let dict = message.body as? [String: Any],
              let action = dict["action"] as? String else {
            return
        }
        let requestId = dict["requestId"] as? String

        switch action {
        case "sendCommand":
            handleSendCommand(dict, requestId: requestId)
        case "carStatus":
            TSPClient.shared.request(serviceType: "911") { [weak self] result in
                self?.reply(requestId, result: result)
            }
        case "authority":
            TSPClient.shared.request(serviceType: "972") { [weak self] result in
                self?.reply(requestId, result: result)
            }
        case "signSCode":
            handleSign(dict, requestId: requestId)
        case "aesEncrypt":
            handleAES(dict, requestId: requestId)
        case "ping":
            reply(requestId, result: .success(Data("{\"ok\":true}".utf8)))
        default:
            reply(requestId, result: .failure(
                NSError(domain: "JSBridge", code: -2,
                        userInfo: [NSLocalizedDescriptionKey: "未知 action: \(action)"])))
        }
    }

    // MARK: 车控指令
    private func handleSendCommand(_ dict: [String: Any], requestId: String?) {
        let instruction = dict["instruction"] as? String ?? ""
        let subType = dict["subType"] as? String
        let passwordType = dict["passwordType"] as? String ?? "FREE"

        TSPClient.shared.sendCommand(instruction: instruction,
                                     subType: subType,
                                     passwordType: passwordType) { [weak self] result in
            switch result {
            case .success(let resp):
                let data = try? JSONEncoder().encode(resp)
                self?.reply(requestId, result: .success(data ?? Data()))
            case .failure(let err):
                self?.reply(requestId, result: .failure(err))
            }
        }
    }

    // MARK: SCode 演示（纯算法，不上网）
    private func handleSign(_ dict: [String: Any], requestId: String?) {
        let params = dict["params"] as? String ?? ""
        let timestamp = dict["timestamp"] as? String ?? "\(Int64(Date().timeIntervalSince1970 * 1000))"
        let bundleID = Bundle.main.bundleIdentifier ?? "com.chery.assistant"
        let scode = TSPCrypto.createSCode(params: params, timestamp: timestamp, bundleID: bundleID)
        let json = "{\"scode\":\"\(scode)\"}"
        reply(requestId, result: .success(Data(json.utf8)))
    }

    // MARK: AES 演示（纯算法，不上网）
    private func handleAES(_ dict: [String: Any], requestId: String?) {
        guard let plainB64 = dict["plain"] as? String,
              let plain = Data(base64Encoded: plainB64),
              let keyB64 = dict["key"] as? String,
              let key = Data(base64Encoded: keyB64),
              let cipher = TSPCrypto.aesEncryptCBC(plain, key: key, iv: TSPCrypto.aesIV) else {
            reply(requestId, result: .failure(
                NSError(domain: "JSBridge", code: -3,
                        userInfo: [NSLocalizedDescriptionKey: "AES 参数错误"])))
            return
        }
        let json = "{\"cipher\":\"\(cipher.base64EncodedString())\"}"
        reply(requestId, result: .success(Data(json.utf8)))
    }

    // MARK: 回传 JS
    private func reply(_ requestId: String?, result: Result<Data, Error>) {
        let payload: String
        switch result {
        case .success(let data):
            payload = String(data: data, encoding: .utf8) ?? "{}"
        case .failure(let err):
            payload = "{\"error\":\"\(err.localizedDescription)\"}"
        }

        let escaped = payload
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")

        let rid = requestId ?? "null"
        let ridJson = (requestId != nil) ? "\"\(rid)\"" : "null"
        let script = "window.__zhiyunCallback && window.__zhiyunCallback(\(ridJson), JSON.parse(\"\(escaped)\"));"
        DispatchQueue.main.async {
            self.webView?.evaluateJavaScript(script, completionHandler: nil)
        }
    }
}

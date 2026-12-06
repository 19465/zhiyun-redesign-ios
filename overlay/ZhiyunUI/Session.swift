import Foundation
import Combine

// MARK: - 会话（真实账号登录）
//
// 逆向还原的登录链路（serviceType = 0 SIGN_IN）：
//   POST /cheryT15/app/command.do
//   userAccount / userPasswd / appType=1 / appName=cheryT15
//   响应 data.token → 之后所有请求在 body 里带 token
// 短信验证码登录（serviceType = 3 FAST_SIGN_IN）：telephone / validateCode
//
// 未登录时 VehicleStore 走演示模式；登录成功后 isMock=false，走真实 970/911。

final class SessionStore: ObservableObject {

    static let shared = SessionStore()

    @Published private(set) var token: String?
    @Published private(set) var userAccount: String?
    @Published private(set) var nickname: String?
    @Published private(set) var logging = false
    @Published private(set) var lastError: String?

    var isLoggedIn: Bool { !(token ?? "").isEmpty }

    private let defaults = UserDefaults.standard
    private let kToken = "zhiyun.token"
    private let kAccount = "zhiyun.account"
    private let kNick = "zhiyun.nickname"

    private init() {
        token = defaults.string(forKey: kToken)
        userAccount = defaults.string(forKey: kAccount)
        nickname = defaults.string(forKey: kNick)
        // 不能在 init 里同步回调（会与 TSPClient → SessionStore.shared 形成静态初始化递归）
        if isLoggedIn {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                VehicleStore.shared.markLoggedIn()
            }
        }
    }

    // MARK: 账号密码登录

    func login(account: String, password: String, completion: ((Bool, String) -> Void)? = nil) {
        logging = true
        lastError = nil
        let params: [String: String] = [
            "userAccount": account,
            "userPasswd": password,
            "appType": "1",
            "appName": "cheryT15",
            "loginMethod": "1"
        ]
        TSPClient.shared.request(serviceType: "0", params: params) { [weak self] result in
            guard let self else { return }
            self.logging = false
            switch result {
            case .failure(let err):
                self.lastError = err.localizedDescription
                completion?(false, err.localizedDescription)
            case .success(let data):
                self.handleLoginResponse(data, account: account, completion: completion)
            }
        }
    }

    // MARK: 短信验证码登录

    func login(telephone: String, code: String, completion: ((Bool, String) -> Void)? = nil) {
        logging = true
        lastError = nil
        let params: [String: String] = [
            "telephone": telephone,
            "validateCode": code,
            "appType": "1",
            "appName": "cheryT15"
        ]
        TSPClient.shared.request(serviceType: "3", params: params) { [weak self] result in
            guard let self else { return }
            self.logging = false
            switch result {
            case .failure(let err):
                self.lastError = err.localizedDescription
                completion?(false, err.localizedDescription)
            case .success(let data):
                self.handleLoginResponse(data, account: telephone, completion: completion)
            }
        }
    }

    private func handleLoginResponse(_ data: Data,
                                     account: String,
                                     completion: ((Bool, String) -> Void)?) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let m = "响应解析失败"
            lastError = m; completion?(false, m); return
        }
        let code = (root["resultCode"] as? String) ?? ""
        let msg = (root["resultMsg"] as? String) ?? ""
        guard code == "0200" || code == "200" else {
            let m = msg.isEmpty ? "登录失败（\(code)）" : msg
            lastError = m; completion?(false, m); return
        }
        guard let d = root["data"] as? [String: Any],
              let tk = d["token"] as? String, !tk.isEmpty else {
            let m = "登录成功但未返回 token"
            lastError = m; completion?(false, m); return
        }

        token = tk
        userAccount = account
        nickname = (d["nickname"] as? String) ?? (d["userName"] as? String)
        defaults.set(tk, forKey: kToken)
        defaults.set(account, forKey: kAccount)
        defaults.set(nickname, forKey: kNick)

        VehicleStore.shared.markLoggedIn()
        completion?(true, "登录成功")
    }

    func logout() {
        token = nil
        userAccount = nil
        nickname = nil
        defaults.removeObject(forKey: kToken)
        defaults.removeObject(forKey: kAccount)
        defaults.removeObject(forKey: kNick)
        VehicleStore.shared.markLoggedOut()
    }

    /// 给 TSPClient 附加到请求体
    var commonParams: [String: String] {
        guard let tk = token, !tk.isEmpty else { return [:] }
        return ["token": tk]
    }
}

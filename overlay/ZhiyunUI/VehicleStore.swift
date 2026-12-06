import Foundation
import UIKit
import Combine

// MARK: - 车控状态机
//
// 职责：
//   1. 持有一份 VehicleState，作为全部 UI 的唯一数据源
//   2. 下发指令 → 轮询 911 直到目标状态达成或超时
//   3. 未登录时进入演示模式（用内置 SERVICE_911 样例 + 本地状态推演）
//   4. 把结果通过 Combine 广播给 SwiftUI / JSBridge

final class VehicleStore: ObservableObject {

    static let shared = VehicleStore()

    // MARK: 对外状态

    @Published private(set) var state = VehicleState()
    @Published private(set) var isMock = true
    @Published private(set) var loading = false
    @Published private(set) var lastError: String?
    @Published private(set) var lastMessage: String?
    /// 正在执行的指令 id（用于按钮转圈）
    @Published private(set) var runningActionId: String?

    /// 指令执行记录（消息页用）
    @Published private(set) var history: [CommandLog] = []

    struct CommandLog: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let ok: Bool
        let at: Date
    }

    // MARK: 内部

    private var pollTimer: Timer?
    private var pollDeadline: Date?
    private var pollCheck: ((VehicleState) -> Bool)?

    private init() {
        _ = AuthorityStore.shared.loadFromBundle()
        loadMock()
    }

    // MARK: - 演示数据

    /// 用内置 SERVICE_911 样例初始化，再覆盖成一份"真车像"的数据。
    /// 这样即使没有账号，装上就能把每个按钮点一遍，看到状态真实变化。
    func loadMock() {
        var raw: [String: Any] = [:]
        if let url = ZYResource.url("SERVICE_911", "txt"),
           let data = try? Data(contentsOf: url),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let d = json["data"] as? [String: Any] {
            raw = d
        }

        raw["vin"] = raw["vin"] ?? "NEUTESTVINCL00044"
        raw["licensePlate"] = "辽A·8Z6K9"
        raw["systemDatetime"] = Self.fmt(Date())
        raw["online"] = "1"
        raw["seq"] = "1024"
        raw["doorLock"] = "1"
        raw["engineState"] = "0"
        raw["vehicleStartState"] = "0"
        raw["airState"] = "0"
        raw["odometer"] = "26153"
        raw["oilSurplus"] = "39"
        raw["mileageSurplus"] = "383"
        raw["electricitySurplus"] = "0"
        raw["averageFuel"] = "8.6"
        raw["tyreUnit"] = "bar"
        raw["lFrontTyre"] = "2.4"; raw["rFrontTyre"] = "2.4"
        raw["lRearTyre"] = "2.3";  raw["rRearTyre"] = "2.4"
        raw["lFrontTyreTemp"] = "24"; raw["rFrontTyreTemp"] = "25"
        raw["lRearTyreTemp"] = "26";  raw["rRearTyreTemp"] = "25"
        raw["frontLeftWindowState"] = "0"; raw["frontRightWindowState"] = "0"
        raw["backLeftWindowState"] = "0";  raw["backRightWindowState"] = "0"
        raw["sunroofState"] = "0"

        state = VehicleState(dict: raw)
        isMock = true
    }

    // MARK: - 登录态切换

    /// 真实账号登录成功 → 退出演示模式，拉一次真车况
    func markLoggedIn() {
        isMock = false
        lastError = nil
        refresh { ok in
            if !ok && self.state.vin.isEmpty {
                self.lastError = "已登录，但未绑定车辆或车况拉取失败"
            }
        }
    }

    /// 退出登录 → 回到演示模式
    func markLoggedOut() {
        isMock = true
        lastError = nil
        history.removeAll()
        loadMock()
    }

    // MARK: - 拉取车况（911）

    func refresh(completion: ((Bool) -> Void)? = nil) {
        if isMock {
            // 演示模式：只刷新时间戳，车辆状态保留用户操作结果
            state.systemDatetime = Self.fmt(Date())
            completion?(true)
            return
        }
        loading = true
        TSPClient.shared.request(serviceType: "911", params: ["vin": state.vin]) { [weak self] result in
            guard let self else { return }
            self.loading = false
            switch result {
            case .success(let data):
                if let dict = Self.parseStatus(data) {
                    self.state = VehicleState(dict: dict)
                    self.lastError = nil
                    completion?(true)
                } else {
                    self.lastError = "车况解析失败"
                    completion?(false)
                }
            case .failure(let err):
                self.lastError = err.localizedDescription
                completion?(false)
            }
        }
    }

    private static func parseStatus(_ data: Data) -> [String: Any]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let code = (root["resultCode"] as? String) ?? ""
        guard code == "0200" || code == "200" else { return nil }
        return root["data"] as? [String: Any]
    }

    // MARK: - 执行车控动作

    /// 下发一条车控动作。演示模式下本地推演状态。
    func execute(_ action: ControlAction, completion: ((Bool, String) -> Void)? = nil) {
        guard runningActionId == nil else {
            completion?(false, "上一条指令还在执行中")
            return
        }
        // 权限门控：972 权限树里 state=0 的节点不允许下发
        if !AuthorityStore.shared.can(action) {
            let msg = "当前账号无「\(action.title)」权限"
            lastError = msg
            history.insert(.init(title: action.title, detail: msg, ok: false, at: Date()), at: 0)
            completion?(false, msg)
            return
        }
        runningActionId = action.id
        lastError = nil

        if isMock {
            // —— 演示模式：300ms 后本地生效，模拟真实下发时延 ——
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                guard let self else { return }
                self.applyLocally(action)
                self.runningActionId = nil
                let msg = Self.successText(for: action)
                self.lastMessage = msg
                self.history.insert(.init(title: action.title, detail: msg, ok: true, at: Date()), at: 0)
                completion?(true, msg)
            }
            return
        }

        // —— 真实链路：970 下发 → 轮询 911 等状态落地 ——
        var params: [String: String] = [
            "instruction": action.instruction,
            "subType": action.subType.rawValue,
            "passwordType": action.password.rawValue,
            "vin": state.vin
        ]
        if let extra = PasswordVault.shared.carPassword(for: action.password) {
            params["password"] = extra
        }

        TSPClient.shared.request(serviceType: "970", params: params) { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let err):
                self.runningActionId = nil
                let msg = err.localizedDescription
                self.lastError = msg
                self.history.insert(.init(title: action.title, detail: msg, ok: false, at: Date()), at: 0)
                completion?(false, msg)

            case .success(let data):
                let (ok, rawResult, tip) = Self.parseControl(data)
                if !ok {
                    self.runningActionId = nil
                    let msg = tip.isEmpty ? TSPErrorCode.message(for: rawResult) : tip
                    self.lastError = msg
                    self.history.insert(.init(title: action.title, detail: msg, ok: false, at: Date()), at: 0)
                    completion?(false, msg)
                    return
                }
                // 下发成功 → 轮询车况确认
                self.pollUntilSatisfied(action: action) { landed in
                    self.runningActionId = nil
                    let msg = landed ? Self.successText(for: action)
                                     : "指令已下发，车辆状态同步中…"
                    self.lastMessage = msg
                    self.history.insert(.init(title: action.title, detail: msg, ok: true, at: Date()), at: 0)
                    completion?(true, msg)
                }
            }
        }
    }

    private static func parseControl(_ data: Data) -> (Bool, String, String) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (false, "parse", "响应解析失败")
        }
        let code = (root["resultCode"] as? String) ?? ""
        let d = root["data"] as? [String: Any] ?? [:]
        let result = "\(d["result"] ?? "")"
        let tip = (d["reason"] as? String) ?? (root["resultMsg"] as? String) ?? ""

        if code != "0200" && code != "200" {
            return (false, code, tip)
        }
        if TSPErrorCode.isControlSuccess(result) || result.isEmpty {
            return (true, result, tip)
        }
        // result 是错误码（如 "03"），映射成人话
        return (false, result, TSPErrorCode.message(for: result))
    }

    private static func successText(for action: ControlAction) -> String {
        switch action.subType {
        case .flash:            return "车辆已开始鸣笛闪灯"
        case .navi:             return "已定位到车辆位置"
        case .engineOpen, .engineOpen5, .engineOpen10, .engineOpen15:
            return "发动机已启动"
        case .engineClose:      return "发动机已关闭"
        case .airOpen, .simpleAirOpen: return "空调已开启"
        case .airClose:         return "空调已关闭"
        case .doorOpen:         return "车辆已解锁"
        case .doorClose:        return "车辆已上锁"
        case .windowOpen:       return "车窗已打开"
        case .windowHalf:       return "车窗已半开通风"
        case .windowClose:      return "车窗已关闭"
        case .sunroofOpen:      return "天窗已打开"
        case .sunroofHalf:      return "天窗已翘起"
        case .sunroofClose:     return "天窗已关闭"
        case .trunkOpen, .tailgateOpen: return "后备箱已开启"
        case .tailgateClose:    return "电动尾门已关闭"
        case .vehicleLaunch:    return "车辆已启动"
        case .antitheftOpen:    return "防盗提醒已开启"
        case .antitheftClose:   return "防盗提醒已关闭"
        case .limitspeedOpen:   return "车速限制已开启"
        case .limitspeedClose:  return "车速限制已关闭"
        default:                return "指令已下发至您的爱车"
        }
    }

    // MARK: - 轮询

    /// 下发成功后每 2 秒拉一次 911，最多 30 秒，直到目标字段变成期望值。
    private func pollUntilSatisfied(action: ControlAction, done: @escaping (Bool) -> Void) {
        pollTimer?.invalidate()
        pollDeadline = Date().addingTimeInterval(30)
        pollCheck = { st in Self.satisfied(action: action, state: st) }

        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            if let d = self.pollDeadline, Date() > d {
                t.invalidate(); self.pollTimer = nil; self.pollCheck = nil; done(false); return
            }
            self.refresh { ok in
                guard ok, let check = self.pollCheck else { return }
                if check(self.state) {
                    t.invalidate(); self.pollTimer = nil; self.pollCheck = nil; done(true)
                }
            }
        }
        // 立即先拉一次，多数车控落地很快
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.refresh() }
    }

    private static func satisfied(action: ControlAction, state s: VehicleState) -> Bool {
        switch action.subType {
        case .doorOpen:     return !s.locked
        case .doorClose:    return s.locked
        case .engineOpen, .engineOpen5, .engineOpen10, .engineOpen15, .vehicleLaunch:
            return s.engineRunning || s.vehicleStartState
        case .engineClose:  return !s.engineRunning && !s.vehicleStartState
        case .airOpen, .simpleAirOpen: return s.airOn
        case .airClose:     return !s.airOn
        case .windowOpen, .windowHalf: return s.openWindowCount > 0
        case .windowClose:  return s.openWindowCount == 0
        case .sunroofOpen, .sunroofHalf: return s.sunroof
        case .sunroofClose: return !s.sunroof
        case .trunkOpen, .tailgateOpen: return s.trunkDoor
        case .tailgateClose: return !s.trunkDoor
        default: return true     // 寻车这类无状态动作直接算成功
        }
    }

    // MARK: - 演示模式的本地状态推演

    private func applyLocally(_ a: ControlAction) {
        switch a.subType {
        case .doorOpen:      state.locked = false
        case .doorClose:     state.locked = true
        case .engineOpen, .engineOpen5, .engineOpen10, .engineOpen15, .vehicleLaunch:
            state.engineRunning = true; state.vehicleStartState = true
        case .engineClose:   state.engineRunning = false; state.vehicleStartState = false
        case .airOpen, .simpleAirOpen: state.airOn = true
        case .airClose:      state.airOn = false
        case .windowOpen:
            state.frontLeftWindow = true; state.frontRightWindow = true
            state.backLeftWindow = true;  state.backRightWindow = true
        case .windowHalf:
            state.frontLeftWindow = true; state.frontRightWindow = true
            state.backLeftWindow = false; state.backRightWindow = false
        case .windowClose:
            state.frontLeftWindow = false; state.frontRightWindow = false
            state.backLeftWindow = false;  state.backRightWindow = false
        case .sunroofOpen, .sunroofHalf: state.sunroof = true
        case .sunroofClose:  state.sunroof = false
        case .trunkOpen, .tailgateOpen: state.trunkDoor = true
        case .tailgateClose: state.trunkDoor = false
        case .antitheftOpen, .antitheftClose, .limitspeedOpen, .limitspeedClose,
             .flash, .navi, .orderUpdate, .cancelOrderUpdate, .nowUpdate,
             .electric, .out, .parkModel, .parkControlIn, .parkControlOut,
             .parkControlNavigateIn, .parkControlMemoryIn, .parkControlMemoryOut,
             .parkControlStraightInOut, .parkControlExit, .parkState, .parkHeart,
             .unknown:
            break
        }
        state.systemDatetime = Self.fmt(Date())
    }

    // MARK: - 车窗 / 天窗滑块的直接控制

    /// 车窗开度 0 / 1 / 2 → 关 / 半开 / 全开
    func setWindow(_ level: Int) {
        let st: ControlSubType = level == 0 ? .windowClose : (level == 1 ? .windowHalf : .windowOpen)
        guard let a = ControlCatalog.all.first(where: { $0.subType == st }) else { return }
        execute(a) { _, _ in }
    }

    func setSunroof(_ level: Int) {
        let st: ControlSubType = level == 0 ? .sunroofClose : (level == 1 ? .sunroofHalf : .sunroofOpen)
        guard let a = ControlCatalog.all.first(where: { $0.subType == st }) else { return }
        execute(a) { _, _ in }
    }

    // MARK: - 工具

    static func fmt(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.string(from: d)
    }
}

// MARK: - 车控密码保管（Keychain）
//
// 原 App 的 Keychain 键为 com.chery.assistant.usernamepassword。
// 这里只存车控密码，账号密码不落盘。

final class PasswordVault {
    static let shared = PasswordVault()
    private let service = "com.chery.assistant.redesign.carcontrol"

    func setCarPassword(_ value: String, type: ControlPasswordType) {
        let account = "pwd.\(type.rawValue)"
        let data = Data(value.utf8)
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    func carPassword(for type: ControlPasswordType) -> String? {
        guard type != .free else { return nil }
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "pwd.\(type.rawValue)",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func clear() {
        for t in [ControlPasswordType.num, .ges, .finger, .face] {
            let q: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: "pwd.\(t.rawValue)"
            ]
            SecItemDelete(q as CFDictionary)
        }
    }
}

import Foundation

// MARK: - 权限树（serviceType = 972）
//
// 逆向自 SERVICE_972.txt：authoriy 为树，节点 {id, text, state, children, parentId, isParent, isChildren}
// state: "1" 有权限  "0" 无权限
// 编号规律：
//   1xx  首页功能      2xx  远程车控
//   3xx  蓝牙车控      4xx  我的
//   1xxx 蓝牙细分车控（1002 发动机 / 1007 寻车 / 1009 车锁 / 1010 空调 / 1127 尾门 / 1128 车窗 / 1130 天窗）
//   1xxx 的十位/百位细项：xx01 开 / xx02 关或通风 / xx03 关

struct AuthorityNode: Identifiable {
    let id: String
    let text: String
    let state: String
    var children: [AuthorityNode]

    var granted: Bool { state == "1" }
}

final class AuthorityStore {

    static let shared = AuthorityStore()

    /// 扁平化：id -> 是否授权
    private(set) var flat: [String: Bool] = [:]
    private(set) var root: [AuthorityNode] = []
    private(set) var loaded = false

    private init() {}

    /// 是否有权限。未知节点按「有权限」处理，避免因权限树缺失把功能全锁死。
    func can(_ id: String) -> Bool {
        flat[id] ?? true
    }

    /// 车控动作 -> 权限节点 id
    /// 1009 车锁控制 100901 解锁 / 100903 闭锁
    /// 1002 发动机控制 100202 开启 / 100203 关闭
    /// 1010 空调控制 101001 开启 / 101002 关闭
    /// 1007 寻车 100701 鸣笛闪灯 / 100702 车辆定位
    /// 1127 电动尾门 112701 开启 / 112702 关闭
    /// 1128 车窗 112801 开启 / 112802 通风 / 112803 关闭
    /// 1130 天窗 113001 开启 / 113002 翘起 / 113003 关闭
    static func authorityId(for action: ControlAction) -> String? {
        switch action.category {
        case .door:
            switch action.subType {
            case .doorOpen:  return "100901"
            case .doorClose: return "100903"
            default:         return "1009"
            }
        case .engine:
            switch action.subType {
            case .engineClose: return "100203"
            default:           return "100202"
            }
        case .air:
            switch action.subType {
            case .airClose: return "101002"
            default:        return "101001"
            }
        case .find:
            switch action.subType {
            case .navi:  return "100702"
            default:     return "100701"
            }
        case .trunk:
            switch action.subType {
            case .tailgateClose: return "112702"
            default:             return "112701"
            }
        case .window:
            switch action.subType {
            case .windowClose: return "112803"
            case .windowHalf:  return "112802"
            default:           return "112801"
            }
        case .sunroof:
            switch action.subType {
            case .sunroofClose: return "113003"
            case .sunroofHalf:  return "113002"
            default:            return "113001"
            }
        case .seat:
            return "101009"
        case .ventilation:
            return "101009"
        case .launch:
            return "100202"
        case .shutdown:
            return "100203"
        }
    }

    func can(_ action: ControlAction) -> Bool {
        guard loaded else { return true }
        guard let id = AuthorityStore.authorityId(for: action) else { return true }
        return can(id)
    }

    // MARK: 解析

    func load(from data: Data) -> Bool {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return false
        }
        // 顶层可能是 {resultCode, data: {authoriy: [...]}} 或直接 {authoriy: [...]}
        var container = json
        if let d = json["data"] as? [String: Any] { container = d }

        // authoriy 既可能是单节点 object，也可能是数组
        if let single = container["authoriy"] as? [String: Any] {
            root = [AuthorityStore.node(single)]
        } else if let arr = container["authoriy"] as? [[String: Any]] {
            root = arr.map { AuthorityStore.node($0) }
        } else {
            return false
        }

        var flat: [String: Bool] = [:]
        func walk(_ n: AuthorityNode) {
            flat[n.id] = n.granted
            n.children.forEach(walk)
        }
        root.forEach(walk)
        self.flat = flat
        loaded = !flat.isEmpty
        return loaded
    }

    func loadFromBundle() -> Bool {
        guard let url = ZYResource.url("SERVICE_972", "txt"),
              let data = try? Data(contentsOf: url) else { return false }
        return load(from: data)
    }

    private static func node(_ dict: [String: Any]) -> AuthorityNode {
        let id = (dict["id"] as? String) ?? (dict["id"].map { "\($0)" } ?? "")
        let text = (dict["text"] as? String) ?? ""
        let state = (dict["state"] as? String) ?? (dict["state"].map { "\($0)" } ?? "1")
        let kids = (dict["children"] as? [[String: Any]]) ?? []
        return AuthorityNode(id: id, text: text, state: state,
                             children: kids.map { AuthorityStore.node($0) })
    }
}

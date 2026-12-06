import Foundation

// MARK: - 车控指令目录（逆向还原）
//
// 请求体（serviceType = 970，POST /cheryT15/app/command.do）：
//   version / businessId / serviceType / globalId / requestId / timestamp / scode
//   + instruction（大类号）+ subType（CONTROL_SUB_TYPE 枚举串）+ passwordType
//
// 大类号（instruction）来自二进制里的 tsp_serviceType_970_* 本地化 key，
// subType 来自 __swift5_reflstr 的 CONTROL_SUB_TYPE 枚举全量字符串。
// 「已确认」= 本地化文案直接印证；「推测」= 按枚举语义归位，字段结构一致。

enum ControlCategory: String, CaseIterable {
    case find        = "1101"   // 已确认：车辆已开始鸣笛闪灯
    case door        = "1102"   // 推测（门锁，二进制无对应 toast key）
    case window      = "1103"   // 已确认大类
    case engine      = "1104"   // 已确认：发动机已开启/已关闭
    case air         = "1105"   // 已确认：空调温度设置成功
    case trunk       = "1106"   // 已确认：后备箱已开启
    case seat        = "1107"   // 推测（座椅加热/通风）
    case sunroof     = "1108"   // 已确认大类
    case ventilation = "1109"   // 推测（车内通风换气）
    case launch      = "1203"   // 已确认大类（远程启动）
    case shutdown    = "1204"   // 已确认大类（熄火）

    var title: String {
        switch self {
        case .find:        return "寻车"
        case .door:        return "车锁"
        case .window:      return "车窗"
        case .engine:      return "发动机"
        case .air:         return "空调"
        case .trunk:       return "尾门"
        case .seat:        return "座椅"
        case .sunroof:     return "天窗"
        case .ventilation: return "通风"
        case .launch:      return "远程启动"
        case .shutdown:    return "熄火"
        }
    }
}

/// CONTROL_SUB_TYPE 枚举（42 个，从 __swift5_reflstr 0x19060b0 全量提取）
enum ControlSubType: String, CaseIterable {
    case engineClose      = "ENGINE_CLOSE"
    case engineOpen       = "ENGINE_OPEN"
    case engineOpen5      = "ENGINE_OPEN_5"
    case engineOpen10     = "ENGINE_OPEN_10"
    case engineOpen15     = "ENGINE_OPEN_15"

    case doorClose        = "DOOR_CLOSE"
    case doorOpen         = "DOOR_OPEN"
    case flash            = "FLASH"
    case navi             = "NAVI"

    case windowClose      = "WINDOW_CLOSE"
    case windowHalf       = "WINDOW_HALF"
    case windowOpen       = "WINDOW_OPEN"

    case sunroofClose     = "SUNROOF_CLOSE"
    case sunroofHalf      = "SUNROOF_HALF"
    case sunroofOpen      = "SUNROOF_OPEN"

    case airClose         = "AIR_CLOSE"
    case airOpen          = "AIR_OPEN"
    case simpleAirOpen    = "SIMPLE_AIR_OPEN"

    case trunkOpen        = "TRUNK_OPEN"
    case tailgateClose    = "TAILGATE_CLOSE"
    case tailgateOpen     = "TAILGATE_OPEN"

    case antitheftClose   = "ANTITHEFT_CLOSE"
    case antitheftOpen    = "ANTITHEFT_OPEN"

    case limitspeedOpen   = "LIMITSPEED_OPEN"
    case limitspeedClose  = "LIMITSPEED_CLOSE"

    case electric         = "ELECTRIC"
    case out              = "OUT"

    case orderUpdate         = "ORDER_UPDATE"
    case cancelOrderUpdate   = "CANCEL_ORDER_UPDATE"
    case nowUpdate           = "NOW_UPDATE"

    case vehicleLaunch    = "VEHICLE_LAUNCH"

    case parkModel        = "PARK_MODEL"
    case parkControlIn    = "PARK_CONTROL_IN"
    case parkControlOut   = "PARK_CONTROL_OUT"
    case parkControlNavigateIn = "PARK_CONTROL_NAVIGATE_IN"
    case parkControlMemoryIn   = "PARK_CONTROL_MEMORY_IN"
    case parkControlMemoryOut  = "PARK_CONTROL_MEMORY_OUT"
    case parkControlStraightInOut = "PARK_CONTROL_STRAIGHT_IN_OUT"
    case parkControlExit  = "PARK_CONTROL_EXIT"
    case parkState        = "PARK_STATE"
    case parkHeart        = "PARK_HEART"

    case unknown          = "UNKNOWN"
}

/// CONTROL_PASSWORD_TYPE（车控密码验证方式）
enum ControlPasswordType: String {
    case num    = "NUM"     // 数字密码
    case ges    = "GES"     // 图形密码
    case finger = "FINGER"
    case face   = "FACE"
    case free   = "FREE"    // 无需验证
}

/// 一条可执行的车控动作
struct ControlAction: Identifiable {
    let id: String
    let category: ControlCategory
    let subType: ControlSubType
    let title: String
    let subtitle: String
    let icon: String
    let password: ControlPasswordType
    /// true = 该动作会「打开/启动」，false = 「关闭」，nil = 中性（如寻车）
    let turnsOn: Bool?

    var instruction: String { category.rawValue }
}

enum ControlCatalog {

    /// 车控主页四宫格 + 全部二级动作。顺序即 UI 展示顺序。
    static let all: [ControlAction] = [

        // —— 车锁（1102）——
        ControlAction(id: "door.open", category: .door,
                      subType: .doorOpen, title: "解锁",
                      subtitle: "四门解锁", icon: "lock.open.fill",
                      password: .free, turnsOn: true),
        ControlAction(id: "door.close", category: .door,
                      subType: .doorClose, title: "上锁",
                      subtitle: "四门闭锁", icon: "lock.fill",
                      password: .free, turnsOn: false),

        // —— 寻车（1101，已确认）——
        ControlAction(id: "find.flash", category: .find,
                      subType: .flash, title: "鸣笛闪灯",
                      subtitle: "快速寻车", icon: "light.max",
                      password: .free, turnsOn: nil),
        ControlAction(id: "find.navi", category: .find,
                      subType: .navi, title: "车辆定位",
                      subtitle: "地图上找到车", icon: "location.fill",
                      password: .free, turnsOn: nil),

        // —— 发动机（1104，已确认）——
        ControlAction(id: "engine.open", category: .engine,
                      subType: .engineOpen, title: "启动发动机",
                      subtitle: "远程启动", icon: "power",
                      password: .num, turnsOn: true),
        ControlAction(id: "engine.open5", category: .engine,
                      subType: .engineOpen5, title: "启动 5 分钟",
                      subtitle: "定时熄火", icon: "timer",
                      password: .num, turnsOn: true),
        ControlAction(id: "engine.open10", category: .engine,
                      subType: .engineOpen10, title: "启动 10 分钟",
                      subtitle: "定时熄火", icon: "timer",
                      password: .num, turnsOn: true),
        ControlAction(id: "engine.open15", category: .engine,
                      subType: .engineOpen15, title: "启动 15 分钟",
                      subtitle: "定时熄火", icon: "timer",
                      password: .num, turnsOn: true),
        ControlAction(id: "engine.close", category: .engine,
                      subType: .engineClose, title: "关闭发动机",
                      subtitle: "远程熄火", icon: "power.circle",
                      password: .num, turnsOn: false),

        // —— 空调（1105，已确认）——
        ControlAction(id: "air.open", category: .air,
                      subType: .airOpen, title: "启动空调",
                      subtitle: "设定温度", icon: "snowflake",
                      password: .free, turnsOn: true),
        ControlAction(id: "air.simple", category: .air,
                      subType: .simpleAirOpen, title: "一键制冷",
                      subtitle: "快速降温", icon: "wind.snow",
                      password: .free, turnsOn: true),
        ControlAction(id: "air.close", category: .air,
                      subType: .airClose, title: "关闭空调",
                      subtitle: "停止制冷", icon: "wind",
                      password: .free, turnsOn: false),

        // —— 车窗（1103）——
        ControlAction(id: "window.open", category: .window,
                      subType: .windowOpen, title: "开窗",
                      subtitle: "四窗全开", icon: "rectangle.dashed",
                      password: .free, turnsOn: true),
        ControlAction(id: "window.half", category: .window,
                      subType: .windowHalf, title: "通风",
                      subtitle: "四窗半开", icon: "rectangle.split.2x1",
                      password: .free, turnsOn: nil),
        ControlAction(id: "window.close", category: .window,
                      subType: .windowClose, title: "关窗",
                      subtitle: "四窗全关", icon: "rectangle",
                      password: .free, turnsOn: false),

        // —— 天窗（1108）——
        ControlAction(id: "sunroof.open", category: .sunroof,
                      subType: .sunroofOpen, title: "开天窗",
                      subtitle: "全开", icon: "sun.max",
                      password: .free, turnsOn: true),
        ControlAction(id: "sunroof.half", category: .sunroof,
                      subType: .sunroofHalf, title: "天窗翘起",
                      subtitle: "半开换气", icon: "sun.max",
                      password: .free, turnsOn: nil),
        ControlAction(id: "sunroof.close", category: .sunroof,
                      subType: .sunroofClose, title: "关天窗",
                      subtitle: "关闭", icon: "sun.min",
                      password: .free, turnsOn: false),

        // —— 尾门（1106，已确认）——
        ControlAction(id: "trunk.open", category: .trunk,
                      subType: .trunkOpen, title: "开后备箱",
                      subtitle: "远程开启", icon: "car.fill",
                      password: .num, turnsOn: true),
        ControlAction(id: "tailgate.open", category: .trunk,
                      subType: .tailgateOpen, title: "开电动尾门",
                      subtitle: "电动尾门开启", icon: "car.fill",
                      password: .num, turnsOn: true),
        ControlAction(id: "tailgate.close", category: .trunk,
                      subType: .tailgateClose, title: "关电动尾门",
                      subtitle: "电动尾门关闭", icon: "car.fill",
                      password: .free, turnsOn: false),

        // —— 远程启动 / 熄火（1203 / 1204）——
        ControlAction(id: "launch.start", category: .launch,
                      subType: .vehicleLaunch, title: "远程启动",
                      subtitle: "一键启动车辆", icon: "key.fill",
                      password: .num, turnsOn: true),
        ControlAction(id: "shutdown.stop", category: .shutdown,
                      subType: .engineClose, title: "熄火",
                      subtitle: "关闭车辆", icon: "key",
                      password: .num, turnsOn: false),

        // —— 防盗（1102 大类下的防盗提醒）——
        ControlAction(id: "antitheft.open", category: .door,
                      subType: .antitheftOpen, title: "开防盗提醒",
                      subtitle: "异常震动推送", icon: "bell.badge",
                      password: .free, turnsOn: true),
        ControlAction(id: "antitheft.close", category: .door,
                      subType: .antitheftClose, title: "关防盗提醒",
                      subtitle: "停止推送", icon: "bell.slash",
                      password: .free, turnsOn: false),

        // —— 限速（1102 大类）——
        ControlAction(id: "limitspeed.open", category: .door,
                      subType: .limitspeedOpen, title: "开启限速",
                      subtitle: "远程车速限制", icon: "speedometer",
                      password: .num, turnsOn: true),
        ControlAction(id: "limitspeed.close", category: .door,
                      subType: .limitspeedClose, title: "关闭限速",
                      subtitle: "解除车速限制", icon: "speedometer",
                      password: .num, turnsOn: false)
    ]

    /// 车控主页四宫格
    static let primary: [ControlAction] = [
        all.first { $0.id == "door.close" }!,
        all.first { $0.id == "air.open" }!,
        all.first { $0.id == "engine.open" }!,
        all.first { $0.id == "find.flash" }!
    ]

    static func action(id: String) -> ControlAction? {
        all.first { $0.id == id }
    }

    static func byCategory(_ c: ControlCategory) -> [ControlAction] {
        all.filter { $0.category == c }
    }
}

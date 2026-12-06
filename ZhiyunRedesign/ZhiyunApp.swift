import SwiftUI

// MARK: - 智云互联 · 重构版
// 入口：SwiftUI App。原生界面（SwiftUI）+ 真实车控协议（970/911/972）。
// 旧版 HTML 概念稿保留在 web/ 目录，可在「我的 → 概念稿预览」里打开对照。

@main
struct ZhiyunApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - 品牌主题色（来自原 App Default.plist / DarkMode.plist 解析结果）

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0,
                  opacity: 1.0)
    }
}

enum Theme {
    static let brand       = Color(hex: 0x00B6DD)   // 品牌主色
    static let brandBright = Color(hex: 0x00DCF0)   // 高亮青蓝
    static let brandDeep   = Color(hex: 0x046098)   // 深蓝
    static let link        = Color(hex: 0x0EA0FF)   // 链接蓝
    static let green       = Color(hex: 0x3AAB6A)   // 成功绿
    static let greenBright = Color(hex: 0x7DDD5F)   // 电量绿
    static let red         = Color(hex: 0xFF5858)   // 告警红
    static let orange      = Color(hex: 0xFF9500)   // 警告橙
    static let violet      = Color(hex: 0x916BD7)   // 充电紫
    static let ink         = Color(hex: 0x0D0D15)   // 深色文字/卡片底
    static let bg          = Color(hex: 0x070A10)   // 深色背景
}

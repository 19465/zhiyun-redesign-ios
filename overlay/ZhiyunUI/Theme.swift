import SwiftUI

// MARK: - 视觉基元（品牌色 + 卡片 + 玻璃）

extension Color {
    /// 从 0xRRGGBB 构造颜色（原先在 ZhiyunApp.swift，overlay 目标里补到这里）
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static let brand      = Color(hex: 0x00B6DD)
    static let brandGlow  = Color(hex: 0x00E4FF)
    static let brandDeep  = Color(hex: 0x046098)
    static let ink        = Color(hex: 0x070A10)
    static let ink2       = Color(hex: 0x0D131C)
    static let cardBG     = Color.white.opacity(0.055)
    static let cardBG2    = Color.white.opacity(0.10)
    static let line       = Color.white.opacity(0.09)
    static let txt        = Color(hex: 0xEAF2F7)
    static let txt2       = Color(hex: 0x8BA3B3)
    static let ok         = Color(hex: 0x3AE08A)
    static let warn       = Color(hex: 0xFFB020)
    static let danger     = Color(hex: 0xFF5A5A)
    static let violet     = Color(hex: 0x916BD7)
}

struct MetricText: View {
    let value: String
    var unit: String = ""
    var size: CGFloat = 30
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value).font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit()
            if !unit.isEmpty {
                Text(unit).font(.system(size: size * 0.45, weight: .medium)).foregroundStyle(Color.txt2)
            }
        }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.cardBG)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.line, lineWidth: 1))
            )
    }
}

/// 状态胶囊：已锁车 / 已熄火 / 门窗已关
struct StatusChip: View {
    let text: String
    var on: Bool = true
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(on ? Color.ok : Color.txt2).frame(width: 5, height: 5)
            Text(text).font(.system(size: 12, weight: .medium))
                .foregroundStyle(on ? Color.txt : Color.txt2)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(Color.white.opacity(0.06)))
        .overlay(Capsule().stroke(Color.line, lineWidth: 1))
    }
}

/// 圆形动作按钮（底部三键）
struct RoundActionButton: View {
    let title: String
    let systemImage: String
    var big: Bool = false
    var active: Bool = false
    var busy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(active
                              ? LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .top, endPoint: .bottom)
                              : LinearGradient(colors: [Color.white.opacity(0.09), Color.white.opacity(0.05)],
                                               startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().stroke(active ? Color.brandGlow.opacity(0.8) : Color.line, lineWidth: 1))
                        .frame(width: big ? 76 : 62, height: big ? 76 : 62)
                        .shadow(color: active ? Color.brand.opacity(0.45) : .clear, radius: 16)

                    if busy {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: systemImage)
                            .font(.system(size: big ? 30 : 24, weight: .semibold))
                            .foregroundStyle(active ? .white : Color.txt)
                    }
                }
                Text(title).font(.system(size: 11, weight: .medium))
                    .foregroundStyle(active ? Color.brandGlow : Color.txt2)
            }
        }
        .buttonStyle(.plain)
        .disabled(busy)
    }
}

/// 车控四宫格
struct ControlTile: View {
    let action: ControlAction
    var active: Bool = false
    var busy: Bool = false
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(active ? Color.brand.opacity(0.18) : Color.white.opacity(0.05))
                        .frame(height: 52)
                    if busy {
                        ProgressView().tint(Color.brandGlow)
                    } else {
                        Image(systemName: action.icon)
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(active ? Color.brandGlow : Color.txt)
                    }
                }
                VStack(spacing: 2) {
                    Text(action.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                    Text(action.subtitle).font(.system(size: 10)).foregroundStyle(Color.txt2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.cardBG)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(active ? Color.brand.opacity(0.55) : Color.line, lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
        .disabled(busy)
    }
}

/// 车窗 / 天窗 三段滑块
struct SegmentSlider: View {
    let title: String
    let labels: [String]
    @Binding var index: Int
    var onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                Spacer()
                Text(labels[safe: index] ?? "").font(.system(size: 12)).foregroundStyle(Color.txt2)
            }
            HStack(spacing: 6) {
                ForEach(labels.indices, id: \.self) { i in
                    Button {
                        index = i
                        onSelect(i)
                    } label: {
                        Text(labels[i])
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(i == index ? .white : Color.txt2)
                            .frame(maxWidth: .infinity).frame(height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(i == index
                                          ? AnyShapeStyle(LinearGradient(colors: [Color.brand, Color.brandDeep],
                                                                          startPoint: .leading, endPoint: .trailing))
                                          : AnyShapeStyle(Color.white.opacity(0.05)))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? {
        indices.contains(i) ? self[i] : nil
    }
}

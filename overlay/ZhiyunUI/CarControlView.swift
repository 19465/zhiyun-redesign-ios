import SwiftUI
import UIKit

// MARK: - 车控主页（真功能版）
//
// 布局参考：顶部车辆名 + 状态胶囊 → 车模 → 三列指标 → 四宫格 → 车窗/天窗 → 舒适区
// 数据源：VehicleStore.shared（演示模式 / 真实 911 + 970）

struct CarControlView: View {

    @StateObject private var store = VehicleStore.shared
    @State private var windowLevel = 0
    @State private var sunroofLevel = 0
    @State private var showComfort = false
    @State private var showPasswordSheet = false
    @State private var pendingAction: ControlAction?
    @State private var toastText: String?
    @State private var toastTask: Task<Void, Never>?
    /// 车模 3D 旋转角（拖动旋转，松手回正）
    @State private var carAngle: Double = 0
    @State private var carDragStart: Double = 0

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                header
                vehicleStage
                if let snap = snapshotAgeText { snapshotBanner(snap) }
                roundBar
                metrics
                primaryGrid
                windowSection
                quickSection
                if let tw = store.state.tyreWarning, !tw.isEmpty { tyreWarningCard(tw) }
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 100)
        }
        .background(
            LinearGradient(colors: [Color(hex: 0x0B1E33), Color.ink],
                           startPoint: .top, endPoint: .center)
            .ignoresSafeArea()
        )
        .sheet(isPresented: $showComfort) {
            ComfortSheet()
        }
        .sheet(item: $pendingAction) { action in
            PasswordSheet(action: action) { pwd in
                PasswordVault.shared.setCarPassword(pwd, type: action.password)
                pendingAction = nil
                store.execute(action) { _, msg in toast(msg) }
            } onCancel: { pendingAction = nil }
        }
        .overlay(alignment: .center) {
            if let t = toastText {
                Text(t)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 11)
                    .background(Capsule().fill(Color.black.opacity(0.82)))
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(.easeOut(duration: 0.18), value: toastText)
    }

    // MARK: 顶部

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(vehicleName).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.txt)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.txt2)
                }
                Text(store.isMock ? "演示模式 · 本地数据" : "VIN \(store.state.vin.suffix(8))")
                    .font(.system(size: 11)).foregroundStyle(Color.txt2)
            }
            Spacer()
            Button {
                store.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.txt2)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white.opacity(0.06)))
            }
            .buttonStyle(.plain)
        }
    }

    private var vehicleName: String {
        store.state.licensePlate.isEmpty ? "我的爱车" : store.state.licensePlate
    }

    // MARK: 车模 + 状态胶囊

    private var vehicleStage: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                StatusChip(text: store.state.lockLabel, on: store.state.locked)
                StatusChip(text: store.state.engineLabel, on: !store.state.engineRunning)
                StatusChip(text: store.state.windowLabel, on: store.state.openWindowCount == 0)
                StatusChip(text: store.state.airLabel, on: store.state.airOn)
                Spacer(minLength: 0)
            }
            .lineLimit(1)

            ZStack {
                // 地面光斑倒影
                Ellipse()
                    .fill(RadialGradient(colors: [Color.brand.opacity(0.28), .clear],
                                         center: .center, startRadius: 2, endRadius: 120))
                    .frame(width: 230, height: 42)
                    .offset(y: 62)
                    .blur(radius: 6)

                if let ui = ZYResource.image("car_t26") {
                    Image(uiImage: ui)
                        .resizable().scaledToFit()
                        .frame(maxHeight: 170)
                        .shadow(color: .black.opacity(0.55), radius: 18, y: 14)
                        .rotation3DEffect(.degrees(carAngle), axis: (x: 0, y: 1, z: 0),
                                          perspective: 0.55)
                } else {
                    Image(systemName: "car.fill")
                        .font(.system(size: 90)).foregroundStyle(Color.brand.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity).frame(height: 176)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { v in
                        let delta = Double(v.translation.width) * 0.35
                        carAngle = max(-55, min(55, carDragStart + delta))
                    }
                    .onEnded { _ in
                        carDragStart = 0
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.62)) {
                            carAngle = 0
                        }
                    }
            )
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "arrow.left.and.right")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.txt2.opacity(0.6))
                    .padding(.trailing, 2)
            }

            HStack(spacing: 6) {
                Image(systemName: "clock").font(.system(size: 10))
                Text("状态更新于 \(shortTime(store.state.systemDatetime))")
                    .font(.system(size: 11))
            }
            .foregroundStyle(Color.txt2)
        }
        .padding(.vertical, 6)
    }


    // MARK: 快照时效提示（参考原版「车况为约 N 分钟前的快照」）

    private var snapshotAgeText: String? {
        let raw = store.state.systemDatetime
        guard !raw.isEmpty else { return nil }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        guard let d = f.date(from: raw) else { return nil }
        let mins = Int(Date().timeIntervalSince(d) / 60)
        guard mins >= 5 else { return nil }
        if mins >= 60 {
            return "车况为约 \(mins / 60) 小时前的快照"
        }
        return "车况为约 \(mins) 分钟前的快照"
    }

    private func snapshotBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12)).foregroundStyle(Color.warn)
            Text(text).font(.system(size: 12)).foregroundStyle(Color.warn)
            Spacer(minLength: 0)
            Button {
                store.refresh()
            } label: {
                Text("刷新").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.warn)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.warn.opacity(0.12))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.warn.opacity(0.28), lineWidth: 1)))
    }

    // MARK: 三大圆按钮（参考录屏：闪烁鸣笛 / 启动车辆 / 解锁）

    private var roundBar: some View {
        HStack(spacing: 26) {
            roundButton(id: "find.flash", title: "闪烁鸣笛", icon: "light.max",
                        active: false, big: false)
            roundButton(id: "engine.open", title: store.state.engineRunning ? "熄火" : "启动车辆",
                        icon: "power", active: store.state.engineRunning, big: true)
            roundButton(id: "door.open", title: store.state.locked ? "解锁" : "上锁",
                        icon: store.state.locked ? "lock.open.fill" : "lock.fill",
                        active: store.state.locked, big: false)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func roundButton(id: String, title: String, icon: String,
                             active: Bool, big: Bool) -> some View {
        let base = ControlCatalog.action(id: id)
        let action: ControlAction? = {
            guard let b = base else { return nil }
            if id == "engine.open", store.state.engineRunning {
                return ControlCatalog.action(id: "engine.close") ?? b
            }
            if id == "door.open", !store.state.locked {
                return ControlCatalog.action(id: "door.close") ?? b
            }
            return b
        }()
        return RoundActionButton(
            title: title,
            systemImage: icon,
            big: big,
            active: active,
            busy: store.runningActionId != nil && store.runningActionId == action?.id
        ) {
            if let a = action { run(a) }
        }
    }

    // MARK: 三列指标

    private var metrics: some View {
        HStack(spacing: 0) {
            metricCell(title: "剩余油量",
                       value: store.state.oilSurplus.isEmpty ? "--" : store.state.oilSurplus,
                       unit: "%")
            divider
            metricCell(title: "续航里程",
                       value: store.state.mileageSurplus.isEmpty ? "--" : store.state.mileageSurplus,
                       unit: "km")
            divider
            metricCell(title: "总里程",
                       value: store.state.odometer.isEmpty ? "--" : store.state.odometer,
                       unit: "km")
        }
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.cardBG)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.line, lineWidth: 1))
        )
    }

    private var divider: some View {
        Rectangle().fill(Color.line).frame(width: 1, height: 34)
    }

    private func metricCell(title: String, value: String, unit: String) -> some View {
        VStack(spacing: 5) {
            Text(title).font(.system(size: 11)).foregroundStyle(Color.txt2)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(Color.txt)
                Text(unit).font(.system(size: 10)).foregroundStyle(Color.txt2)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 四宫格（车锁 / 空调 / 发动机 / 寻车）

    private var primaryGrid: some View {
        HStack(spacing: 10) {
            tile(ControlCatalog.action(id: "door.close")!, active: store.state.locked)
            tile(ControlCatalog.action(id: "air.open")!,  active: store.state.airOn)
            tile(ControlCatalog.action(id: "engine.open")!, active: store.state.engineRunning)
            tile(ControlCatalog.action(id: "find.flash")!, active: false)
        }
    }

    private func tile(_ a: ControlAction, active: Bool) -> some View {
        // 已处于目标态时，点击执行反向动作
        let flip: ControlAction? = {
            switch a.id {
            case "door.close":  return store.state.locked ? ControlCatalog.action(id: "door.open") : a
            case "engine.open": return store.state.engineRunning ? ControlCatalog.action(id: "engine.close") : a
            case "air.open":    return store.state.airOn ? ControlCatalog.action(id: "air.close") : a
            default: return a
            }
        }()
        let target = flip ?? a
        let shownTitle = target.title
        return ControlTile(action: ControlAction(id: target.id, category: target.category,
                                                 subType: target.subType, title: shownTitle,
                                                 subtitle: target.subtitle, icon: target.icon,
                                                 password: target.password, turnsOn: target.turnsOn),
                           active: active,
                           busy: store.runningActionId == target.id) {
            run(target)
        }
    }

    // MARK: 车窗 / 天窗

    private var windowSection: some View {
        GlassCard {
            VStack(spacing: 14) {
                SegmentSlider(title: "车窗", labels: ["全关", "通风", "全开"],
                              index: $windowLevel) { lv in
                    store.setWindow(lv)
                }
                HStack(spacing: 8) {
                    doorPill("左前", store.state.frontLeftWindow)
                    doorPill("右前", store.state.frontRightWindow)
                    doorPill("左后", store.state.backLeftWindow)
                    doorPill("右后", store.state.backRightWindow)
                }
                Divider().overlay(Color.line)
                SegmentSlider(title: "天窗", labels: ["关闭", "翘起", "全开"],
                              index: $sunroofLevel) { lv in
                    store.setSunroof(lv)
                }
            }
        }
    }

    private func doorPill(_ name: String, _ open: Bool) -> some View {
        VStack(spacing: 4) {
            Text(name).font(.system(size: 10)).foregroundStyle(Color.txt2)
            Text(open ? "已开" : "已关")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(open ? Color.warn : Color.ok)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.04)))
    }

    // MARK: 快捷动作

    private var quickSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("更多控制").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt2)
                Spacer()
                Button { showComfort = true } label: {
                    Text("车内环境 ›").font(.system(size: 12)).foregroundStyle(Color.brandGlow)
                }.buttonStyle(.plain)
            }
            HStack(spacing: 10) {
                tile(ControlCatalog.action(id: "trunk.open")!, active: store.state.trunkDoor)
                tile(ControlCatalog.action(id: "launch.start")!,
                     active: store.state.engineRunning || store.state.vehicleStartState)
                tile(ControlCatalog.action(id: "antitheft.open")!, active: false)
                tile(ControlCatalog.action(id: "find.navi")!, active: false)
            }
        }
    }

    private func tyreWarningCard(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.warn)
            Text(text).font(.system(size: 12)).foregroundStyle(Color.txt)
            Spacer()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.warn.opacity(0.12)))
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let e = store.lastError {
                Text(e).font(.system(size: 12)).foregroundStyle(Color.danger)
            }
            Text(store.isMock
                 ? "演示模式：指令在本地模拟生效，接入账号后走真实 970/911 链路"
                 : "已连接云端 TSP · serviceType 970 / 911")
                .font(.system(size: 10)).foregroundStyle(Color.txt2.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    // MARK: 动作分发

    private func run(_ a: ControlAction) {
        // 需要密码的动作先弹密码框（已存过就直接发）
        if a.password != .free, PasswordVault.shared.carPassword(for: a.password) == nil {
            pendingAction = a
            return
        }
        store.execute(a) { ok, msg in
            toast(msg)
            if !ok { haptic(.error) } else { haptic(.success) }
        }
    }

    private func toast(_ s: String) {
        toastText = s
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if !Task.isCancelled { await MainActor.run { toastText = nil } }
        }
    }

    private func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) {
        let g = UINotificationFeedbackGenerator(); g.notificationOccurred(t)
    }

    private func shortTime(_ s: String) -> String {
        // "2026-12-06 09:33:49" → "09:33"
        guard s.count >= 16 else { return s }
        let idx = s.index(s.startIndex, offsetBy: 11)
        let end = s.index(s.startIndex, offsetBy: 16)
        return String(s[idx..<end])
    }
}

// MARK: - 车内环境弹层

struct ComfortSheet: View {
    @StateObject private var store = VehicleStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(ControlCatalog.byCategory(.air) + ControlCatalog.byCategory(.seat)) { a in
                        Button {
                            store.execute(a) { _, msg in }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: a.icon).font(.system(size: 18))
                                    .foregroundStyle(Color.brandGlow).frame(width: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.title).font(.system(size: 14, weight: .medium)).foregroundStyle(Color.txt)
                                    Text(a.subtitle).font(.system(size: 11)).foregroundStyle(Color.txt2)
                                }
                                Spacer()
                                if store.runningActionId == a.id {
                                    ProgressView().tint(Color.brandGlow)
                                } else {
                                    Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Color.txt2)
                                }
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.05)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Color.ink.ignoresSafeArea())
            .navigationViewStyle(.stack)
            .navigationTitle("车内环境")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }.foregroundStyle(Color.brandGlow)
                }
            }
        }
    }
}

// MARK: - 车控密码输入

struct PasswordSheet: View {
    let action: ControlAction
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var pwd = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text("请输入车控密码").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.txt)
            Text("执行「\(action.title)」需要验证").font(.system(size: 12)).foregroundStyle(Color.txt2)

            SecureField("6 位数字密码", text: $pwd)
                .keyboardType(.numberPad)
                .focused($focused)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.07)))
                .foregroundStyle(Color.txt)

            HStack(spacing: 10) {
                Button("取消") { onCancel() }
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.07)))
                    .foregroundStyle(Color.txt2)
                Button("确定") { onConfirm(pwd) }
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(colors: [Color.brand, Color.brandDeep], startPoint: .leading, endPoint: .trailing)))
                    .foregroundStyle(.white)
                    .disabled(pwd.count < 4)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Color.ink2.ignoresSafeArea())
        .onAppear { focused = true }
    }
}

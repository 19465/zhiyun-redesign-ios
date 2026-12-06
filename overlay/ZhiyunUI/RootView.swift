import SwiftUI

// MARK: - 根视图：5 个 Tab

struct RootView: View {
    /// overlay 模式下由外层传入「返回原版界面」；独立 App 模式下为 nil
    var onExitToOriginal: (() -> Void)? = nil

    @State private var tab = 0
    @StateObject private var store = VehicleStore.shared

    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()

            Group {
                switch tab {
                case 0: CarControlView()
                case 1: HomeView(onJump: { tab = $0 })
                case 2: ServiceView()
                case 3: MessageView()
                default: MineView(onExitToOriginal: onExitToOriginal)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack {
                Spacer()
                TabBar(selected: $tab)
            }
            .ignoresSafeArea(.keyboard)
        }
    }
}

// MARK: - 自定义 TabBar

struct TabBar: View {
    @Binding var selected: Int
    private let items: [(String, String)] = [
        ("car.fill", "车控"),
        ("house.fill", "首页"),
        ("wrench.and.screwdriver.fill", "服务"),
        ("bell.fill", "消息"),
        ("person.fill", "我的")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                Button { selected = i } label: {
                    VStack(spacing: 4) {
                        Image(systemName: items[i].0)
                            .font(.system(size: 19, weight: .medium))
                        Text(items[i].1).font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(selected == i ? Color.brandGlow : Color.txt2)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 18)
        .background(
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(Color(hex: 0x070A10).opacity(0.72))
                VStack {
                    Rectangle().fill(Color.line).frame(height: 0.5)
                    Spacer()
                }
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - 首页

struct HomeView: View {
    @StateObject private var store = VehicleStore.shared
    var onJump: (Int) -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("首页").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.txt)
                        Text(store.state.licensePlate.isEmpty ? "我的爱车" : store.state.licensePlate)
                            .font(.system(size: 12)).foregroundStyle(Color.txt2)
                    }
                    Spacer()
                    StatusChip(text: store.state.online ? "在线" : "离线", on: store.state.online)
                }
                .padding(.top, 8)

                // 油量 / 电量
                HStack(spacing: 12) {
                    energyCard(title: "油量", icon: "fuelpump.fill",
                               value: store.state.oilSurplus.isEmpty ? "--" : store.state.oilSurplus,
                               unit: "%", pct: Double(store.state.oilSurplus) ?? 0,
                               colors: [Color.warn, .orange])
                    energyCard(title: "电量", icon: "bolt.fill",
                               value: store.state.electricitySurplus.isEmpty ? "--" : store.state.electricitySurplus,
                               unit: "%", pct: Double(store.state.electricitySurplus) ?? 0,
                               colors: [Color.ok, Color(hex: 0x75F4F9)])
                }

                // 胎压
                GlassCard {
                    VStack(spacing: 10) {
                        HStack {
                            Text("胎压").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                            Spacer()
                            Text(store.state.tyreUnit).font(.system(size: 11)).foregroundStyle(Color.txt2)
                        }
                        let t = store.state
                        let cells: [(String, String, String, String)] = [
                            ("左前", t.lFrontTyre, t.lFrontTyreTemp, t.lFrontTyreCall),
                            ("右前", t.rFrontTyre, t.rFrontTyreTemp, t.rFrontTyreCall),
                            ("左后", t.lRearTyre, t.lRearTyreTemp, t.lRearTyreCall),
                            ("右后", t.rRearTyre, t.rRearTyreTemp, t.rRearTyreCall)
                        ]
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(cells.indices, id: \.self) { i in
                                let c = cells[i]
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c.0).font(.system(size: 10)).foregroundStyle(Color.txt2)
                                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                                            Text(c.1.isEmpty ? "--" : c.1)
                                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                                                .monospacedDigit().foregroundStyle(Color.txt)
                                            if !c.2.isEmpty {
                                                Text("\(c.2)°").font(.system(size: 10)).foregroundStyle(Color.txt2)
                                            }
                                        }
                                    }
                                    Spacer()
                                    Text(c.3 == "1" ? "异常" : "正常")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(c.3 == "1" ? Color.danger : Color.ok)
                                        .padding(.horizontal, 7).padding(.vertical, 3)
                                        .background(Capsule().fill((c.3 == "1" ? Color.danger : Color.ok).opacity(0.14)))
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.04)))
                            }
                        }
                    }
                }

                // 快捷入口
                GlassCard {
                    VStack(spacing: 12) {
                        HStack {
                            Text("快捷服务").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                            Spacer()
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                            entry("car.fill", "车控") { onJump(0) }
                            entry("bolt.car.fill", "充电") { onJump(2) }
                            entry("stethoscope", "车辆检测") { onJump(2) }
                            entry("map.fill", "行程") { onJump(4) }
                            entry("cart.fill", "商城") { onJump(2) }
                            entry("newspaper.fill", "奇瑞动态") { onJump(2) }
                            entry("camera.fill", "拍拍") { onJump(2) }
                            entry("gearshape.fill", "设置") { onJump(4) }
                        }
                    }
                }

                // 状态清单
                GlassCard {
                    VStack(spacing: 0) {
                        statusRow("车门锁", store.state.lockLabel, store.state.locked ? Color.ok : Color.warn,
                                  "lock.fill")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        statusRow("发动机", store.state.engineLabel, store.state.engineRunning ? Color.warn : Color.ok,
                                  "flame.fill")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        statusRow("车窗", store.state.windowLabel,
                                  store.state.openWindowCount == 0 ? Color.ok : Color.warn, "rectangle.split.3x1")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        statusRow("天窗", store.state.sunroof ? "已打开" : "已关闭",
                                  store.state.sunroof ? Color.warn : Color.ok, "sun.max.fill")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        statusRow("里程", "\(store.state.odometer) km", Color.txt2, "speedometer")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0B1E33), Color.ink],
                                   startPoint: .top, endPoint: .center).ignoresSafeArea())
    }

    private func energyCard(title: String, icon: String, value: String, unit: String,
                            pct: Double, colors: [Color]) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: icon).font(.system(size: 11)).foregroundStyle(colors.first ?? Color.brand)
                    Text(title).font(.system(size: 12)).foregroundStyle(Color.txt2)
                }
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value).font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit().foregroundStyle(Color.txt)
                    Text(unit).font(.system(size: 13)).foregroundStyle(Color.txt2)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(4, g.size.width * min(max(pct, 0), 100) / 100))
                    }
                }
                .frame(height: 5)
            }
        }
    }

    private func entry(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 19)).foregroundStyle(Color.brandGlow)
                Text(title).font(.system(size: 10)).foregroundStyle(Color.txt2)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.04)))
        }
        .buttonStyle(.plain)
    }

    private func statusRow(_ name: String, _ value: String, _ color: Color, _ icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 13)).foregroundStyle(Color.txt2).frame(width: 20)
            Text(name).font(.system(size: 13)).foregroundStyle(Color.txt)
            Spacer()
            Text(value).font(.system(size: 12, weight: .medium)).foregroundStyle(color)
        }
        .padding(.vertical, 11)
    }
}

// MARK: - 服务页

struct ServiceView: View {
    @StateObject private var store = VehicleStore.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("服务").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.txt)
                    Spacer()
                }.padding(.top, 8)

                sectionCard("充电服务", [
                    ("bolt.car.fill", "预约充电", "在充电枪连接状态下设置充电时间"),
                    ("clock.arrow.circlepath", "预约出行", "出发前自动加热电池、启动空调"),
                    ("gearshape.fill", "充电设置", "每周重复 · 预约时间")
                ])

                sectionCard("养修服务", [
                    ("wrench.and.screwdriver.fill", "预约保养", "选择服务门店与时间"),
                    ("stethoscope", "车辆检测", "远程检测车辆状态"),
                    ("sos", "道路救援", "一键呼叫救援")
                ])

                GlassCard {
                    VStack(spacing: 10) {
                        HStack {
                            Text("泊车与更多").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                            Spacer()
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                            miniEntry("parkingsign.circle.fill", "智能泊车")
                            miniEntry("cart.fill", "商城")
                            miniEntry("newspaper.fill", "奇瑞动态")
                            miniEntry("mic.fill", "语音控车")
                        }
                    }
                }

                if !store.state.parkingModes.isEmpty {
                    GlassCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("可用泊车模式").font(.system(size: 12)).foregroundStyle(Color.txt2)
                                Text(store.state.parkingModes).font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Color.txt)
                            }
                            Spacer()
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0B1E33), Color.ink],
                                   startPoint: .top, endPoint: .center).ignoresSafeArea())
    }

    private func sectionCard(_ title: String, _ rows: [(String, String, String)]) -> some View {
        GlassCard {
            VStack(spacing: 0) {
                HStack {
                    Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                    Spacer()
                }.padding(.bottom, 6)
                ForEach(rows.indices, id: \.self) { i in
                    let r = rows[i]
                    HStack(spacing: 12) {
                        Image(systemName: r.0).font(.system(size: 15)).foregroundStyle(Color.brandGlow)
                            .frame(width: 34, height: 34)
                            .background(RoundedRectangle(cornerRadius: 9).fill(Color.brand.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.1).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                            Text(r.2).font(.system(size: 11)).foregroundStyle(Color.txt2).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Color.txt2)
                    }
                    .padding(.vertical, 9)
                }
            }
        }
    }

    private func miniEntry(_ icon: String, _ title: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 18)).foregroundStyle(Color.brandGlow)
            Text(title).font(.system(size: 10)).foregroundStyle(Color.txt2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity).frame(height: 54)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.04)))
    }
}

// MARK: - 消息页

struct MessageView: View {
    @StateObject private var store = VehicleStore.shared

    private var items: [VehicleStore.CommandLog] {
        if store.history.isEmpty {
            return [
                .init(title: "车控指令已下发", detail: "鸣笛闪灯 · 指令已下发至您的爱车", ok: true, at: Date()),
                .init(title: "车辆报警", detail: "检测到车门未上锁", ok: false, at: Date().addingTimeInterval(-3600))
            ]
        }
        return store.history
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                HStack {
                    Text("消息").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.txt)
                    Spacer()
                }.padding(.top, 8)

                ForEach(items) { log in
                    HStack(spacing: 12) {
                        Image(systemName: log.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(log.ok ? Color.ok : Color.warn)
                            .frame(width: 38, height: 38)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .fill((log.ok ? Color.ok : Color.warn).opacity(0.12)))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(log.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.txt)
                            Text(log.detail).font(.system(size: 11)).foregroundStyle(Color.txt2)
                                .lineLimit(2)
                        }
                        Spacer()
                        Text(time(log.at)).font(.system(size: 10)).foregroundStyle(Color.txt2)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.cardBG))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0B1E33), Color.ink],
                                   startPoint: .top, endPoint: .center).ignoresSafeArea())
    }

    private func time(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d)
    }
}

// MARK: - 我的

struct MineView: View {
    var onExitToOriginal: (() -> Void)? = nil

    @StateObject private var store = VehicleStore.shared
    @StateObject private var session = SessionStore.shared
    @State private var showConcept = false
    @State private var showLogin = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("我的").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.txt)
                    Spacer()
                }.padding(.top, 8)

                Button { showLogin = true } label: {
                    GlassCard {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle().fill(LinearGradient(colors: [Color.brand, Color.brandDeep],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                                Image(systemName: "person.fill").font(.system(size: 22)).foregroundStyle(.white)
                            }.frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.isLoggedIn
                                     ? (session.nickname ?? session.userAccount ?? "已登录")
                                     : "演示账号")
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.txt)
                                Text(session.isLoggedIn
                                     ? "VIN \(store.state.vin)"
                                     : "点此登录真实账号 · 当前数据本地生成")
                                    .font(.system(size: 11)).foregroundStyle(Color.txt2)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: session.isLoggedIn ? "checkmark.circle.fill" : "chevron.right")
                                .font(.system(size: session.isLoggedIn ? 16 : 12))
                                .foregroundStyle(session.isLoggedIn ? Color.ok : Color.txt2)
                        }
                    }
                }.buttonStyle(.plain)

                GlassCard {
                    VStack(spacing: 0) {
                        row("car.fill", "我的爱车", store.state.licensePlate.isEmpty ? "未绑定" : store.state.licensePlate)
                        Divider().overlay(Color.line).padding(.leading, 34)
                        row("map.fill", "行程记录", "查看历史轨迹")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        row("ruler.fill", "我的里程", "上次行程 · 本周行程")
                        Divider().overlay(Color.line).padding(.leading, 34)
                        row("key.fill", "车控密码", store.isMock ? "未设置" : "已设置")
                    }
                }

                GlassCard {
                    VStack(spacing: 0) {
                        Button { showConcept = true } label: {
                            row("safari.fill", "概念稿预览", "打开 HTML 设计稿对照")
                        }.buttonStyle(.plain)
                        Divider().overlay(Color.line).padding(.leading, 34)
                        row("info.circle.fill", "关于", "版本 3.0.0 · 重构版")
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("协议能力").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.txt2)
                        Text("车况 911 · 车控 970 · 权限 972 · 车速 945")
                            .font(.system(size: 12)).foregroundStyle(Color.txt)
                        Text("指令大类 1101/1103/1104/1105/1106/1107/1108/1109/1203/1204")
                            .font(.system(size: 10)).foregroundStyle(Color.txt2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let exit = onExitToOriginal {
                    Button {
                        exit()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 13, weight: .medium))
                            Text("返回原版界面")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundStyle(Color.brand)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 14)
                            .fill(Color.brand.opacity(0.12)))
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.brand.opacity(0.35), lineWidth: 1))
                    }.buttonStyle(.plain)
                }

                if session.isLoggedIn {
                    Button {
                        session.logout()
                    } label: {
                        Text("退出登录")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.danger)
                            .frame(maxWidth: .infinity).frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 14)
                                .fill(Color.danger.opacity(0.1)))
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0B1E33), Color.ink],
                                   startPoint: .top, endPoint: .center).ignoresSafeArea())
        .fullScreenCover(isPresented: $showConcept) {
            ConceptWebView().ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
    }

    private func row(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 14)).foregroundStyle(Color.brandGlow).frame(width: 22)
            Text(title).font(.system(size: 13)).foregroundStyle(Color.txt)
            Spacer()
            Text(detail).font(.system(size: 11)).foregroundStyle(Color.txt2)
            Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(Color.txt2)
        }
        .padding(.vertical, 12)
    }
}

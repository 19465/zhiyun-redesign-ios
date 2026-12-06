import SwiftUI
import UIKit

// MARK: - 登录（真实账号接入口）
//
// 逆向结论：
//   · 账号密码登录 → serviceType 0 SIGN_IN，body: userAccount / userPasswd / appType=1 / appName=cheryT15
//   · 短信验证码登录 → serviceType 3 FAST_SIGN_IN，body: telephone / validateCode
//   · 成功后 data.token，后续所有请求带 token
// 未登录时全 App 走演示模式（可点，不联网）。

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session = SessionStore.shared

    private enum Mode: Int { case password = 0, sms = 1 }
    @State private var mode: Mode = .password
    @State private var account = ""
    @State private var password = ""
    @State private var telephone = ""
    @State private var code = ""
    @State private var toast: String?
    @FocusState private var focus: Int?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0B2A3D), Color.ink],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // 品牌头
                    VStack(spacing: 10) {
                        ZStack {
                            Circle().fill(LinearGradient(colors: [Color.brand, Color.brandDeep],
                                                         startPoint: .top, endPoint: .bottom))
                                .frame(width: 66, height: 66)
                                .shadow(color: Color.brand.opacity(0.5), radius: 18)
                            Image(systemName: "car.fill")
                                .font(.system(size: 28, weight: .semibold)).foregroundStyle(.white)
                        }
                        Text("智云互联").font(.system(size: 22, weight: .semibold)).foregroundStyle(Color.txt)
                        Text("登录后即可远程控制您的爱车")
                            .font(.system(size: 12)).foregroundStyle(Color.txt2)
                    }
                    .padding(.top, 40)

                    // 模式切换
                    HStack(spacing: 4) {
                        segButton("账号密码", .password)
                        segButton("短信验证码", .sms)
                    }
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
                    .padding(.horizontal, 4)

                    // 表单
                    VStack(spacing: 12) {
                        if mode == .password {
                            field(icon: "person.fill", placeholder: "手机号 / 用户名",
                                  text: $account, tag: 0, secure: false, keyboard: .default)
                            field(icon: "lock.fill", placeholder: "登录密码",
                                  text: $password, tag: 1, secure: true, keyboard: .default)
                        } else {
                            field(icon: "phone.fill", placeholder: "手机号",
                                  text: $telephone, tag: 0, secure: false, keyboard: .numberPad)
                            HStack(spacing: 10) {
                                field(icon: "number", placeholder: "验证码",
                                      text: $code, tag: 1, secure: false, keyboard: .numberPad)
                                Button {
                                    toast = "验证码下发接口（serviceType 103）需真实账号，当前未接通"
                                } label: {
                                    Text("获取验证码")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(Color.brandGlow)
                                        .frame(width: 92, height: 46)
                                        .background(RoundedRectangle(cornerRadius: 12)
                                            .fill(Color.brand.opacity(0.12)))
                                }.buttonStyle(.plain)
                            }
                        }
                    }

                    // 登录按钮
                    Button {
                        submit()
                    } label: {
                        HStack(spacing: 8) {
                            if session.logging { ProgressView().tint(.white) }
                            Text(session.logging ? "登录中…" : "登 录")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: 14)
                            .fill(LinearGradient(colors: [Color.brand, Color.brandDeep],
                                                 startPoint: .leading, endPoint: .trailing)))
                        .shadow(color: Color.brand.opacity(0.35), radius: 14, y: 6)
                    }
                    .buttonStyle(.plain)
                    .disabled(session.logging)
                    .opacity(canSubmit ? 1 : 0.5)

                    if let err = session.lastError ?? toast {
                        Text(err).font(.system(size: 12)).foregroundStyle(Color.danger)
                            .multilineTextAlignment(.center)
                    }

                    Divider().overlay(Color.line).padding(.vertical, 6)

                    // 演示模式
                    Button {
                        VehicleStore.shared.markLoggedOut()
                        dismiss()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.circle.fill")
                            Text("先用演示模式体验（不联网）")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.txt2)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Text("登录走的是逆向还原的 TSP 网关；若账号或接口有变，会自动回落到演示模式。")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.txt2.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var canSubmit: Bool {
        mode == .password
            ? (!account.isEmpty && !password.isEmpty)
            : (!telephone.isEmpty && !code.isEmpty)
    }

    private func segButton(_ title: String, _ m: Mode) -> some View {
        Button { mode = m } label: {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(mode == m ? .white : Color.txt2)
                .frame(maxWidth: .infinity).frame(height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(mode == m
                              ? AnyShapeStyle(LinearGradient(colors: [Color.brand.opacity(0.9), Color.brandDeep],
                                                             startPoint: .leading, endPoint: .trailing))
                              : AnyShapeStyle(Color.clear))
                )
        }
        .buttonStyle(.plain)
    }

    private func field(icon: String, placeholder: String, text: Binding<String>,
                       tag: Int, secure: Bool, keyboard: UIKeyboardType) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 13)).foregroundStyle(Color.txt2).frame(width: 18)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(Color.txt)
            .keyboardType(keyboard)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focus, equals: tag)
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.line, lineWidth: 1))
    }

    private func submit() {
        focus = nil
        toast = nil
        if mode == .password {
            session.login(account: account, password: password) { ok, msg in
                if ok { dismiss() } else { toast = msg }
            }
        } else {
            session.login(telephone: telephone, code: code) { ok, msg in
                if ok { dismiss() } else { toast = msg }
            }
        }
    }
}

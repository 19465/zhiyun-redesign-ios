import Foundation
import SwiftUI
import UIKit

/// 注入入口
///
/// 原 App 的 Info.plist 没有 UIApplicationSceneManifest，是经典
/// AppDelegate + window 结构，所以直接从 delegate 取 window 即可。
///
/// 策略：把 window.rootViewController 换成我们的 SwiftUI 根视图，
/// 原 root 原样留在内存里，点「返回原版界面」立刻换回去 ——
/// 原版的登录、蓝牙钥匙、AVP 泊车、数字钥匙 SDK 全部还在，一行没动。
@objc public final class ZhiyunOverlay: NSObject {

    @objc public static func install() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            attemptInstall(retry: 0)
        }
    }

    private static func attemptInstall(retry: Int) {
        guard let app = UIApplication.shared.delegate as? UIApplicationDelegate else {
            if retry < 20 { retryLater(retry) }
            return
        }
        guard let win = app.window ?? keyWindowFallback(), win.rootViewController != nil else {
            if retry < 20 { retryLater(retry) }
            return
        }
        // 已经装过就别重复装
        if win.rootViewController is ZYHostingController { return }

        let original = win.rootViewController
        let host = ZYHostingController(rootView: OverlayRoot(onExit: { [weak win] in
            UIView.transition(with: win ?? UIView(), duration: 0.28,
                              options: .transitionCrossDissolve) {
                win?.rootViewController = original
            }
        }))
        host.view.backgroundColor = UIColor(red: 0.027, green: 0.039, blue: 0.063, alpha: 1)

        UIView.transition(with: win, duration: 0.3, options: .transitionCrossDissolve) {
            win.rootViewController = host
        }
    }

    private static func retryLater(_ n: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            attemptInstall(retry: n + 1)
        }
    }

    private static func keyWindowFallback() -> UIWindow? {
        if #available(iOS 13.0, *) {
            for scene in UIApplication.shared.connectedScenes {
                guard let ws = scene as? UIWindowScene else { continue }
                if let w = ws.windows.first(where: { $0.isKeyWindow }) { return w }
                if let w = ws.windows.first { return w }
            }
        }
        return UIApplication.shared.keyWindow
    }
}

/// 用于识别「已经换过 UI」
final class ZYHostingController: UIHostingController<OverlayRoot> {}

/// 包一层，把「返回原版」回调送进 Mine 页
struct OverlayRoot: View {
    let onExit: () -> Void

    var body: some View {
        RootView(onExitToOriginal: onExit)
            .preferredColorScheme(.dark)
    }
}

/// +load 时机太早（UIApplication 还没建 window），所以挂在 constructor 里只做注册，
/// 真正的安装在第一次 RunLoop 之后由 ZhiyunOverlay.install() 完成。
private let _zyOverlayBoot: Void = {
    NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil, queue: .main
    ) { _ in
        ZhiyunOverlay.install()
    }
    return ()
}()

@objc final class ZYBootLoader: NSObject {
    @objc static func boot() { _ = _zyOverlayBoot }
}

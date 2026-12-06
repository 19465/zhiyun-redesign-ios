import Foundation
import UIKit

/// 资源定位：dylib/framework 注入到原 App 后，Bundle.main 指向原 App，
/// 我们自己的资源在 ZhiyunUI.framework/ZhiyunUI.bundle 里。
public enum ZYResource {

    public static let bundle: Bundle = {
        let fwBundle = Bundle(for: ZYAnchor.self)

        // 1) framework 内嵌的 .bundle
        if let u = fwBundle.url(forResource: "ZhiyunUI", withExtension: "bundle"),
           let b = Bundle(url: u) {
            return b
        }
        // 2) 资源被平铺进 framework 的 Resources 目录
        if fwBundle.url(forResource: "index", withExtension: "html") != nil {
            return fwBundle
        }
        // 3) 兜底：手工拼 Frameworks/ZhiyunUI.framework/ZhiyunUI.bundle
        let fw = Bundle.main.bundleURL
            .appendingPathComponent("Frameworks")
            .appendingPathComponent("ZhiyunUI.framework")
        for cand in [
            fw.appendingPathComponent("ZhiyunUI.bundle"),
            fw,
        ] {
            if let b = Bundle(url: cand) { return b }
        }
        return Bundle.main
    }()

    public static func url(_ name: String, _ ext: String) -> URL? {
        bundle.url(forResource: name, withExtension: ext)
    }

    public static func text(_ name: String, _ ext: String = "txt") -> Data? {
        guard let u = url(name, ext) else { return nil }
        return try? Data(contentsOf: u)
    }

    public static func image(_ name: String) -> UIImage? {
        // 先试 bundle 内的 png（含 @2x/@3x 变体由 UIImage 自动选择）
        if let u = bundle.url(forResource: name, withExtension: "png"),
           let img = UIImage(contentsOfFile: u.path) {
            return img
        }
        return UIImage(named: name)
    }
}

/// Bundle(for:) 需要一个本模块内的类作为锚点
final class ZYAnchor {}

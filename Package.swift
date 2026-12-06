// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "ZhiyunRedesign",
    platforms: [.iOS(.v15)],
    targets: [
        .executableTarget(
            name: "ZhiyunRedesign",
            path: "ZhiyunRedesign",
            resources: [.process("web")]
        )
    ]
)

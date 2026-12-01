// swift-tools-version:5.9
import PackageDescription

// 这个 Package 只用来在 Linux / Docker 里快速跑「核心逻辑」的单元测试
// （中文数字、语音句子解析、统计、朗读文字）。
// iOS App 本身请用 XcodeGen 生成 HaoHaoJiZhang.xcodeproj 来编译。
let package = Package(
    name: "HaoHaoJiZhangCore",
    targets: [
        .target(
            name: "HaoHaoJiZhangCore",
            path: "HaoHaoJiZhang/Core"
        ),
        .testTarget(
            name: "HaoHaoJiZhangCoreTests",
            dependencies: ["HaoHaoJiZhangCore"],
            path: "HaoHaoJiZhangTests"
        ),
    ]
)

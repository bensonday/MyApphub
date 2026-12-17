// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AppHubUploader",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "AppHubUploader", targets: ["AppHubUploader"])],
    targets: [.executableTarget(name: "AppHubUploader")]
)

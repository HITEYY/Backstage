// swift-tools-version: 6.0
import PackageDescription
let modules = ["BackCore", "BackUI", "BackIPC", "BackUpdater"]
let package = Package(name: "BackKit", platforms: [.macOS("27.0")],
                      products: modules.map { .library(name: $0, targets: [$0]) },
                      targets: [.target(name: "BackMenu")] + modules.map { .target(name: $0, dependencies: $0 == "BackUI" ? ["BackMenu"] : []) })

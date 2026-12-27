// swift-tools-version: 6.0
import PackageDescription

var products: [Product] = [
    .library(name: "MesaLayout", targets: ["MesaLayout"]),
    .executable(name: "mesa-plan", targets: ["MesaPlanner"]),
]

var targets: [Target] = [
    .target(name: "MesaLayout"),
    .executableTarget(name: "MesaPlanner", dependencies: ["MesaLayout"]),
    .testTarget(name: "MesaLayoutTests", dependencies: ["MesaLayout"]),
]

#if os(macOS)
    products.append(.executable(name: "MesaIA", targets: ["MesaIA"]))
    targets.append(.executableTarget(name: "MesaIA", dependencies: ["MesaLayout"]))
    targets.append(.testTarget(name: "MesaIATests", dependencies: ["MesaIA"]))
#endif

let package = Package(
    name: "MesaIA",
    platforms: [.macOS(.v14)],
    products: products,
    dependencies: [],
    targets: targets
)

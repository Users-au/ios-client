// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "UsersAu",
    platforms: [.iOS(.v15)],
    products: [.library(name: "UsersAu", targets: ["UsersAu"])],
    dependencies: [
        .package(url: "https://github.com/openid/AppAuth-iOS.git", from: "3.1.0"),
    ],
    targets: [
        .target(name: "UsersAu", dependencies: [
            .product(name: "AppAuth", package: "AppAuth-iOS", condition: .when(platforms: [.iOS, .macCatalyst])),
        ]),
        .testTarget(name: "UsersAuTests", dependencies: ["UsersAu"]),
    ]
)

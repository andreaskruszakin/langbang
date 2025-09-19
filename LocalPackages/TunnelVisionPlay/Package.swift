// swift-tools-version: 5.8
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "TunnelVisionPlay",
    platforms: [
        .iOS(.v16),
        .macCatalyst(.v16),
    ],
    products: [
        .library(
            name: "TunnelVisionPlay",
            targets: ["TunnelVisionPlay"]),
    ],
    dependencies: [
        .package(url: "https://github.com/CreateWithPlayApp/PlaySDK.git", exact: "0.8.0-beta"),
    ],
    targets: [
        .target(
            name: "TunnelVisionPlay",
            dependencies: [
                .product(name: "PlaySDK", package: "PlaySDK"),
                "TunnelVisionPlayMedia",
            ],
            resources: [.copy("project.json")]
        ),
        .target(
            name: "TunnelVisionPlayMedia",
            resources: [
                .copy("TUNNELVISION_3e488ee3f30892Owctq.png"),
                .copy("PastedImage_6.png"),
                .copy("PastedImage_1.png"),
                .copy("PastedImage.png"),
                .copy("SelectAVision_3e461d9c1d0c20twPTk.png"),
                .copy("TagYourFriends_3e461609ff62c2TC7KZ.png"),
                .copy("TUNNELVISION_3e46170d6d3a8apsGtL.png"),
                .copy("Time_3e461d861a1c10ios02.png"),
                .copy("AutoLayoutVertical_1.png"),
                .copy("IMG_5327PNG.png"),
                .copy("PastedImage_4.png"),
                .copy("AutoLayoutVertical_4.png"),
                .copy("SelectAVision_3e46160a18ddeaQFI29.png"),
                .copy("TagYourFriends_3e461d865df66aVOeVu.png"),
                .copy("Image_2.jpeg"),
                .copy("IMG_5339PNG.png"),
                .copy("ShootContent_3e46170d6d3cbe8J6EN.png"),
                .copy("TagYourFriends_3e46170d6d329eNeWmc.png"),
                .copy("Time_3e46160a1d2348waEf1.png"),
                .copy("TUNNELVISION_3e461d86583916Am0Rk.png"),
                .copy("ShootContent_3e461609ffbde4x08kv.png"),
                .copy("TUNNELVISION_3e461609c4fb50EIlzb.png"),
                .copy("I64365446436076Fill0.jpeg"),
                .copy("Image_1.jpeg"),
                .copy("Tunnelvision_3e47d52911bb0eJnSuY.png"),
                .copy("I64365446436076Fill1.jpeg"),
                .copy("Time_3e46170d6d4ae0h68Pv.png"),
                .copy("IMG_5096jpg.jpeg"),
                .copy("AchievingMyDreamPhysique_3e492a6cf7cf0egdGYH.png"),
                .copy("SelectAVision_3e46170d6d5026QGhCV.png"),
                .copy("ShootContent_3e461d8656a8f8B78qv.png"),
                .copy("PastedImage_2.heic"),
                .copy("SelectAVision_3e461d8656faeaenJxr.png"),
            ]
        ),
    ]
)

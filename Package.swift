// swift-tools-version: 5.9

import PackageDescription

// Scripts/release.sh rewrites the two lines below. Do not edit them by hand.
let binaryURL = "https://github.com/bgoncal/vlckit-spm/releases/download/3.7.400/VLCKit-all.xcframework.zip"
let binaryChecksum = "0000000000000000000000000000000000000000000000000000000000000000"

let package = Package(
    name: "vlckit-spm",
    platforms: [.iOS(.v12), .tvOS(.v12), .macOS(.v10_13)],
    products: [
        .library(name: "VLCKitSPM", targets: ["VLCKitSPM"]),
    ],
    targets: [
        // One xcframework holding MobileVLCKit (iOS), TVVLCKit (tvOS) and VLCKit (macOS).
        .binaryTarget(name: "VLCKit-all", url: binaryURL, checksum: binaryChecksum),
        .target(
            name: "VLCKitSPM",
            dependencies: [.target(name: "VLCKit-all")],
            linkerSettings: [
                .linkedFramework("QuartzCore", .when(platforms: [.iOS])),
                .linkedFramework("CoreText", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("AVFoundation", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("Security", .when(platforms: [.iOS])),
                .linkedFramework("CFNetwork", .when(platforms: [.iOS])),
                .linkedFramework("AudioToolbox", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("OpenGLES", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("CoreGraphics", .when(platforms: [.iOS])),
                .linkedFramework("VideoToolbox", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("CoreMedia", .when(platforms: [.iOS, .tvOS])),
                .linkedFramework("Foundation", .when(platforms: [.macOS])),
                .linkedLibrary("c++", .when(platforms: [.iOS, .tvOS])),
                .linkedLibrary("xml2", .when(platforms: [.iOS, .tvOS])),
                .linkedLibrary("z", .when(platforms: [.iOS, .tvOS])),
                .linkedLibrary("bz2", .when(platforms: [.iOS, .tvOS])),
                .linkedLibrary("iconv"),
            ]
        ),
    ]
)

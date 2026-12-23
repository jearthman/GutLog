// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FluidAudioASR",
    platforms: [
        .iOS(.v18),
    ],
    products: [
        .library(
            name: "FluidAudioASR",
            targets: ["FluidAudioASR"]
        ),
    ],
    dependencies: [
        // Opt out of TTS, Diarizer, and NemoTextProcessing (~94 MB xcframework)
        // so GutLog stays lightweight and compiles only Parakeet ASR + VAD.
        .package(
            url: "https://github.com/FluidInference/FluidAudio.git",
            from: "0.18.8",
            traits: []
        ),
    ],
    targets: [
        .target(
            name: "FluidAudioASR",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio"),
            ]
        ),
    ]
)

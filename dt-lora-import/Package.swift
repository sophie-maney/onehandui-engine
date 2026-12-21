// swift-tools-version:5.9
// Converts LoRA .safetensors into the Draw Things engine format, using the engine's own
// importer (_MediaGenerationKit.LoRAImporter) pinned to the same commit as vendor/drawthings.
import PackageDescription

let package = Package(
  name: "dt-lora-import",
  platforms: [.macOS(.v13)],
  dependencies: [
    .package(url: "https://github.com/drawthingsai/draw-things-community.git", revision: "cb2d4c61d1b58816ce1843481e74293a240e5bf4")
  ],
  targets: [
    .executableTarget(
      name: "dt-lora-import",
      dependencies: [.product(name: "_MediaGenerationKit", package: "draw-things-community")]
    )
  ]
)

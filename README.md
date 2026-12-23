# OneHandUI engine

Prebuilt binaries for [OneHandUI](https://github.com/onehandui/onehandui), a local image generation app for Apple Silicon Macs. OneHandUI's setup downloads them from this repo's releases.

- `gRPCServerCLI`: the [Draw Things](https://github.com/drawthingsai/draw-things-community) gRPC server, v26.1128.0 (commit `cb2d4c61d1b58816ce1843481e74293a240e5bf4`), with OneHandUI's patches:
  - `0001-ip-adapter-reference-select.patch`
  - `0002-regional-prompts.patch`
  - `0003-prompt-escapes.patch`
  - `0004-textual-inversions.patch`
  - `0005-regional-ip-adapters.patch`
- `dt-lora-import`: converts LoRAs to the engine's format with Draw Things' own importer (`dt-lora-import/`).

Each release is named `engine-<id>`, where the id is a hash of the files here. The binaries are gzipped; OneHandUI checks them against the SHA-256s it pins.

## Building them yourself

Needs Xcode or its command line tools.

```sh
git clone https://github.com/drawthingsai/draw-things-community.git
cd draw-things-community
git checkout cb2d4c61d1b58816ce1843481e74293a240e5bf4
for p in ../patches/*.patch; do git apply "$p"; done
swift build -c release --product gRPCServerCLI
# Stamp the SDK in use, or Metal compiles shaders without bfloat and bf16 models crash:
vtool -set-build-version macos 13.0 "$(xcrun --show-sdk-version)" -replace -output gRPCServerCLI .build/release/gRPCServerCLI
codesign -f -s - gRPCServerCLI

cd ../dt-lora-import
swift build -c release
```

## License

GPL-3.0, like Draw Things (see `LICENSE.md`).

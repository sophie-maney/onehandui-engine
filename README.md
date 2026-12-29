# OneHandUI engine

Prebuilt binaries for [OneHandUI](https://github.com/onehandui/onehandui), a local image generation app. OneHandUI's setup downloads them from this repo's releases. These are for Apple Silicon Macs; [Linux with an NVIDIA GPU](#linux-nvidia) has builds of its own.

- `gRPCServerCLI`: the [Draw Things](https://github.com/drawthingsai/draw-things-community) gRPC server, v26.1128.0 (commit `cb2d4c61d1b58816ce1843481e74293a240e5bf4`), with OneHandUI's patches:
  - `0001-ip-adapter-reference-select.patch`
  - `0002-regional-prompts.patch`
  - `0003-prompt-escapes.patch`
  - `0004-textual-inversions.patch`
  - `0005-regional-ip-adapters.patch`
  - `0006-zero-terminal-snr.patch`
- `dt-lora-import`: converts LoRAs to the engine's format with Draw Things' own importer (`dt-lora-import/`).

Each Mac release is named `engine-<id>`, where the id is a hash of `VERSION`, `patches/` and `dt-lora-import/`. The binaries are gzipped; OneHandUI checks them against the SHA-256s it pins.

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

## Linux (NVIDIA)

The releases named `engine-linux-<id>` hold the same server for x86-64 Linux with CUDA, plus Draw Things' own import tools (`LoRAConverter` and `draw-things-cli`), and in `cuda.tar.zst` the CUDA and other libraries they need. Unpack both archives into one folder (`zstd -d --long=30`, then `tar -x`) and start the programs there. They need an NVIDIA driver from the 570 series or newer. The id is a hash of `VERSION`, `patches/` and `linux/`.

`ghcr.io/sophie-maney/onehandui-engine` is the same as a Docker image. It also needs the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html).

```sh
docker run --gpus all -p 127.0.0.1:7859:7859 -v <models folder>:/models -v onehandui-cuda-cache:/cache ghcr.io/sophie-maney/onehandui-engine
```

The server has no login, so keep its port on localhost.

To build it from this repo (no GPU needed; the first build takes 1 to 2 hours and tens of GB). `linux/patches` holds what only the Linux build needs:

```sh
docker build --platform linux/amd64 -t engine-toolchain linux
mkdir -p out
docker run --rm --init --platform linux/amd64 -v engine-work:/work -v "$PWD/out:/out" \
  -v "$PWD:/repo:ro" -e VENDOR=/repo -e JOBS=3 engine-toolchain bash /repo/linux/build.sh
docker build --platform linux/amd64 -f linux/runtime.Dockerfile --build-arg TOOLCHAIN=engine-toolchain \
  --build-context bin=out -t onehandui-engine linux
```

## License

GPL-3.0, like Draw Things (see `LICENSE.md`). The Linux builds also contain NVIDIA's CUDA and cuDNN libraries, under NVIDIA's own licenses.

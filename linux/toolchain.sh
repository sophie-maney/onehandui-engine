#!/bin/bash
# Installs what the Linux (CUDA) engine build needs: clang, Swift and Bazel. Runs as root on
# x86-64 Ubuntu 22.04 with CUDA and cuDNN's development files, such as the image
# nvidia/cuda:12.8.1-cudnn-devel-ubuntu22.04. The Dockerfile next to it runs it; on a rented
# GPU machine started from that image, run it once by hand, then build.sh.
set -euo pipefail
SWIFT=6.4.2 # what Draw Things' own runtime image uses (Scripts/docker/cudaSwiftDockerfile)
BAZEL=7.4.1 # .bazelversion of the pinned engine source
BAZEL_SHA256=c97f02133adce63f0c28678ac1f21d65fa8255c80429b588aeeba8a1fac6202b

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  binutils build-essential ca-certificates clang curl file git gnupg libatlas-base-dev \
  libblas-dev libcurl4-openssl-dev libedit2 libjpeg-dev libncurses-dev libomp-dev libpng-dev \
  libpython3-dev libsqlite3-0 libxml2-dev libz3-dev lld llvm patch pkg-config python3 python-is-python3 tzdata \
  unzip xz-utils zip zlib1g-dev
rm -rf /var/lib/apt/lists/*

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"

curl -fsSL -o bazel "https://github.com/bazelbuild/bazel/releases/download/$BAZEL/bazel-$BAZEL-linux-x86_64"
echo "$BAZEL_SHA256  bazel" | sha256sum -c -
install -m 755 bazel /usr/local/bin/bazel

name="swift-$SWIFT-RELEASE"
url="https://download.swift.org/swift-$SWIFT-release/ubuntu2204/$name/$name-ubuntu22.04.tar.gz"
curl -fsSL -o swift.tar.gz "$url"
curl -fsSL -o swift.tar.gz.sig "$url.sig"
export GNUPGHOME="$tmp/gnupg"
mkdir -m 700 "$GNUPGHOME"
curl -fsSL https://www.swift.org/keys/all-keys.asc | gpg --batch --quiet --import
gpg --batch --verify swift.tar.gz.sig swift.tar.gz
mkdir -p /usr/local/swift
tar -xzf swift.tar.gz -C /usr/local/swift --strip-components=1
/usr/local/swift/usr/bin/swiftc --version

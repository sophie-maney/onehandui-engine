#!/bin/bash
# Builds OneHandUI's engine and its import tools for x86-64 Linux with NVIDIA CUDA, from the
# pinned Draw Things source with our patches. No GPU is needed to build. Runs inside the
# toolchain (toolchain.sh): in a container through scripts/build-engine-linux.sh, or directly
# on a rented GPU machine:
#   WORK=/workspace/engine OUT=/workspace/out bash scripts/engine-linux/build.sh
#
# Usage: build.sh [target ...]   Bazel targets; default: the server and both importers.
# Environment:
#   WORK       source checkout and Bazel's caches (tens of GB, reused by later builds)
#   OUT        where the finished binaries go
#   VENDOR     the repo's vendor/drawthings (default: found next to this script)
#   GPU_ARCHS  CUDA compute capabilities: 7.5 = RTX 20, 8.0 = A100, 8.6 = RTX 30 (and 40).
#              rules_cuda rejects 12.0 (RTX 50). Those cards should get the 8.6 PTX, which is
#              included too and which the driver compiles for the card on first use (untested).
#   JOBS, RAM_MB  Bazel's limits on parallel steps and on the memory it plans with. Some CUDA
#              files take several GB each, and Bazel doesn't know that.
set -euo pipefail
WORK="${WORK:-/work}"
OUT="${OUT:-/out}"
HERE="$(cd "$(dirname "$0")" && pwd)"
VENDOR="${VENDOR:-$HERE/../../vendor/drawthings}"
GPU_ARCHS="${GPU_ARCHS:-7.5,8.0,8.6}"
JOBS="${JOBS:-$(nproc)}"
RAM_MB="${RAM_MB:-$(awk '/MemTotal/ {print int($2 / 1024 * 0.7)}' /proc/meminfo)}"
[ $# -gt 0 ] || set -- Apps:gRPCServerCLI Apps:LoRAConverter Apps:DrawThingsCLI

COMMIT="$(sed -n 's/^commit: //p' "$VENDOR/VERSION")"
SRC="$WORK/src"
LLVM="$(llvm-config --prefix)"
export PATH="$LLVM/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/cuda/bin:/usr/local/swift/usr/bin"

mkdir -p "$SRC" "$OUT"
cd "$SRC"
if [ ! -d .git ]; then
  git init -q
  git remote add origin https://github.com/drawthingsai/draw-things-community.git
fi
git cat-file -e "$COMMIT^{commit}" 2>/dev/null || git fetch -q --depth 1 origin "$COMMIT"
git checkout -q --force "$COMMIT"
git clean -fdq
for p in "$VENDOR"/patches/*.patch; do
  git apply --index "$p"
  echo "applied $(basename "$p")"
done
# Linux only, so not in vendor/: the Mac engine's bundle id is a hash of the patches there.
for p in "$HERE"/patches/*.patch; do
  git apply --index "$p"
  echo "applied $(basename "$p")"
done

# What Draw Things' Scripts/install.sh does on Linux, without its git hooks.
ln -sfn WORKSPACE.linux WORKSPACE
echo "try-import %workspace%/.bazelrc.linux" > .bazelrc
rm -f clang.bazelrc
bash Scripts/setup_clang.sh "$LLVM"
# The CUDA settings from Draw Things' README, for this toolchain's paths.
cat > .bazelrc.local <<RC
build --action_env TF_NEED_CUDA=1
build --action_env TF_CUDA_CLANG=0
build --action_env GCC_HOST_COMPILER_PATH=$LLVM/bin/clang
build --action_env CLANG_CUDA_COMPILER_PATH=$LLVM/bin/clang
build --action_env CUDA_TOOLKIT_PATH=/usr/local/cuda
build --action_env CUDNN_INSTALL_PATH=/usr
build --action_env TF_CUDA_PATHS=/usr/local/cuda,/usr
build --action_env TF_CUDA_VERSION=12.8
build --action_env TF_CUDNN_VERSION=9
build --action_env TF_CUDA_COMPUTE_CAPABILITIES=$GPU_ARCHS
build --action_env TMP=/tmp
build --config=clang
build --config=cuda
build --linkopt="-z nostart-stop-gc"
build --host_linkopt="-z nostart-stop-gc"
build --define=enable_sm80=true
# This file needs a C++17 template rule that clang before 19 leaves off.
build --per_file_copt=ccv_nnc_8i_rowwise_gemm.cu@-nvcc_options,compiler-options=-frelaxed-template-template-args
build --compilation_mode=opt
build --spawn_strategy=local
build --disk_cache=$WORK/cache
build --local_resources=memory=$RAM_MB
common --repository_cache=$WORK/repos
# On a Mac (Rosetta), fetching on its worker threads hung: Bazel missed that a helper had ended.
common --experimental_worker_for_repo_fetching=off
RC

build() {
  bazel --output_user_root="$WORK/bazel" build --color=no --curses=no \
    --show_progress_rate_limit=20 --verbose_failures --keep_going "$@"
}
oom_kills() { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo 0; }
# Together, so they share the parallel steps. What did build is cached, so when compilers were
# killed for lack of memory, go on with fewer at a time. If it still fails, build one by one,
# so a target that fails doesn't take the others with it.
all=no
for jobs in "$JOBS" 2 1; do
  before=$(oom_kills)
  if build --jobs="$jobs" "$@"; then
    all=yes
    break
  fi
  [ "$(oom_kills)" != "$before" ] || break
  echo "Out of memory with $jobs jobs"
done
failed=""
for target in "$@"; do
  if [ $all = yes ] || build --jobs=1 "$target"; then
    install -m 755 "bazel-bin/${target%%:*}/${target##*:}" "$OUT/${target##*:}"
    echo "built $OUT/${target##*:}: $(file -b "$OUT/${target##*:}")"
  else
    failed="$failed $target"
  fi
done
bazel --output_user_root="$WORK/bazel" shutdown || true
[ -z "$failed" ] || { echo "Failed:$failed" >&2; exit 1; }

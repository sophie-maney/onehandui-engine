# The toolchain for the Linux (CUDA) engine build; see scripts/build-engine-linux.sh.
FROM nvidia/cuda:12.8.1-cudnn-devel-ubuntu22.04
COPY toolchain.sh /tmp/toolchain.sh
RUN bash /tmp/toolchain.sh && rm /tmp/toolchain.sh

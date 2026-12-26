# The Linux engine and its import tools with only what they need to run; built by
# scripts/package-engine-linux.sh. Needs an NVIDIA GPU, a driver from the 570 series or newer
# and the NVIDIA Container Toolkit:
#   docker run --gpus all -p 127.0.0.1:7859:7859 -v <models folder>:/models onehandui-engine
ARG TOOLCHAIN
FROM ${TOOLCHAIN} AS toolchain

FROM nvidia/cuda:12.8.1-base-ubuntu22.04
# The CUDA libraries the binaries link to, with cuDNN in the version they were built against.
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates libatlas3-base libcurl4 libjpeg8 libomp5-14 libpng16-16 libxml2 tzdata zlib1g \
      libcublas-12-8 libcufft-12-8 libcufile-12-8 libcurand-12-8 libcudnn9-cuda-12=9.8.0.87-1 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=toolchain /usr/local/swift/usr/lib/swift/linux/*.so /usr/local/lib/swift/
COPY --from=bin gRPCServerCLI LoRAConverter /usr/local/bin/
COPY --from=bin DrawThingsCLI /usr/local/bin/draw-things-cli
RUN echo /usr/local/lib/swift > /etc/ld.so.conf.d/swift.conf && ldconfig \
    && for b in gRPCServerCLI LoRAConverter draw-things-cli; do \
         if ldd /usr/local/bin/$b | grep "not found"; then exit 1; fi; \
       done
# On GPUs the binaries hold no ready-made code for (RTX 50), the driver compiles it on first
# use. Mount a volume here to keep the result between containers.
ENV CUDA_CACHE_PATH=/cache CUDA_CACHE_MAXSIZE=4294967296
EXPOSE 7859
ENTRYPOINT []
CMD ["gRPCServerCLI", "/models", "--address", "0.0.0.0", "--port", "7859", "--no-tls", "--no-response-compression", "--name", "onehandui"]
# Links the published package to its source.
LABEL org.opencontainers.image.source=https://github.com/sophie-maney/onehandui-engine \
      org.opencontainers.image.description="Draw Things' gRPC server and import tools for NVIDIA GPUs, with OneHandUI's patches" \
      org.opencontainers.image.licenses=GPL-3.0-only

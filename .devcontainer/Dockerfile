FROM ubuntu:26.04 AS base

ARG TARGETARCH

# Install system packages and configure the RVX user.
RUN --mount=type=bind,source=versions.env,target=/tmp/versions.env \
    --mount=type=bind,source=scripts/install-system.sh,target=/tmp/install-system.sh \
    bash /tmp/install-system.sh

# Set locale environment variables.
ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

# Install prebuilt development tools: Verilator, Verible, RISC-V GNU Toolchain,
# RISC-V Sail and uv.
RUN --mount=type=bind,source=versions.env,target=/tmp/versions.env \
    --mount=type=bind,source=scripts/install-tools.sh,target=/tmp/install-tools.sh \
    bash /tmp/install-tools.sh "$TARGETARCH"

# Switch to the RVX user and set the working directory.
USER rvx
WORKDIR /home/rvx

# Set environment variables for ACT and uv.
ENV ACT_DIR="/home/rvx/riscv-arch-test" \
    HOME="/home/rvx" \
    UV_NO_DEV=1 \
    PATH="/home/rvx/.local/bin:${PATH}"

# Install ACT4 (RISC-V Architecture Compatibility Test) Framework
RUN --mount=type=bind,source=versions.env,target=/tmp/versions.env \
    --mount=type=bind,source=scripts/install-act4.sh,target=/tmp/install-act4.sh \
    bash /tmp/install-act4.sh

# Install documentation tools in the default Python environment.
RUN --mount=type=bind,source=versions.env,target=/tmp/versions.env \
    --mount=type=bind,source=scripts/install-docs.sh,target=/tmp/install-docs.sh \
    bash /tmp/install-docs.sh

ENV PATH="/home/rvx/.venv/bin:${PATH}"

# OCI image metadata
ARG VCS_REF=""
LABEL org.opencontainers.image.title="RVX development environment" \
      org.opencontainers.image.description="Tools to build, simulate and test RVX" \
      org.opencontainers.image.source="https://github.com/rafaelcalcada/rvx" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.revision="${VCS_REF}"

CMD ["bash"]

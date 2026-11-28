FROM scratch

# 多架构：buildx 会按平台注入 TARGETARCH（amd64 / arm64），TARGETVARIANT 在 arm/v7 时是 v7
ARG TARGETARCH
ARG TARGETVARIANT

LABEL org.opencontainers.image.authors="Hraulein" \
      org.opencontainers.image.title="openwrt-openclash" \
      org.opencontainers.image.description="ImmortalWrt 24.10 + OpenClash，Docker 旁路由（多架构）" \
      org.opencontainers.image.source="https://github.com/hraulein/OpenWrt-Docker" \
      org.opencontainers.image.licenses="MIT"

ENV TZ=Asia/Shanghai

# 构建上下文里按架构放好 rootfs-<TARGETARCH><TARGETVARIANT>.tar.gz
ADD rootfs-${TARGETARCH}${TARGETVARIANT}.tar.gz /

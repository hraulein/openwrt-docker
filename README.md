# OpenWrt Docker 镜像（ImmortalWrt 24.10 + OpenClash）

基于 [ImmortalWrt](https://github.com/immortalwrt/immortalwrt) 24.10 快照自动构建的 OpenWrt Docker 镜像，
自带 OpenClash 与 mihomo 内核，适合做 Docker 旁路由。

- 镜像：Docker Hub [`hraulein/openwrt`](https://hub.docker.com/r/hraulein/openwrt)
- 架构：`linux/amd64`（x86/64）、`linux/arm64`（armsr/armv8）
- 基础：ImmortalWrt `24.10-SNAPSHOT`，跟随上游快照更新
- 内置：OpenClash + mihomo 内核、PassWall、Argon 主题、nlbwmon，以及 curl / htop / nano / vim-full 等常用工具


## 标签

| 标签 | 含义 |
| --- | --- |
| `latest` | 最近一次构建 |
| `24.10` | 24.10 系列 |
| `24.10-<rev>` | 对应 ImmortalWrt 快照版本，如 `24.10-r34053-af0775ab50` |
| `24.10-<日期>` | 构建日期，如 `24.10-20261128` |

多架构镜像按宿主架构自动选择，也可以显式指定：

```bash
docker pull hraulein/openwrt:latest
docker pull --platform linux/arm64 hraulein/openwrt:latest
```

## 使用（macvlan 旁路由）

旁路由需要和主路由处于同一个二层网络、并占一个同网段的独立 IP，所以用 macvlan。

### 准备配置目录（两种方式都要）

```bash
mkdir -p openwrt/config
docker run --rm hraulein/openwrt:latest tar -c -C /etc/config . | tar -x -C openwrt/config
```

### 方式一：docker run

```bash
# 1. 建 macvlan 网络（网段/网关/网卡换成你自己的）
docker network create -d macvlan \
  --subnet=192.168.1.0/24 --gateway=192.168.1.1 -o parent=eth0 macnet

# 2. 起容器（给旁路由一个同网段的固定 IP）
docker run -d --restart always --name openwrt --privileged \
  --network macnet --ip 192.168.1.254 \
  -v "$PWD/openwrt/config:/etc/config" \
  hraulein/openwrt:latest /sbin/init
```

### 方式二：docker-compose

```yaml
services:
  openwrt:
    image: hraulein/openwrt:latest
    container_name: openwrt
    restart: always
    privileged: true
    cap_add:
      - NET_ADMIN
      - SYS_MODULE
    command: /sbin/init
    environment:
      TZ: Asia/Shanghai
    volumes:
      - ./openwrt/config:/etc/config
      - /etc/localtime:/etc/localtime:ro
      - /etc/timezone:/etc/timezone:ro
    networks:
      openwrt_macnet:
        ipv4_address: 192.168.1.254

networks:
  openwrt_macnet:
    driver: macvlan
    driver_opts:
      parent: eth0            # 换成宿主机的物理网卡，如 enp1s0 / enp2s0
    ipam:
      config:
        - subnet: 192.168.1.0/24
          gateway: 192.168.1.1
          ip_range: 192.168.1.254/32    # 只把 .254 留给旁路由
```

```bash
docker compose up -d
```


然后访问 `http://<旁路由 IP>/` 进 LuCI。

### 几个容易踩的点

- **`ip_range` 建议收紧成单个 IP**（上面的 `/32`）。不写的话 Docker 会把这个范围当成自己的地址池，可能和主路由 DHCP 派出去的地址撞车；同时在主路由上把这个 IP 排除掉。
- **不用手动开混杂模式**：创建 macvlan 网络时 Docker 会自动把父网卡设为 promisc。
- **宿主机访问不到旁路由**：macvlan 的特性，宿主机和容器在同一网段互不可达（局域网里其它机器正常）。宿主自己要访问（比如 `curl http://192.168.1.254`）需要加一条路由：

  ```bash
  sudo ip route add 192.168.1.254 dev <宿主上的 macvlan 接口>
  ```

### 更新镜像

```bash
docker compose pull openwrt
docker compose up -d openwrt
```

## 镜像里的默认值

- **root 空密码**：首次登录无需输入密码, 登录后请自行设置密码；
- **不启动 DHCP**：避免和主路由抢地址；
- **lan 区做 NAT**：容器只转发不做 NAT 的话，客户端流量的回程会被主路由直接送回客户端、
  绕过容器，形成不对称路径，导致 TLS 大包（图片、握手）被丢、要重传几十秒 —— 表现就是
  「文字正常、图片一直转圈」。NAT 之后回程也走容器，路径对称。
- **关闭 flow offloading / fullcone**：这两个是纯性能特性，依赖 OpenWrt 自己编译的内核模块，
  容器里用宿主内核加载不了，开着会导致 `fw4` 拒绝加载整份防火墙规则。

内核在 `/etc/openclash/core/clash_meta`。

## 自动构建

- 每天 03:00（UTC+8）检查两件事：[ImmortalWrt 快照 rev](https://downloads.immortalwrt.org/releases/24.10-SNAPSHOT/)
  和 [mihomo 最新版本](https://github.com/MetaCubeX/mihomo/releases)，任意一个变化就重建全部架构并推送dockerhub；

## 来源与致谢

- [zzsrv/OpenWrt-Docker](https://github.com/zzsrv/OpenWrt-Docker)
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt)
- [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)
- [OpenClash](https://github.com/vernesong/OpenClash)
- [mihomo](https://github.com/MetaCubeX/mihomo)

## License

[MIT](LICENSE)

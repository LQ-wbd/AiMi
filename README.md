# AiMi

[sing-box](https://sing-box.sagernet.org/) 一站式管理脚本：在服务器上安装 sing-box 核心，一条命令完成节点的添加、修改、删除、查看、中转、证书申请、DNS 设置和升级卸载。装好之后日常管理只用 `AiMi` 一个命令。

支持 25 种协议：TUIC、Trojan、Hysteria2、VMess（WS / TCP / HTTP / QUIC / H2-TLS / WS-TLS / HTTPUpgrade-TLS）、VLESS（H2-TLS / WS-TLS / HTTPUpgrade-TLS / REALITY / HTTP2-REALITY）、Trojan（H2-TLS / WS-TLS / HTTPUpgrade-TLS）、Shadowsocks、Socks、AnyTLS、Mixed、Snell（5 / 6）、ShadowTLS（1 / 2 / 3）、Naive。

还支持：中转节点、TLS 节点自动配 [Caddy](https://caddyserver.com/) 反代并申请受信任证书、DNS 设置、从 xray / v2ray 脚本导入旧配置、核心 / 脚本 / Caddy 更新、日志查看、BBR 优化。

## 安装

环境要求：root 用户；Ubuntu / Debian 或 CentOS，有 systemctl；64 位 amd64 或 arm64；联网下载。

```bash
bash <(curl -Ls https://raw.githubusercontent.com/LQ-wbd/AiMi/main/install.sh)
```

```bash
bash <(wget -qO- -o- https://github.com/LQ-wbd/AiMi/raw/main/install.sh)
```

安装脚本并行下载 sing-box（默认最新版）、AiMi 脚本和 [jq](https://jqlang.org/)（本机没有时才下载），装 wget / tar 依赖，开 NTP 时间同步，写 systemd 服务，内核支持时默认开启 BBR，最后自动添加一个 VLESS-REALITY 节点。已装过会提示已安装，重装用 `AiMi reinstall`。

安装参数：

| 参数 | 说明 |
| --- | --- |
| `-f, --core-file <路径>` | 用本地 sing-box 压缩包安装，不下载核心 |
| `-l, --local-install` | 用当前目录的脚本文件安装，不下载脚本包 |
| `-p, --proxy <地址>` | 用代理下载，支持 http / socks5 |
| `-v, --core-version <版本>` | 指定 sing-box 版本安装 |
| `-h, --help` | 显示安装帮助 |

`-f` 和 `-v` 不能同时用。下载镜像可用环境变量 `GITHUB_MIRROR` / `GITHUB_API_MIRROR` 指定。

装完有什么：管理命令 `AiMi`（另有中文别名 `万物`）、sing-box 在 `/etc/sing-box/bin/sing-box`、脚本在 `/etc/sing-box/sh/`、节点配置在 `/etc/sing-box/conf/`、主配置 `/etc/sing-box/config.json`、systemd 服务 `sing-box.service` 开机自启、日志在 `/var/log/sing-box/`。

## 快速上手

不带参数执行 `AiMi` 进入交互主菜单（添加、更改、查看、删除、中转、运行管理、更新、卸载等 11 项），做完一项自动回到菜单。

```bash
AiMi add reality              # 交互式添加，一步步问
AiMi add reality auto auto auto   # auto 位置自动生成端口 / UUID / 伪装域名
AiMi add trojan auto auto example.com  # 带域名自动走 Caddy 申请受信任证书
AiMi info                     # 查看节点和分享链接
AiMi url Trojan-443           # 只显示分享链接
AiMi client VLESS-REALITY-443 # 生成 sing-box 客户端配置（需核心 >= 1.13.0）
```

协议可用别名：`r`（VLESS-REALITY）、`rh2`、`ws`、`wss`、`ss`、`hy2`、`tuic`、`socks`，也可以用完整名字如 `AiMi add VLESS-WS-TLS`。加完直接显示节点信息和分享链接，粘贴到客户端就能导入。

## 常用命令

| 命令 | 说明 |
| --- | --- |
| `AiMi version` | 显示 sing-box / 脚本 / Caddy 版本 |
| `AiMi add [协议] [参数...]` | 添加节点，参数可写 `auto` 自动生成 |
| `AiMi relay` | 添加中转节点 |
| `AiMi change [节点名] [选项]` | 更改配置 |
| `AiMi del [节点名]` | 删除节点（无二次确认） |
| `AiMi info [节点名]` | 查看节点和分享链接 |
| `AiMi cert [域名]` | 申请并复用受信任证书，Caddy 自动续期 |
| `AiMi dns` | 设置 DNS |
| `AiMi import` | 导入 xray / v2ray 脚本配置 |
| `AiMi update [core \| sh \| caddy]` | 更新核心 / 脚本 / Caddy |
| `AiMi status` / `start` / `stop` / `restart` | 运行管理 |
| `AiMi log` | 查看日志 |
| `AiMi bbr` | 启用 BBR（内核支持时） |
| `AiMi help` | 显示全部命令帮助 |

改单个参数有快捷命令，改完自动重建配置、重启服务并显示新分享链接：

```bash
AiMi passwd Hysteria2-443 新密码   # 改密码（VLESS 改 UUID 用 AiMi id）
AiMi port Trojan-443 8443          # 改端口
AiMi id VLESS-REALITY-443 auto     # 改 UUID
```

其余还有 `host`（域名）、`path`、`key`、`method`、`sni`、`web`（伪装网站）、`new`（改协议）、`full`（改多个参数）。`AiMi bin [...]` 可直接运行 sing-box 命令，如 `AiMi generate uuid`。

## 节点命名

节点名自动生成，不是用户起的：有域名为 `协议-域名`，无域名为 `协议-端口`，中转节点为 `协议-Relay-端口`。改端口或域名后节点名跟着变，之后要用新名字操作。不要手工改文件名和配置文件，改乱了用 `AiMi fix 节点名` / `AiMi fix-config.json` 重建。

## 常见问题

**证书怎么申请**：加带域名的 TLS 节点时自动装 Caddy 并申请受信任证书、自动续期；也可单独 `AiMi cert example.com`。失败时查域名是否解析到本机、80 / 443 是否能公网访问、Caddy 是否运行。无域名节点用自签证书，客户端要跳过校验。Naive 必须用受信任证书。

**DNS 怎么设**：`AiMi dns` 交互选择，或 `AiMi dns 11`（1.1.1.1）、`AiMi dns cf`（DoH Cloudflare）、`AiMi dns set 1.1.1.1,8.8.8.8`、`AiMi dns none` 清空。核心 >= 1.14 自动用新版 DNS 格式。

**节点删了能恢复吗**：不能，`del` / `ddel` 无二次确认。

**升级失败**：先 `AiMi test` 看报错；可指定版本重装核心 `AiMi update core v1.11.0`，或 `AiMi fix-all` 重建配置，都不行 `AiMi reinstall`。

**客户端连不上**：依次查 `AiMi status`、`AiMi test`、`AiMi info 节点名`，域名节点再确认解析和证书到期时间。

## 卸载

```bash
AiMi uninstall
```

交互确认：装了 Caddy 时可选只卸 sing-box，还是连 Caddy 一起卸。卸载删除 `/etc/sing-box` 全部内容、日志、命令软链、systemd 服务和 alias。想保留节点配置先备份：`cp -r /etc/sing-box/conf /root/`。

## 许可证

GPL-3.0

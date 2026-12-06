# Reims-Go on Linux

把官方的 Windows 图形界面 `Reims-Go` 编译到 Linux 上，并让它通过插件驱动管理本机的
`reims-ctl` 虚拟机（reims-vgpu）。

状态：**可用**。引擎页宿主信息真实、VM 列表/启动/关机/Show window 全走 `reims-ctl`。

## 为什么能这么做

上游的 UI 是 Wails v2（React），本身跨平台；`_windows.go` 之外有 44 个 `!windows`
桩文件，保证非 Windows 平台能编译。所以移植 = 补宿主探测 + 写驱动适配层，不用改 UI。

## 组成

| 部分 | 位置 | 说明 |
| :--- | :--- | :--- |
| 应用源码 | `agent-use/tmp/1a8e4a6c/reims-go`（浅克隆） | 上游 `Nwflower/Reims-Go` |
| 驱动插件 | `01-projects/reims-go-linux/` | 本仓库，Python sidecar + 清单 |
| 构建产物 | `agent-use/tmp/1a8e4a6c/reims-go/build/bin/reims-go` | 22 MB 单文件 |

## 编译

```bash
cd <reims-go 源码>
export PATH="$HOME/go/bin:$HOME/.local/share/fnm/node-versions/v24.21.0/installation/bin:$PATH"
wails build -tags webkit2_41
```

依赖：`go` ≥1.26、`node` 22+、`pnpm` 10、Wails CLI v2.17.1、`webkit2gtk-4.1`。

`-tags webkit2_41` 必须加：Wails 默认找 `webkit2gtk-4.0`，Arch 仓库只提供 4.1。

Go 模块代理（国内）：
```bash
go env -w GOPROXY=https://goproxy.cn,direct
go env -w GOSUMDB=sum.golang.google.cn
```

## 对上游源码的三处修改

| 文件 | 改动 | 原因 |
| :--- | :--- | :--- |
| `frontend/src/types.ts` | `plugin.MarketCatalogItem` → `market.MarketCatalogItem`（含 import） | 上游类型引用的命名空间和实际生成的不一致，前端编译失败 |
| `internal/host/stubs_hardware_other.go` | 构建标签 `!windows` → `!windows && !linux` | 让 Linux 走真实实现 |
| `internal/host/hardware_linux.go`（新增） | 内存/核心/磁盘/Vulkan/KVM/进程统计 | 上游桩返回 0，界面上全是 `—` |
| `internal/app/app.go` | `AppState` 增加 `Drivers` 字段并填充 | 前端据此判断"有插件驱动就算就绪" |
| `frontend/src/App.tsx` | `hostReady` 接受插件驱动 | 否则底部常驻「Virtualization not ready」 |

## 插件安装

```bash
cd 01-projects/reims-go-linux && ./package.sh
<reims-go> plugin install dist/community.reimsctl.linux-0.1.0.zip
# 关键一步：zip 解压丢了执行位，必须手动补
chmod +x ~/Data/reims-go/plugins/pkgs/community.reimsctl.linux/0.1.0/sidecar/reims-ctl-driver
<reims-go> plugin enable --approve-high-risk community.reimsctl.linux
```

`--approve-high-risk` 是因为插件声明了 `driver:vm` / `process:spawn`（L3 原生子进程）。

## 协议备忘

- 宿主 ↔ sidecar：**Content-Length 分帧的 JSON-RPC 2.0**（同 LSP），走 stdin/stdout
- 宿主调用插件：`driver/list`、`driver/show`、`driver/start`、`driver/stop`、
  `driver/validateCreate`、`driver/validateSet`、`driver/logs`、`driver/phase`，
  以及握手 `plugin/initialize`（回 `{pluginApi, capabilities}`）
- 插件调用宿主：`host/vm.spawn`、`host/vm.stop`、`host/vm.isRunning`、`host/notify` 等
- `driver/list` 期望 `{"vms": [{name, driver_id, driver_name, state, pid, directory, cpus, memory, ...}]}`
- `reims-ctl list --json` 给 `[{dir, name, pid, state}]`，`show` 没有 JSON，按文本解析

## 已知遗留

- `reims-go doctor` 的 WHPX 一行文案写死为「WinHvPlatform.dll active」，Linux 上应显示 KVM
- Engine 页的 `Install`（安装便携运行时）仍可点，会下载 **Windows 版 QEMU**，Linux 上不该用
- 进程亲和性（`SetProcessAffinityMask`）在 Linux 上是空实现（AMD 无大小核，用不到）
- 插件的执行位问题要靠安装后 `chmod` 补，上游解压逻辑没有处理 POSIX 权限

## 贡献者

- fravelwang
- DeepSeek v4.1 Flash 1017（协助定位与实现）

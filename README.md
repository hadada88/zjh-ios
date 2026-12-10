# 炸金花 iOS（原生 SwiftUI · 联机版）

原生实现的炸金花，不是网页套壳。支持**联网对战**和**单机练习**两种模式。

## 功能

- **联网对战**：登录/注册 → 创建房间或输入房间号加入 → 与好友实时对战
  - 房间号分享、准备/开始、添加机器人、看牌/跟注/加注/弃牌/比牌/全下、结算
  - WebSocket 实时同步，掉线自动重连，重连后自动回到房间
- **单机练习**：1 人 + 1~4 个 AI，本地运行，规则可配（A23、235 吃豹子、底注等）
- 牌型：单张/对子/顺子/金花/同花顺/豹子

## 联机后端

默认连接已部署的公共测试服务（网关地址与 sharecode 内置于 `Net/Net.swift` 的 `NetConfig`）。
如需换服务器，改 `base` 和 `sharecode` 即可。

测试账号：
| 账号 | 密码 |
|---|---|
| guest001 | 123456 |
| testplayer | test1234 |

账号需先注册；同一账号只能一处在线，新登录会挤掉旧设备。

## 编译 / 出包

Linux 无法产出 iOS 可执行文件，走 GitHub Actions 的 macOS runner：

1. 改代码后 push 到 `https://github.com/hadada88/zjh-ios` 的 `main`
2. `.github/workflows/build.yml` 自动 `xcodebuild` 编译 → ldid 伪签名 → 打包 IPA
3. 在 Actions 页面下载 artifact（`ZhaJinHua-unsigned.ipa`）

本地 Mac 也可运行 `./build-ipa.sh` 一键出包。

## 安装

TrollStore（巨魔）：文件 App 打开 IPA → 分享 → TrollStore → Install。
已用 ldid ad-hoc 伪签名，arm64，最低 iOS 15.0。

## 工程结构

- `Net/Net.swift`：HTTP API + WebSocket 客户端（无第三方依赖）
- `Views/OnlineView.swift`：登录/大厅 + 流程状态机
- `Views/OnlineRoomView.swift`：联机牌桌
- `Models/`、`Views/GameView.swift`：单机模式
- `gen_project.py`：生成 Xcode 工程（新增 Swift 文件需同步加入 sources 列表）

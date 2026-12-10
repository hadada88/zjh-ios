# 炸金花 · 原生 iOS App（TrollStore / 巨魔）

原生 **Swift + SwiftUI** 实现的单机炸金花（三张牌）游戏，**不是网页套壳**。所有牌型判定、发牌、下注、比牌、AI 逻辑都在 App 本地运行，无需联网、无需服务端。

## 功能

- 真·原生炸金花玩法：发牌 → 暗注/明注 → 看牌/跟注/加注/弃牌/比牌 → 开牌结算
- 牌型判定：单张 / 对子 / 顺子 / 金花 / 同花顺 / 豹子
- 可配置规则：A23 算顺子、235 吃豹子、底注、机器人数量（1–4）、初始筹码
- 1 个真人 + 多个 AI 机器人对手，AI 根据牌力决策
- 纯本地逻辑，牌面不下发、不联网

## 安装（巨魔 / TrollStore）

1. 拿到 `ZhaJinHua.ipa`
2. 在已安装 TrollStore 的设备上，用「文件」App 打开 IPA → 分享 → TrollStore → Install
3. 桌面出现「炸金花」图标，直接打开（无需签名、无需越狱）

> 需要设备已安装 TrollStore 2（支持 iOS 14.0–17.4.1 等，具体看设备）。

## 编译 IPA

IPA 必须在 **macOS + Xcode** 环境编译（Linux 没有 UIKit/SwiftUI 和 Mach-O 工具链）。两条路：

### 方式 A：GitHub Actions（已配置好）
仓库 `hadada88/zjh-ios` 里 `.github/workflows/build.yml` 会自动在 macOS runner 编译、ldid 伪签名、产出 `ZhaJinHua-unsigned.ipa`。在 Actions 页面下载 artifact 即可。

### 方式 B：本地 Mac 一键编译
```bash
brew install ldid          # 用于伪签名
chmod +x build-ipa.sh
./build-ipa.sh             # 产出 ZhaJinHua.ipa
```

## 目录结构

```
ZhaJinHuaApp/
├── ZhaJinHuaApp/
│   ├── ZhaJinHuaAppApp.swift      # App 入口
│   ├── Models/
│   │   ├── Card.swift             # 牌 / 花色 / 牌型判定 / 比较
│   │   ├── Deck.swift             # 洗牌发牌
│   │   └── GameEngine.swift       # 游戏状态机 + AI + 结算
│   └── Views/
│       ├── CardView.swift         # 牌面/牌背
│       └── GameView.swift         # 牌桌 + 操作栏 + 设置
├── entitlements.plist             # TrollStore 伪签名权限
├── gen_project.py                 # 生成 .xcodeproj
├── build-ipa.sh                   # 一键编译脚本
└── .github/workflows/build.yml    # 云端自动编译
```

## Bundle ID
`com.zjh.game`（如需与已装 App 区分，改 `gen_project.py` 里的 PRODUCT_BUNDLE_IDENTIFIER 后重新编译）

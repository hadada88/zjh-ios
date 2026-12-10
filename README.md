# 炸金花 · 原生 iOS App（TrollStore / 巨魔）

原生 **Swift + SwiftUI** 实现的单机炸金花（三张牌）游戏，**不是网页套壳**。所有牌型判定、发牌、下注、比牌、AI 逻辑都在 App 本地运行，无需联网、无需服务端。

Android 版见 `/workspace/ZhaJinHuaAndroid`（Kotlin + Jetpack Compose）。

## 功能

- 原生炸金花玩法：发牌 → 暗注/明注 → 看牌/跟注/加注/弃牌/比牌 → 开牌结算
- 牌型判定：单张 / 对子 / 顺子 / 金花 / 同花顺 / 豹子
- 可配置规则：A23 算顺子、235 吃豹子、底注、机器人数量（1–4）、初始筹码
- 1 个真人 + 多个 AI 机器人对手，AI 根据牌力决策

## 安装（巨魔 / TrollStore）

1. 拿到 `ZhaJinHua.ipa`
2. 在已安装 TrollStore 的设备上，用「文件」App 打开 IPA → 分享 → TrollStore → Install
3. 桌面出现「炸金花」图标，直接打开（无需签名、无需越狱）

> 需设备已安装 TrollStore 2（支持 iOS 14.0–17.4.1 等，具体看设备）。

## 编译 IPA

IPA 必须在 **macOS + Xcode** 环境编译。仓库 `hadada88/zjh-ios` 的 GitHub Actions（`.github/workflows/build.yml`）在 macOS runner 编译、ldid 伪签名、产出 `ZhaJinHua-unsigned.ipa`，从 Actions 页面下载 artifact 即可。

本地 Mac 也可用 `build-ipa.sh` 一键编译（需 `brew install ldid`）。

## 目录结构

```
ZhaJinHuaApp/
├── ZhaJinHuaApp/
│   ├── ZhaJinHuaAppApp.swift      # App 入口
│   ├── Models/{Card,Deck,GameEngine}.swift
│   └── Views/{CardView,GameView}.swift
├── entitlements.plist             # TrollStore 伪签名权限
├── gen_project.py                 # 生成 .xcodeproj
├── build-ipa.sh                   # 本地一键编译
└── .github/workflows/build.yml    # 云端自动编译
```

Bundle ID: `com.zjh.game`

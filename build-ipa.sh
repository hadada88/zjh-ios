#!/bin/bash
# 一键编译炸金花 IPA（在 macOS + Xcode 环境运行）
# 产物：ZhaJinHua.ipa —— 未签名/伪签名，供 TrollStore（巨魔）安装
set -euo pipefail

cd "$(dirname "$0")"

echo "==> 1/5 生成 Xcode 工程"
python3 gen_project.py

echo "==> 2/5 清理旧产物"
rm -rf build Payload ZhaJinHua.ipa

echo "==> 3/5 编译 (Release, iphoneos, 不签名)"
xcodebuild \
  -project ZhaJinHuaApp.xcodeproj \
  -scheme ZhaJinHuaApp \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

APP="build/Build/Products/Release-iphoneos/ZhaJinHuaApp.app"
if [ ! -d "$APP" ]; then
  echo "编译失败：找不到 $APP" >&2
  exit 1
fi

echo "==> 4/5 伪签名 (ldid, TrollStore 需要)"
if command -v ldid >/dev/null 2>&1; then
  # 框架内二进制必须先签，否则 TrollStore 启动即崩
  if [ -d "$APP/Frameworks" ]; then
    find "$APP/Frameworks" -type f | while read -r f; do
      case "$f" in
        *.dylib|*.framework/*) ldid -S "$f" || true ;;
      esac
    done
  fi
  ldid -Sentitlements.plist "$APP/ZhaJinHuaApp"
  echo "ldid 签名完成"
else
  echo "错误：未安装 ldid，TrollStore 安装后可能闪退。请先 brew install ldid" >&2
  exit 1
fi

echo "==> 5/5 打包 IPA"
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry ZhaJinHua.ipa Payload
rm -rf Payload

echo ""
echo "✅ 完成：$(pwd)/ZhaJinHua.ipa"
ls -lh ZhaJinHua.ipa

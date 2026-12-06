#!/bin/bash
# 智云互联 · 新 UI 壳工程 一键构建脚本（需 macOS + Xcode）
# 用法：
#   chmod +x build.sh && ./build.sh
# 依赖：xcodegen（brew install xcodegen）
set -euo pipefail
cd "$(dirname "$0")"

echo "==> [1/4] 生成 Xcode 工程"
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 xcodegen，请先执行：brew install xcodegen" >&2
  exit 1
fi
xcodegen generate

echo "==> [2/4] 编译 Release-iphoneos"
xcodebuild \
  -project ZhiyunRedesign.xcodeproj \
  -scheme ZhiyunRedesign \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="build/Build/Products/Release-iphoneos/ZhiyunRedesign.app"
if [ ! -d "$APP" ]; then
  echo "编译产物未找到：$APP" >&2
  exit 1
fi

echo "==> [3/4] 打包 IPA（未签名，需自签/企业签/越狱直装）"
rm -rf Payload
mkdir -p Payload
cp -R "$APP" Payload/
zip -qr ZhiyunRedesign.ipa Payload
rm -rf Payload
echo "==> [4/4] 完成：$(pwd)/ZhiyunRedesign.ipa"

# 真机安装方式（任选其一）：
#   1) TrollStore / 越狱设备直接安装
#   2) AltStore / Sideloadly / 爱思助手 自签安装
#   3) 企业证书重签：codesign -s "你的证书" --entitlements entitlements.plist ZhiyunRedesign.app

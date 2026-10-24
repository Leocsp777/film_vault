#!/bin/bash
set -e

echo "=========================================="
echo "  🎞️ FilmVault macOS DMG 安装包打包工具"
echo "=========================================="

echo "1. 正在编译 macOS Release 版本应用..."
flutter build macos --release

APP_PATH="build/macos/Build/Products/Release/film_vault.app"
if [ ! -d "$APP_PATH" ]; then
  echo "❌ 未找到编译产物: $APP_PATH"
  exit 1
fi

TEMP_DIR="build/dmg_temp"
DMG_NAME="FilmVault-macOS.dmg"

echo "2. 正在准备 DMG 安装镜像目录..."
rm -rf "$TEMP_DIR" "$DMG_NAME"
mkdir -p "$TEMP_DIR"

# 拷贝 App 到临时打包目录
cp -R "$APP_PATH" "$TEMP_DIR/FilmVault.app"

# 创建指向 /Applications 的软链接（支持经典的拖拽安装）
ln -s /Applications "$TEMP_DIR/Applications"

echo "3. 正在生成 .dmg 磁盘映像..."
hdiutil create -volname "FilmVault" -srcfolder "$TEMP_DIR" -ov -format UDZO "$DMG_NAME"

# 清理临时目录
rm -rf "$TEMP_DIR"

echo "=========================================="
echo "🎉 打包成功！"
echo "📦 安装包位于项目根目录: $DMG_NAME"
echo "=========================================="

# 在访达中高亮显示生成的 DMG 文件
open -R "$DMG_NAME"

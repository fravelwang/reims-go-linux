#!/bin/sh
# 组装 Linux 发行包：二进制 + reims-ctl 驱动插件 + 说明 + 安装脚本 + 校验和
# 用法：./release.sh [版本号]
set -eu
cd "$(dirname "$0")"

VER=${1:-$(python3 -c "import json;print(json.load(open('src/frontend/package.json'))['version'])")-linux.1}
OUT=dist
STAGE="$OUT/reims-go-linux-$VER"

# package.sh 会清空 dist/，所以先跑它再建暂存目录
./package.sh >/dev/null

rm -rf "$STAGE" "$OUT/reims-go-linux-$VER.tar.gz"
mkdir -p "$STAGE"

# 1. 二进制
if [ ! -x src/build/bin/reims-go ]; then
  echo "先编译：cd src && wails build -tags webkit2_41" >&2
  exit 1
fi
install -m 0755 src/build/bin/reims-go "$STAGE/reims-go"
install -m 0644 src/build/appicon.png "$STAGE/reims-go.png"

# 2. 插件包（package.sh 已在上面跑过）
cp dist/community.reimsctl.linux-*.zip "$STAGE/"

# 3. 说明与安装脚本
cp README.md "$STAGE/"
cat > "$STAGE/install.sh" <<'INSTALL'
#!/bin/sh
# 安装 Reims-Go（Linux）+ reims-ctl 驱动插件
set -eu
cd "$(dirname "$0")"
BIN="${PREFIX:-$HOME/.local/bin}"
mkdir -p "$BIN"
install -m 0755 reims-go "$BIN/reims-go"
echo "已安装到 $BIN/reims-go"

# 桌面图标与启动器条目
ICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"
APP_DIR="$HOME/.local/share/applications"
mkdir -p "$ICON_DIR" "$APP_DIR"
install -m 0644 reims-go.png "$ICON_DIR/reims-go.png"
cat > "$APP_DIR/reims-go.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Reims-Go
Comment=macOS VM launcher (reims-vgpu)
Exec=$BIN/reims-go
Icon=reims-go
Terminal=false
Categories=System;Emulator;
StartupWMClass=Reims-go
DESKTOP
update-desktop-database "$APP_DIR" 2>/dev/null || true
echo "已写入 $APP_DIR/reims-go.desktop"

PLUGIN=$(ls community.reimsctl.linux-*.zip | head -1)
"$BIN/reims-go" plugin install "$PLUGIN"
"$BIN/reims-go" plugin enable --approve-high-risk community.reimsctl.linux
echo "插件已启用。运行 reims-go 打开界面（需在图形会话里）。"
INSTALL
chmod +x "$STAGE/install.sh"

# 4. 校验和
( cd "$STAGE" && find . -type f ! -name SHA256SUMS | sed 's|^\./||' | sort | \
  while read -r f; do printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"; done > SHA256SUMS )

tar -C "$OUT" -czf "$OUT/reims-go-linux-$VER.tar.gz" "reims-go-linux-$VER"
echo "已生成 $OUT/reims-go-linux-$VER.tar.gz"
( cd "$OUT" && sha256sum "reims-go-linux-$VER.tar.gz" | tee "reims-go-linux-$VER.tar.gz.sha256" )

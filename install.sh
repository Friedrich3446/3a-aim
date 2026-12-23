#!/usr/bin/env bash
# 3a-aim installer / updater for macOS & Linux
#
# 一行安装（永远取最新版）：
#   curl -fsSL https://Friedrich3446.github.io/3a-aim/install.sh | bash
#
# 另存后也可带参数：
#   bash install.sh --check
#   bash install.sh --uninstall
#   bash install.sh --target ~/.claude/skills

set -euo pipefail

REPO="Friedrich3446/3a-aim"
SKILL="3a-aim"
TARGET="$HOME/.dsh/skills"
MODE="install"
PAGES="https://Friedrich3446.github.io/3a-aim"

while [ $# -gt 0 ]; do
  case "$1" in
    --check) MODE="check"; shift ;;
    --uninstall) MODE="uninstall"; shift ;;
    --target) TARGET="${2:-}"; shift 2 ;;
    --repo) REPO="${2:-}"; shift 2 ;;
    -h|--help)
      echo "用法: install.sh [--check | --uninstall] [--target <skills目录>]"
      exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

DEST="$TARGET/$SKILL"
API="https://api.github.com/repos/$REPO/releases/latest"
REL="https://github.com/$REPO/releases/latest/download"

download() { # download <url> <outfile> [extra curl args...]
  url="$1"; out="$2"; shift 2
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$@" -o "$out" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$out" "$url"
  else
    echo "需要 curl 或 wget，请先安装。" >&2
    exit 1
  fi
}

installed_version() {
  if [ -f "$DEST/VERSION" ]; then tr -d ' \r\n' < "$DEST/VERSION"; fi
}

latest_version() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$PAGES/VERSION"
  else
    wget -qO- "$PAGES/VERSION"
  fi
}

if [ "$MODE" = "uninstall" ]; then
  rm -rf "$DEST"
  echo "已卸载：$DEST"
  exit 0
fi

LATEST="$(latest_version | tr -d ' \r\n')"

if [ "$MODE" = "check" ]; then
  INSTALLED="$(installed_version)"
  if [ -n "$INSTALLED" ]; then
    echo "已安装：$INSTALLED"
    echo "最新版本：$LATEST"
    if [ "$INSTALLED" = "$LATEST" ]; then echo "已是最新。"; else echo "有新版本——重新运行安装命令即可升级。"; fi
  else
    echo "尚未安装。最新版本：$LATEST"
  fi
  exit 0
fi

TMP="$(mktemp -d 2>/dev/null || mktemp -d -t 3a-aim)"
trap 'rm -rf "$TMP"' EXIT

echo "下载 3a-aim $LATEST ..."

# 优先走 api.github.com（部分网络下 github.com 访问不了）；没有 python3 就退回直链。
if command -v python3 >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
  curl -fsSL -H "Accept: application/vnd.github+json" -H "User-Agent: 3a-aim-installer" "$API" -o "$TMP/release.json"
  ZIP_URL="$(python3 - "$TMP/release.json" <<'PY'
import json, sys
r = json.load(open(sys.argv[1], encoding="utf-8"))
for a in r["assets"]:
    if a["name"] == "3a-aim.zip":
        print(a["url"]); break
PY
)"
  SUMS_URL="$(python3 - "$TMP/release.json" <<'PY'
import json, sys
r = json.load(open(sys.argv[1], encoding="utf-8"))
for a in r["assets"]:
    if a["name"] == "SHA256SUMS.txt":
        print(a["url"]); break
PY
)"
  if [ -z "$ZIP_URL" ]; then echo "latest release 里找不到 3a-aim.zip" >&2; exit 1; fi
  download "$ZIP_URL" "$TMP/3a-aim.zip" -H "Accept: application/octet-stream" -H "User-Agent: 3a-aim-installer"
  if [ -n "$SUMS_URL" ]; then
    download "$SUMS_URL" "$TMP/SHA256SUMS.txt" -H "Accept: application/octet-stream" -H "User-Agent: 3a-aim-installer" || true
  fi
else
  download "$REL/3a-aim.zip" "$TMP/3a-aim.zip"
  download "$REL/SHA256SUMS.txt" "$TMP/SHA256SUMS.txt" 2>/dev/null || true
fi

# 有校验文件就校验
if [ -f "$TMP/SHA256SUMS.txt" ]; then
  WANT="$(grep '3a-aim.zip' "$TMP/SHA256SUMS.txt" | awk '{print $1}' | head -n 1 || true)"
  GOT=""
  if command -v sha256sum >/dev/null 2>&1; then
    GOT="$(sha256sum "$TMP/3a-aim.zip" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    GOT="$(shasum -a 256 "$TMP/3a-aim.zip" | awk '{print $1}')"
  fi
  if [ -n "$WANT" ] && [ -n "$GOT" ]; then
    if [ "$WANT" != "$GOT" ]; then echo "SHA256 校验失败：期望 $WANT，实际 $GOT" >&2; exit 1; fi
    echo "SHA256 校验通过。"
  fi
fi

mkdir -p "$TMP/pkg"
if command -v unzip >/dev/null 2>&1; then
  unzip -q "$TMP/3a-aim.zip" -d "$TMP/pkg"
elif command -v python3 >/dev/null 2>&1; then
  python3 -m zipfile -e "$TMP/3a-aim.zip" "$TMP/pkg"
else
  echo "需要 unzip 或 python3 来解压。" >&2
  exit 1
fi

SRC="$TMP/pkg/$SKILL"
if [ ! -f "$SRC/SKILL.md" ]; then
  SKILLFILE="$(find "$TMP/pkg" -name SKILL.md -print -quit || true)"
  if [ -z "$SKILLFILE" ]; then echo "下载包里没有 SKILL.md" >&2; exit 1; fi
  SRC="$(dirname "$SKILLFILE")"
fi

mkdir -p "$TARGET"
rm -rf "$DEST"
cp -R "$SRC" "$DEST"
printf '%s' "$LATEST" > "$DEST/VERSION"

echo "已安装 3a-aim $LATEST → $DEST"
echo "开一个新会话，说一句「我想做一个……」，看它是不是只问你一个问题。"

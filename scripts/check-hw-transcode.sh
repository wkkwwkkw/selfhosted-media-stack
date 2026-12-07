#!/usr/bin/env bash
# check-hw-transcode.sh — 检查 Emby 容器是否真的能用上硬件转码
# 用法: bash scripts/check-hw-transcode.sh [容器名]
set -uo pipefail

C=${1:-emby}
ok=0
bad=0

say_ok()  { echo "  [OK]   $*"; ok=$((ok+1)); }
say_bad() { echo "  [FAIL] $*"; bad=$((bad+1)); }
say_warn(){ echo "  [WARN] $*"; }

echo "== 1. 宿主机显卡设备 =="
if [ -e /dev/dri/renderD128 ]; then
  say_ok "renderD128 存在"
elif [ -e /dev/dri/card0 ]; then
  say_warn "只有 card0，没有 renderD128 —— 多半缺内核驱动，硬解会掉回软解"
else
  say_bad "/dev/dri 不存在，宿主机没有可用核显"
fi
ls -l /dev/dri 2>/dev/null || echo "  (无 /dev/dri)"

echo
echo "== 2. 需要的组 =="
VGID=$(getent group video  | cut -d: -f3)
RGID=$(getent group render | cut -d: -f3)
echo "  video GID=${VGID:-<无>}  render GID=${RGID:-<无>}"
echo "  建议 GIDLIST=${VGID:-44},${RGID:-109}"

echo
echo "== 3. 容器是否在运行 =="
if ! docker ps --format '{{.Names}}' | grep -qx "$C"; then
  say_bad "容器 $C 没在跑"
  echo
  echo "结论：先 docker compose up -d"
  exit 1
fi
say_ok "容器 $C 运行中"

echo
echo "== 4. 容器内能看到设备吗 =="
if docker exec "$C" test -e /dev/dri/renderD128 2>/dev/null; then
  say_ok "容器内可见 renderD128"
else
  say_bad "容器内看不到 renderD128 —— 检查 compose 里的 devices: /dev/dri:/dev/dri"
fi

echo
echo "== 5. 容器用户能否读设备 =="
if docker exec "$C" sh -c 'head -c 1 /dev/dri/renderD128 >/dev/null 2>&1'; then
  say_ok "容器用户可读 renderD128（权限没问题）"
else
  say_bad "容器用户读不了设备 —— 把 video/render 的 GID 加进 GIDLIST"
fi

echo
echo "== 6. 驱动 =="
if command -v vainfo >/dev/null 2>&1; then
  vainfo 2>/dev/null | grep -qi 'iHD\|i965\|vaapi' && say_ok "vainfo 列出了 VAAPI 配置" || say_warn "vainfo 没输出 VAAPI 配置"
else
  say_warn "宿主机没装 vainfo（apt install vainfo 可查驱动状态）"
fi

echo
echo "== 7. ffmpeg 硬解实测 =="
FF=""
for p in /system/ffmpeg /usr/bin/ffmpeg /usr/local/bin/ffmpeg; do
  if docker exec "$C" test -x "$p" 2>/dev/null; then FF=$p; break; fi
done
if [ -z "$FF" ]; then
  say_warn "容器里没找到 ffmpeg，跳过实测（可以直接在 Emby 后台播放一部 4K 观察 CPU）"
else
  echo "  使用 $FF"
  docker exec "$C" "$FF" -hide_banner -hwaccels 2>/dev/null | head -8
  if docker exec "$C" "$FF" -hide_banner -hwaccels 2>/dev/null | grep -qi vaapi; then
    say_ok "ffmpeg 支持 vaapi"
  else
    say_warn "ffmpeg 列表里没有 vaapi"
  fi
fi

echo
echo "== 结论 =="
echo "  通过 $ok 项，失败 $bad 项"
if [ "$bad" -eq 0 ]; then
  echo "  硬件转码链路看起来是通的。实际效果：播放 4K 转码时看 CPU，占用 10~20% 就是硬解在干活。"
  exit 0
else
  echo "  有 $bad 项没通过，按上面提示逐条修。"
  exit 1
fi

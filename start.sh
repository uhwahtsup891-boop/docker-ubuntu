#!/bin/bash
# Start script: VNC + noVNC + memory guard. Lines tagged [guard] are diagnostics in the deploy logs.

# 1) Try to add compressed/disk swap as a buffer (best effort, may be refused by the platform)
(
  if [ "$(swapon --show --noheadings | wc -l)" = "0" ]; then
    if modprobe zram 2>/dev/null && [ -e /sys/block/zram0/disksize ]; then
      echo lz4 > /sys/block/zram0/comp_algorithm 2>/dev/null
      echo 1G > /sys/block/zram0/disksize && mkswap /dev/zram0 >/dev/null && swapon -p 100 /dev/zram0 \
        && echo "[guard] zram swap on" || echo "[guard] zram swap failed"
    elif fallocate -l 1G /swapfile 2>/dev/null && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile 2>/dev/null; then
      echo "[guard] file swap on"
    else
      echo "[guard] swap not available here"
    fi
  fi
) 2>&1

# 2) Memory guard: keep the whole container from hitting the limit
guard() {
  local last_log=0
  while sleep 4; do
    local used limit
    if [ -r /sys/fs/cgroup/memory.max ] && [[ "$(cat /sys/fs/cgroup/memory.max)" =~ ^[0-9]+$ ]]; then
      limit=$(cat /sys/fs/cgroup/memory.max)
      local cur inact
      cur=$(cat /sys/fs/cgroup/memory.current)
      inact=$(awk '/^inactive_file /{print $2}' /sys/fs/cgroup/memory.stat)
      used=$((cur - ${inact:-0}))
    else
      limit=$(awk '/MemTotal/{print $2*1024}' /proc/meminfo)
      used=$(awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{print (t-a)*1024}' /proc/meminfo)
    fi
    local pct=$((used * 100 / limit))
    # drop page cache early (harmless, cheap)
    if [ "$pct" -ge 55 ]; then sync; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null; fi
    # still high: kill Firefox content processes (tabs show "crashed", reload them) instead of letting the whole container die
    if [ "$pct" -ge 72 ]; then
      echo "[guard] memory ${pct}% - killing Firefox content processes"
      pkill -9 -f 'firefox.*-contentproc' 2>/dev/null
    fi
    local now; now=$(date +%s)
    if [ $((now - last_log)) -ge 60 ]; then
      last_log=$now
      echo "[guard] mem ${pct}% used=$((used/1048576))MB limit=$((limit/1048576))MB top: $(ps -eo rss,comm --sort=-rss | awk 'NR>1&&NR<=6{printf "%s=%dMB ",$2,$1/1024}')"
    fi
  done
}
echo "[guard] boot: $(grep -E "MemTotal|SwapTotal" /proc/meminfo | tr -s " " | tr "\n" " ") swapon: $(swapon --show --noheadings | tr "\n" ";")"
sysctl -w vm.swappiness=100 >/dev/null 2>&1
guard &

# 3) Clean stale X locks, start VNC on :1
vncserver -kill :1 >/dev/null 2>&1
rm -rf /tmp/.X1-lock /tmp/.X11-unix/X1 /tmp/.X11-unix/X1-lock
vncserver :1 -localhost no -SecurityTypes None -depth 16 -geometry 1024x768 --I-KNOW-THIS-IS-INSECURE

# 4) noVNC websocket proxy; heartbeat keeps idle sockets from being dropped by the proxy
cd /root
openssl req -new -subj "/C=JP" -x509 -days 365 -nodes -out self.pem -keyout self.pem 2>/dev/null
websockify -D --heartbeat=30 --web=/usr/share/novnc/ --cert=self.pem 6080 localhost:5901
exec tail -f /dev/null

#!/usr/bin/env bash
# Linux system health monitor. Exit 0 = healthy, 1 = at least one alert.
# Override thresholds with environment variables, e.g. CPU_MAX=90 ./system_health.sh
set -u
export LC_ALL=C

CPU_MAX="${CPU_MAX:-80}"
MEM_MAX="${MEM_MAX:-80}"
DISK_MAX="${DISK_MAX:-80}"
PROC_MAX="${PROC_MAX:-500}"
LOG_FILE="${LOG_FILE:-./system_health.log}"
alerts=0

log()   { printf '%s [%s] %s\n' "$(date '+%F %T')" "$1" "$2" | tee -a "$LOG_FILE"; }
check() { # name value threshold unit
    if (( $2 > $3 )); then
        log ALERT "$1 is $2$4 (threshold $3$4)"; alerts=$((alerts + 1))
    else
        log OK "$1 is $2$4"
    fi
}

cpu_times() { # prints: total idle
    awk '/^cpu /{ t=0; for (i=2; i<=9; i++) t+=$i; print t, $5+$6 }' /proc/stat
}
read -r t1 i1 <<< "$(cpu_times)"
sleep 1
read -r t2 i2 <<< "$(cpu_times)"
dt=$((t2 - t1))
check "CPU usage" "$(( dt > 0 ? 100 * (dt - (i2 - i1)) / dt : 0 ))" "$CPU_MAX" "%"

mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%d", (t-a)*100/t}' /proc/meminfo)
check "Memory usage" "$mem" "$MEM_MAX" "%"

while read -r pct mount; do
    check "Disk usage on $mount" "${pct%\%}" "$DISK_MAX" "%"
done < <(df -P -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null |
         awk 'NR>1 {m=$6; for (i=7; i<=NF; i++) m=m" "$i; print $5, m}')
# Containers have an overlay root, which is excluded above
if [ "$(df -P / | awk 'NR==2{print $1}')" = "overlay" ]; then
    check "Disk usage on /" "$(df -P / | awk 'NR==2{sub("%","",$5); print $5}')" "$DISK_MAX" "%"
fi

check "Running processes" "$(ps -e --no-headers | wc -l)" "$PROC_MAX" ""
check "Zombie processes" "$(ps -eo stat= | awk '/^Z/{n++} END{print n+0}')" "${ZOMBIE_MAX:-5}" ""

log INFO "Top 5 processes by CPU:"
ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6 | tee -a "$LOG_FILE"

(( alerts == 0 ))

#!/usr/bin/env bash
set -e

# Email to receive alerts
TO_EMAIL="you@example.com"

# Thresholds
CPU_MAX=85        # percent
MEM_MAX=85        # percent
DISK_MAX=90       # percent (root filesystem)
TEMP_MAX=75       # Celsius

ALERTS=()

# CPU usage approximation (fallback-friendly)
read_cpu() { awk '/^cpu / {print $2+$3+$4+$5+$6+$7+$8+$9, $5+$6}' /proc/stat; }
read -r t1 i1 < <(read_cpu)
sleep 5
read -r t2 i2 < <(read_cpu)
CPU_USAGE=$(( 100 * ((t2 - t1) - (i2 - i1)) / (t2 - t1) ))

# Memory usage %
MEM_USAGE=$(free | awk '/Mem:/ {printf "%.0f", $3/$2*100}')

# Disk usage % for /
DISK_USAGE=$(df -P / | awk 'NR==2 {gsub(/%/,"",$5); print $5}')

# Temperature (first value from sensors)
TEMP=$(sensors -u 2>/dev/null | awk '/temp[0-9]+_input/ {if ($2>m) m=$2} END {printf "%d", m}')
TEMP=${TEMP:-0}

[[ "$CPU_USAGE" -ge "$CPU_MAX" ]]  && ALERTS+=("CPU usage ${CPU_USAGE}%")
[[ "$MEM_USAGE" -ge "$MEM_MAX" ]]  && ALERTS+=("Memory usage ${MEM_USAGE}%")
[[ "$DISK_USAGE" -ge "$DISK_MAX" ]] && ALERTS+=("Disk / usage ${DISK_USAGE}%")
[[ "$TEMP" -ge "$TEMP_MAX" && "$TEMP" -ne 0 ]] && ALERTS+=("CPU temp ${TEMP}°C")

# Exit quietly if nothing is wrong
if [[ ${#ALERTS[@]} -eq 0 ]]; then
  exit 0
fi

{
  echo "server resource alert"
  echo
  echo "Triggers:"
  for a in "${ALERTS[@]}"; do
    echo " - $a"
  done
  echo
  echo "=== Uptime / Load ==="
  uptime
  echo
  echo "=== Memory ==="
  free -h
  echo
  echo "=== Disk (/) ==="
  df -h /
  echo
  echo "=== Sensors ==="
  sensors 2>/dev/null || echo "no sensor data"
} | /usr/bin/mail -s "server resource alert" "$TO_EMAIL"

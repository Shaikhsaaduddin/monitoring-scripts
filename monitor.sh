#!/usr/bin/env bash
# monitor.sh - Simple System Health Monitor for WSL
# Logs to $HOME/sys_health_monitor.log and prints alerts when thresholds exceeded.

LOGFILE="$HOME/sys_health_monitor.log"

# Thresholds (you can change these)
CPU_THRESHOLD=80.0   # percent
MEM_THRESHOLD=80.0   # percent
DISK_THRESHOLD=90    # percent (integer is fine here)

timestamp() { date '+%Y-%m-%d %H:%M:%S'; }

# Calculate CPU usage by reading /proc/stat twice and computing the delta
get_cpu_usage() {
  read -ra cpu1 < /proc/stat
  total1=0
  for v in "${cpu1[@]:1}"; do total1=$((total1 + v)); done
  idle1=$((cpu1[4] + cpu1[5]))     # idle + iowait
  sleep 0.5
  read -ra cpu2 < /proc/stat
  total2=0
  for v in "${cpu2[@]:1}"; do total2=$((total2 + v)); done
  idle2=$((cpu2[4] + cpu2[5]))
  diff_total=$((total2 - total1))
  diff_idle=$((idle2 - idle1))
  diff_non_idle=$((diff_total - diff_idle))
  if [ "$diff_total" -eq 0 ]; then
    echo "0.0"; return
  fi
  # Use awk for floating point
  awk "BEGIN {printf \"%.1f\", ($diff_non_idle/$diff_total)*100}"
}

# Memory used percent (from /proc/meminfo)
get_mem_usage_pct() {
  mem_total_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
  mem_avail_kb=$(awk '/MemAvailable/ {print $2}' /proc/meminfo)
  if [ -z "$mem_total_kb" ] || [ -z "$mem_avail_kb" ]; then
    echo "0.0"; return
  fi
  awk "BEGIN {printf \"%.1f\", (1 - $mem_avail_kb/$mem_total_kb)*100}"
}

# Disk usage percent for root
get_disk_usage_pct() {
  df --output=pcent / | tail -n1 | tr -dc '0-9'
}

# Show top processes (for debugging)
top_processes() {
  echo "Top processes by CPU:"
  ps -eo pid,cmd,%mem,%cpu --sort=-%cpu | head -n 6
  echo ""
  echo "Top processes by MEM:"
  ps -eo pid,cmd,%mem,%cpu --sort=-%mem | head -n 6
}

main() {
  ts=$(timestamp)
  cpu=$(get_cpu_usage)
  mem=$(get_mem_usage_pct)
  disk=$(get_disk_usage_pct)
  echo "[$ts] CPU: ${cpu}%  MEM: ${mem}%  DISK(/): ${disk}%" | tee -a "$LOGFILE"

  alert=0
  if awk "BEGIN {exit !($cpu > $CPU_THRESHOLD)}"; then
    echo "[$ts] ALERT: CPU usage ${cpu}% > ${CPU_THRESHOLD}%." | tee -a "$LOGFILE"
    alert=1
  fi
  if awk "BEGIN {exit !($mem > $MEM_THRESHOLD)}"; then
    echo "[$ts] ALERT: Memory usage ${mem}% > ${MEM_THRESHOLD}%." | tee -a "$LOGFILE"
    alert=1
  fi
  if [ "$disk" -ge "$DISK_THRESHOLD" ]; then
    echo "[$ts] ALERT: Disk usage ${disk}% >= ${DISK_THRESHOLD}%." | tee -a "$LOGFILE"
    alert=1
  fi

  if [ "$alert" -eq 1 ]; then
    echo "Processes snapshot:" | tee -a "$LOGFILE"
    top_processes | tee -a "$LOGFILE"
  fi
}

main "$@"

#!/usr/bin/env bash
# System Health Monitor - checks CPU, memory, disk and process count.
# Alerts go to the console and to a log file when a threshold is exceeded.
# Usage: ./system_health.sh            (run once)
#        INTERVAL=30 ./system_health.sh   (loop every 30s)
set -u

CPU_THRESHOLD=${CPU_THRESHOLD:-80}
MEM_THRESHOLD=${MEM_THRESHOLD:-80}
DISK_THRESHOLD=${DISK_THRESHOLD:-80}
PROC_THRESHOLD=${PROC_THRESHOLD:-300}
LOG_FILE=${LOG_FILE:-./system_health.log}
INTERVAL=${INTERVAL:-0}

log() { echo "$(date '+%F %T') $*" | tee -a "$LOG_FILE"; }

cpu_usage() {   # sample /proc/stat twice, 1s apart
  read -r _ u1 n1 s1 i1 w1 q1 sq1 _ < /proc/stat
  sleep 1
  read -r _ u2 n2 s2 i2 w2 q2 sq2 _ < /proc/stat
  local idle=$(( (i2 + w2) - (i1 + w1) ))
  local total=$(( (u2+n2+s2+i2+w2+q2+sq2) - (u1+n1+s1+i1+w1+q1+sq1) ))
  echo $(( total > 0 ? 100 * (total - idle) / total : 0 ))
}

mem_usage()  { free | awk '/^Mem:/ {printf "%d", $3*100/$2}'; }
proc_count() { ps -e --no-headers | wc -l; }

check() {  # name value threshold unit
  if [ "$2" -gt "$3" ]; then
    log "ALERT: $1 at $2$4 exceeds threshold ${3}$4"
    ALERTS=$((ALERTS+1))
  else
    log "OK:    $1 at $2$4 (threshold ${3}$4)"
  fi
}

run_once() {
  ALERTS=0
  check "CPU usage"    "$(cpu_usage)"  "$CPU_THRESHOLD"  "%"
  check "Memory usage" "$(mem_usage)"  "$MEM_THRESHOLD"  "%"

  # Monitor only Ubuntu root and Windows C: drive.
  while read -r use mount; do
    check "Disk usage on $mount" "${use%\%}" "$DISK_THRESHOLD" "%"
  done < <(df -P / /mnt/c | awk 'NR>1 {print $5, $6}')

  check "Running processes" "$(proc_count)" "$PROC_THRESHOLD" ""
  log "Summary: $ALERTS alert(s)"
  log "Top 3 CPU processes: $(ps -eo comm,%cpu --sort=-%cpu --no-headers | head -3 | tr '\n' ';')"
}

if [ "$INTERVAL" -gt 0 ]; then
  while true; do run_once; sleep "$INTERVAL"; done
else
  run_once
fi

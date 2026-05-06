#!/bin/bash
# =============================================================================
# 04_performance.sh
# Practice: CPU, memory, disk monitoring — what you'll troubleshoot daily
# Run: bash scripts/bash/04_performance.sh
# =============================================================================

echo "============================================"
echo "  PERFORMANCE MONITORING PRACTICE"
echo "============================================"

# ── CPU Usage ────────────────────────────────────────────────────────────
echo ""
echo "=== CPU ==="
echo "Load average (1min, 5min, 15min):"
uptime

echo ""
echo "Top 5 CPU-consuming processes:"
ps aux --sort=-%cpu | head -6 | awk '{printf "%-10s %-6s %-6s %s\n", $1, $2, $3, $11}'

# ── Memory Usage ──────────────────────────────────────────────────────────
echo ""
echo "=== MEMORY ==="
free -h

echo ""
echo "Top 5 memory-consuming processes:"
ps aux --sort=-%mem | head -6 | awk '{printf "%-10s %-6s %-6s %s\n", $1, $2, $4, $11}'

# ── Disk Usage ────────────────────────────────────────────────────────────
echo ""
echo "=== DISK ==="
df -h

echo ""
echo "Largest directories (top 10):"
du -sh /* 2>/dev/null | sort -rh | head -10

# ── Network ───────────────────────────────────────────────────────────────
echo ""
echo "=== NETWORK ==="
echo "Active connections:"
ss -s 2>/dev/null || netstat -s 2>/dev/null | head -20

echo ""
echo "Listening ports:"
ss -tlnp 2>/dev/null | head -20

# ── Function: Check if disk usage is critical ─────────────────────────────
check_disk() {
    echo ""
    echo "=== DISK HEALTH CHECK ==="
    THRESHOLD=80
    while IFS= read -r line; do
        USAGE=$(echo "$line" | awk '{print $5}' | tr -d '%')
        MOUNT=$(echo "$line" | awk '{print $6}')
        if [ -n "$USAGE" ] && [ "$USAGE" -ge "$THRESHOLD" ] 2>/dev/null; then
            echo "  WARNING: $MOUNT is at ${USAGE}% (threshold: ${THRESHOLD}%)"
        elif [ -n "$USAGE" ]; then
            echo "  OK: $MOUNT is at ${USAGE}%"
        fi
    done < <(df -h | grep -v Filesystem)
}

check_disk

# ── System info ───────────────────────────────────────────────────────────
echo ""
echo "=== SYSTEM INFO ==="
echo "Hostname:    $(hostname)"
echo "OS:          $(cat /etc/os-release | grep PRETTY_NAME | cut -d'"' -f2 2>/dev/null || uname -a)"
echo "Kernel:      $(uname -r)"
echo "Uptime:      $(uptime -p 2>/dev/null || uptime)"
echo "CPU cores:   $(nproc)"
echo "Total RAM:   $(free -h | grep Mem | awk '{print $2}')"

# ── Find zombie processes ─────────────────────────────────────────────────
echo ""
echo "=== ZOMBIE PROCESSES ==="
ZOMBIES=$(ps aux | awk '$8=="Z"' | wc -l)
if [ "$ZOMBIES" -gt 0 ]; then
    echo "  WARNING: Found $ZOMBIES zombie processes"
    ps aux | awk '$8=="Z"'
else
    echo "  OK: No zombie processes found"
fi

# ── Check for OOM kills in logs ───────────────────────────────────────────
echo ""
echo "=== OOM KILLER ACTIVITY ==="
if [ -f /var/log/syslog ]; then
    grep -c "Out of memory" /var/log/syslog 2>/dev/null && \
    echo "  Check /var/log/syslog for OOM events" || \
    echo "  No OOM events in syslog"
else
    echo "  syslog not available — in production: grep 'Out of memory' /var/log/syslog"
fi

echo ""
echo "============================================"
echo "  USEFUL COMMANDS:"
echo "  htop                    # Interactive process viewer"
echo "  iotop                   # Disk I/O by process"
echo "  nethogs                 # Network usage by process"
echo "  vmstat 1 5              # VM stats every 1 second, 5 times"
echo "  iostat -x 1 5           # I/O stats"
echo "  dstat                   # Combined stats"
echo "  strace -p PID           # Trace system calls of a process"
echo "  lsof -p PID             # Files opened by a process"
echo "  lsof -i :80             # What's using port 80"
echo "============================================"

#!/bin/bash
# =============================================================================
# 05_monitoring.sh
# Practice: Monitoring services, auto-restart, alerting
# This is the kind of script you'd write for a real job
# Run: bash scripts/bash/05_monitoring.sh
# =============================================================================

# ── Configuration ─────────────────────────────────────────────────────────
SERVICES=("nginx" "apache2" "mariadb" "cron" "ssh")
LOG_FILE="/data/logs/monitoring.log"
ALERT_EMAIL="admin@company.com"   # In real life, use: mail -s "Alert" $ALERT_EMAIL
DISK_THRESHOLD=80
MEM_THRESHOLD=90
CPU_THRESHOLD=95

mkdir -p /data/logs

# ── Logging function ──────────────────────────────────────────────────────
log() {
    local level=$1
    local message=$2
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" | tee -a "$LOG_FILE"
}

# ── Alert function ────────────────────────────────────────────────────────
alert() {
    local subject=$1
    local body=$2
    log "ALERT" "$subject: $body"
    # In production: echo "$body" | mail -s "$subject" "$ALERT_EMAIL"
    echo "  >>> ALERT WOULD BE SENT: $subject"
}

# ── Check and restart a service ───────────────────────────────────────────
check_service() {
    local service=$1
    if systemctl is-active --quiet "$service" 2>/dev/null; then
        log "INFO" "Service $service: RUNNING"
    else
        log "WARNING" "Service $service: DOWN — attempting restart"
        systemctl restart "$service" 2>/dev/null
        sleep 2
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            log "INFO" "Service $service: RESTARTED successfully"
            alert "Service Recovered" "$service was down but has been restarted"
        else
            log "ERROR" "Service $service: FAILED to restart"
            alert "Service CRITICAL" "$service is DOWN and could not be restarted"
        fi
    fi
}

# ── Check disk usage ──────────────────────────────────────────────────────
check_disk() {
    while IFS= read -r line; do
        usage=$(echo "$line" | awk '{print $5}' | tr -d '%')
        mount=$(echo "$line" | awk '{print $6}')
        if [ -n "$usage" ] && [ "$usage" -ge "$DISK_THRESHOLD" ] 2>/dev/null; then
            log "WARNING" "Disk usage on $mount: ${usage}% (threshold: ${DISK_THRESHOLD}%)"
            alert "High Disk Usage" "Disk on $mount is at ${usage}%"
        fi
    done < <(df -h | grep -v Filesystem | grep -v tmpfs)
}

# ── Check memory usage ────────────────────────────────────────────────────
check_memory() {
    local mem_usage
    mem_usage=$(free | grep Mem | awk '{printf "%.0f", $3/$2 * 100}')
    if [ "$mem_usage" -ge "$MEM_THRESHOLD" ]; then
        log "WARNING" "Memory usage: ${mem_usage}% (threshold: ${MEM_THRESHOLD}%)"
        alert "High Memory Usage" "Memory is at ${mem_usage}%"
        # Show top memory consumers
        log "INFO" "Top memory consumers:"
        ps aux --sort=-%mem | head -5 | awk '{print $1, $2, $4, $11}' >> "$LOG_FILE"
    else
        log "INFO" "Memory usage: ${mem_usage}% — OK"
    fi
}

# ── Check CPU usage ───────────────────────────────────────────────────────
check_cpu() {
    local cpu_idle
    cpu_idle=$(top -bn1 | grep "Cpu(s)" | awk '{print $8}' | tr -d '%id,' 2>/dev/null || echo "0")
    local cpu_usage
    cpu_usage=$(echo "100 - $cpu_idle" | bc 2>/dev/null || echo "unknown")
    log "INFO" "CPU usage: ${cpu_usage}%"
}

# ── Check if a port is open ───────────────────────────────────────────────
check_port() {
    local host=$1
    local port=$2
    local service_name=$3
    if timeout 3 bash -c "cat /dev/null > /dev/tcp/$host/$port" 2>/dev/null; then
        log "INFO" "Port check $service_name ($host:$port): OPEN"
    else
        log "WARNING" "Port check $service_name ($host:$port): CLOSED or UNREACHABLE"
        alert "Port Down" "$service_name on $host:$port is not responding"
    fi
}

# ── Main monitoring loop ──────────────────────────────────────────────────
echo "============================================"
echo "  SERVICE MONITORING"
echo "============================================"

log "INFO" "=== Monitoring run started ==="

# Handle argument for running specific checks
case "${1:-all}" in
    disk)
        check_disk
        ;;
    memory)
        check_memory
        ;;
    services)
        for service in "${SERVICES[@]}"; do
            check_service "$service"
        done
        ;;
    ports)
        check_port "mariadb"    3306 "MariaDB"
        check_port "postgresql" 5432 "PostgreSQL"
        check_port "nginx"      80   "Nginx"
        ;;
    all|*)
        # Run all checks
        echo ""
        echo "--- Service Status ---"
        for service in "${SERVICES[@]}"; do
            check_service "$service"
        done

        echo ""
        echo "--- Disk Check ---"
        check_disk

        echo ""
        echo "--- Memory Check ---"
        check_memory

        echo ""
        echo "--- CPU Check ---"
        check_cpu

        echo ""
        echo "--- Port Checks ---"
        check_port "mariadb"    3306 "MariaDB"
        check_port "postgresql" 5432 "PostgreSQL"
        check_port "nginx"      80   "Nginx"
        ;;
esac

log "INFO" "=== Monitoring run complete ==="

echo ""
echo "Log file: $LOG_FILE"
echo "Last 10 entries:"
tail -10 "$LOG_FILE" 2>/dev/null

echo ""
echo "============================================"
echo "  TO RUN SPECIFIC CHECKS:"
echo "  bash 05_monitoring.sh disk"
echo "  bash 05_monitoring.sh memory"
echo "  bash 05_monitoring.sh services"
echo "  bash 05_monitoring.sh ports"
echo "============================================"

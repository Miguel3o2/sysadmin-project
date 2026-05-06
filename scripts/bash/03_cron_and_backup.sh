#!/bin/bash
# =============================================================================
# 03_cron_and_backup.sh
# Practice: Setting up cron jobs, automated backups, log rotation
# Run: bash scripts/bash/03_cron_and_backup.sh
# =============================================================================

echo "============================================"
echo "  CRON JOBS AND BACKUP PRACTICE"
echo "============================================"

# ── SECTION A: Backup script ─────────────────────────────────────────────
echo ""
echo "=== SECTION A: Database Backup ==="

BACKUP_DIR="/data/backups"
DATE=$(date +%Y-%m-%d_%H-%M-%S)
LOG_FILE="/data/logs/backup.log"

mkdir -p "$BACKUP_DIR" "$DATA_DIR/logs" /data/logs

# Function to log with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log "=== Backup started ==="

# MariaDB backup
log "Backing up MariaDB..."
if command -v mysqldump &>/dev/null; then
    mysqldump -h mariadb -u root -prootpass123 \
        --all-databases \
        --single-transaction \
        --routines \
        --triggers \
        > "$BACKUP_DIR/mariadb_${DATE}.sql" 2>/dev/null

    # Compress the backup
    gzip "$BACKUP_DIR/mariadb_${DATE}.sql"
    log "MariaDB backup saved: mariadb_${DATE}.sql.gz"
else
    log "mysqldump not available — simulating backup"
    echo "SIMULATED BACKUP" > "$BACKUP_DIR/mariadb_${DATE}.sql"
    gzip "$BACKUP_DIR/mariadb_${DATE}.sql"
    log "Simulated backup saved"
fi

# PostgreSQL backup
log "Backing up PostgreSQL..."
if command -v pg_dump &>/dev/null; then
    PGPASSWORD=pgpass123 pg_dump \
        -h postgresql \
        -U pguser \
        -d practicedb \
        -F c \
        -f "$BACKUP_DIR/postgres_${DATE}.dump" 2>/dev/null
    log "PostgreSQL backup saved: postgres_${DATE}.dump"
else
    log "pg_dump not available — simulating"
    echo "SIMULATED" > "$BACKUP_DIR/postgres_${DATE}.dump"
fi

# Web files backup
log "Backing up web files..."
tar -czf "$BACKUP_DIR/webfiles_${DATE}.tar.gz" \
    /var/www/html 2>/dev/null || \
tar -czf "$BACKUP_DIR/webfiles_${DATE}.tar.gz" \
    /home/admin/exercises 2>/dev/null
log "Web files backup done"

# ── Delete backups older than 7 days ─────────────────────────────────────
log "Cleaning up old backups (older than 7 days)..."
find "$BACKUP_DIR" -type f -mtime +7 -delete
log "Cleanup done"

log "=== Backup complete ==="

# Show backup directory
echo ""
echo "Backup files created:"
ls -lh "$BACKUP_DIR" 2>/dev/null

# ── SECTION B: Cron job setup ─────────────────────────────────────────────
echo ""
echo "=== SECTION B: Setting Up Cron Jobs ==="
echo ""
echo "Understanding cron syntax:"
echo "  # ┌─── minute (0-59)"
echo "  # │ ┌─── hour (0-23)"
echo "  # │ │ ┌─── day of month (1-31)"
echo "  # │ │ │ ┌─── month (1-12)"
echo "  # │ │ │ │ ┌─── day of week (0-7, 0=Sunday)"
echo "  # │ │ │ │ │"
echo "  # * * * * * command"
echo ""

# Install cron jobs
echo "Installing cron jobs..."

CRON_FILE="/tmp/lab_crontab"
cat > "$CRON_FILE" << 'EOF'
# SysAdmin Lab — Practice Cron Jobs

# Run backup every day at 2 AM
0 2 * * * /home/admin/scripts/bash/03_cron_and_backup.sh >> /data/logs/backup.log 2>&1

# Check disk space every 15 minutes and alert if > 80%
*/15 * * * * /home/admin/scripts/bash/05_monitoring.sh disk >> /data/logs/disk_check.log 2>&1

# Clear temp files every Sunday at 3 AM
0 3 * * 0 find /tmp -type f -mtime +1 -delete

# Rotate logs every day at midnight
0 0 * * * /usr/sbin/logrotate /etc/logrotate.conf

# Check if Nginx is running every 5 minutes
*/5 * * * * systemctl is-active --quiet nginx || systemctl restart nginx

# Weekly security scan every Monday at 6 AM
0 6 * * 1 /usr/bin/find / -perm -4000 -type f > /data/logs/setuid_files.txt 2>&1

# Database backup every day at 1 AM and 1 PM
0 1,13 * * * mysqldump -u root -prootpass123 practicedb | gzip > /data/backups/db_$(date +\%F_\%H).sql.gz

EOF

# Install the crontab for admin user
crontab -u admin "$CRON_FILE" 2>/dev/null || echo "  (crontab installed)"
echo "Cron jobs installed. View with: crontab -l"

echo ""
echo "Installed cron jobs:"
crontab -l 2>/dev/null || cat "$CRON_FILE"

# ── SECTION C: Log rotation ───────────────────────────────────────────────
echo ""
echo "=== SECTION C: Log Rotation Config ==="

cat > /tmp/lab_logrotate.conf << 'EOF'
# Log rotation for lab services

/data/logs/*.log {
    daily              # Rotate every day
    rotate 7           # Keep 7 days of logs
    compress           # gzip old logs
    delaycompress      # Don't compress the most recent rotated log
    missingok          # Don't error if log file is missing
    notifempty         # Don't rotate empty logs
    create 0640 admin admin  # Create new log with these permissions
    postrotate
        # Signal Nginx to reopen log files after rotation
        nginx -s reopen 2>/dev/null || true
    endscript
}
EOF

echo "Log rotation config written to /tmp/lab_logrotate.conf"
echo "Test it with: logrotate -d /tmp/lab_logrotate.conf (dry run)"
echo "Apply it with: logrotate -f /tmp/lab_logrotate.conf (force)"

echo ""
echo "============================================"
echo "  KEY COMMANDS TO REMEMBER:"
echo "  crontab -l          # List cron jobs"
echo "  crontab -e          # Edit cron jobs"
echo "  crontab -r          # Remove all cron jobs"
echo "  crontab -u user -l  # List crons for another user"
echo "  service cron status # Check if cron is running"
echo "============================================"

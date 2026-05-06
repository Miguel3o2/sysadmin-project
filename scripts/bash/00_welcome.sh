#!/bin/bash
# =============================================================================
# 00_welcome.sh — Run this first after SSH-ing into lab-ubuntu
# =============================================================================

clear
cat << 'BANNER'
╔══════════════════════════════════════════════════════════════╗
║           SYSADMIN INTERVIEW PRACTICE LAB                    ║
║           Ubuntu 22.04 LTS — Practice Server                 ║
╚══════════════════════════════════════════════════════════════╝
BANNER

echo ""
echo "SYSTEM INFO:"
echo "  Hostname : $(hostname)"
echo "  Kernel   : $(uname -r)"
echo "  Uptime   : $(uptime -p)"
echo "  CPU      : $(nproc) cores"
echo "  Memory   : $(free -h | grep Mem | awk '{print $2}') total"
echo "  Disk     : $(df -h / | tail -1 | awk '{print $4}') free on /"
echo ""
echo "AVAILABLE SERVICES (from your host machine):"
echo "  SSH         → ssh admin@localhost -p 2222"
echo "  Nginx       → http://localhost:8081"
echo "  Apache+PHP  → http://localhost:8082"
echo "  phpMyAdmin  → http://localhost:8083"
echo "  Jenkins     → http://localhost:8084"
echo "  Grafana     → http://localhost:8085  (admin/admin)"
echo "  Prometheus  → http://localhost:9090"
echo "  Portainer   → http://localhost:9000"
echo "  Kafka UI    → http://localhost:8080"
echo ""
echo "PRACTICE SCRIPTS (in ~/scripts/):"
echo "  01_user_management.sh  → Users, groups, permissions"
echo "  02_firewall.sh         → iptables, ufw, port forwarding"
echo "  03_cron_and_backup.sh  → Cron jobs, backups"
echo "  04_performance.sh      → CPU, memory, disk monitoring"
echo "  05_monitoring.sh       → Service health checks"
echo ""
echo "DATABASE CREDENTIALS:"
echo "  MariaDB    → root / rootpass123    (port 3306)"
echo "  PostgreSQL → pguser / pgpass123    (port 5432)"
echo ""
echo "EXERCISE GUIDE:"
echo "  cat ~/exercises/EXERCISE_GUIDE.md | less"
echo ""
echo "START HERE → bash ~/scripts/bash/01_user_management.sh"
echo ""

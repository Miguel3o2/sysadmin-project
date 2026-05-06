# SysAdmin Lab — Exercise Guide
# Complete this guide top to bottom before your interview
# SSH into the lab: ssh admin@localhost -p 2222   password: lab123

---

## HOW TO START THE LAB

```bash
# Start everything
docker compose up -d

# Check all containers are running
docker compose ps

# SSH into the main practice server
ssh admin@localhost -p 2222
# Password: lab123

# Once inside, run the welcome script
bash ~/scripts/bash/00_welcome.sh
```

---

## MODULE 1 — Linux Fundamentals

### Exercise 1.1 — File System Navigation
```bash
# Find all files larger than 10MB
find / -type f -size +10M 2>/dev/null

# Find all files modified in the last 24 hours
find /var/log -type f -mtime -1

# Find and delete all .tmp files older than 7 days
find /tmp -name "*.tmp" -mtime +7 -delete

# Count lines in all log files
find /var/log -name "*.log" -exec wc -l {} \;
```

### Exercise 1.2 — Process Management
```bash
# See everything running
ps aux

# Kill a process by name
pkill nginx

# Kill by PID
kill -9 $(pgrep nginx)

# Run a process in background
sleep 100 &

# Bring it to foreground
fg

# Check what's using port 80
lsof -i :80
ss -tlnp | grep :80
```

### Exercise 1.3 — Text Processing (used constantly in logs)
```bash
# Extract IPs from access log
awk '{print $1}' /var/log/nginx/access.log | sort | uniq -c | sort -rn

# Find ERROR lines in logs
grep -i "error" /var/log/syslog | tail -20

# Show lines between two patterns
sed -n '/START/,/END/p' /var/log/some.log

# Count HTTP status codes
awk '{print $9}' /var/log/nginx/access.log | sort | uniq -c

# Extract failed SSH logins
grep "Failed password" /var/log/auth.log | awk '{print $11}' | sort | uniq -c | sort -rn
```

---

## MODULE 2 — Web Servers

### Exercise 2.1 — Nginx
```bash
# Open browser: http://localhost:8081

# Inside the nginx container:
docker exec -it lab-nginx sh

# Test config
nginx -t

# View virtual hosts
cat /etc/nginx/conf.d/default.conf

# Reload without downtime
nginx -s reload

# Tail access logs
tail -f /var/log/nginx/access.log

# Block an IP in Nginx
# Add to server block:
# deny 192.168.100.50;
```

**Interview Task:** Configure Nginx as a reverse proxy  
Open `nginx/conf.d/default.conf` and add a server block that proxies `/api/` requests to Apache.

### Exercise 2.2 — Apache
```bash
# Open browser: http://localhost:8082

# Inside Apache container:
docker exec -it lab-apache bash

# Enable mod_rewrite
a2enmod rewrite
service apache2 restart

# Create a virtual host
cat > /etc/apache2/sites-available/mysite.conf << 'EOF'
<VirtualHost *:80>
    ServerName mysite.local
    DocumentRoot /var/www/mysite
    ErrorLog ${APACHE_LOG_DIR}/mysite_error.log
    CustomLog ${APACHE_LOG_DIR}/mysite_access.log combined
    <Directory /var/www/mysite>
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
EOF

mkdir -p /var/www/mysite
echo "<?php echo 'mysite works!'; ?>" > /var/www/mysite/index.php
a2ensite mysite.conf
service apache2 reload
```

---

## MODULE 3 — Databases

### Exercise 3.1 — MariaDB
```bash
# Connect from your machine
mysql -h 127.0.0.1 -P 3306 -u root -prootpass123

# Or open phpMyAdmin: http://localhost:8083

# Inside mysql:
SHOW DATABASES;
USE practicedb;
SHOW TABLES;
SELECT * FROM employees;
SHOW STATUS LIKE 'Threads_connected';
SHOW PROCESSLIST;

# Create a backup
mysqldump -h 127.0.0.1 -P 3306 -u root -prootpass123 practicedb > backup.sql

# Restore a backup
mysql -h 127.0.0.1 -P 3306 -u root -prootpass123 practicedb < backup.sql

# Check slow queries
SHOW VARIABLES LIKE 'slow_query_log';
SET GLOBAL slow_query_log = 'ON';
SET GLOBAL long_query_time = 2;
```

**Interview Task:** The database is refusing remote connections. How do you fix it?
```bash
# Check bind address
grep bind-address /etc/mysql/mariadb.conf.d/50-server.cnf

# Fix: change 127.0.0.1 to 0.0.0.0
# Then: service mariadb restart

# Grant remote access to user
GRANT ALL ON practicedb.* TO 'dbuser'@'%' IDENTIFIED BY 'dbpass123';
FLUSH PRIVILEGES;
```

### Exercise 3.2 — PostgreSQL
```bash
# Connect
psql -h 127.0.0.1 -p 5432 -U pguser -d practicedb

# Inside psql:
\l          -- list databases
\dt         -- list tables
\d alerts   -- describe a table
SELECT * FROM monitoring.alerts;

# Check connections
SELECT count(*) FROM pg_stat_activity;

# Vacuum (maintenance)
VACUUM ANALYZE;

# Backup
PGPASSWORD=pgpass123 pg_dump -h 127.0.0.1 -U pguser practicedb > pg_backup.sql
```

---

## MODULE 4 — Firewall Practice

```bash
# SSH into lab-ubuntu first
ssh admin@localhost -p 2222

# Run the firewall script
sudo bash ~/scripts/bash/02_firewall.sh

# Practice these manually:

# View current rules
sudo iptables -L -n --line-numbers

# Allow a port
sudo iptables -A INPUT -p tcp --dport 8080 -j ACCEPT

# Block an IP
sudo iptables -A INPUT -s 10.0.0.99 -j DROP

# Insert a rule at position 1 (higher priority)
sudo iptables -I INPUT 1 -p tcp --dport 22 -j ACCEPT

# Delete a rule by line number
sudo iptables -D INPUT 3

# Flush all rules (careful!)
sudo iptables -F

# Port forwarding
sudo iptables -t nat -A PREROUTING -p tcp --dport 8080 -j REDIRECT --to-port 80

# Save rules
sudo iptables-save > /etc/iptables/rules.v4

# Using ufw (easier)
sudo ufw status verbose
sudo ufw allow 80/tcp
sudo ufw deny from 10.0.0.99
sudo ufw delete allow 80/tcp
```

---

## MODULE 5 — Cron Jobs

```bash
# SSH into lab-ubuntu
ssh admin@localhost -p 2222

# Edit your cron jobs
crontab -e

# Add these practice jobs:

# Run monitoring every 5 minutes
*/5 * * * * bash /home/admin/scripts/bash/05_monitoring.sh >> /data/logs/monitor.log 2>&1

# Backup databases at 2 AM
0 2 * * * bash /home/admin/scripts/bash/03_cron_and_backup.sh >> /data/logs/backup.log 2>&1

# Clear temp files on Sunday at 3 AM
0 3 * * 0 find /tmp -mtime +1 -delete

# List your cron jobs
crontab -l

# Watch cron execute (in real time)
tail -f /var/log/syslog | grep CRON

# Run cron job manually to test it
bash /home/admin/scripts/bash/05_monitoring.sh
```

---

## MODULE 6 — Shell Scripting Challenges

These are interview-level tasks. Write the script yourself first, then check the answer.

### Challenge 1: Nginx auto-restart
Write a script that checks if Nginx is running and restarts it if not.
```bash
# Answer:
cat > /home/admin/scripts/bash/check_nginx.sh << 'EOF'
#!/bin/bash
if ! systemctl is-active --quiet nginx 2>/dev/null; then
    echo "$(date): Nginx down, restarting..." >> /var/log/nginx_restart.log
    systemctl restart nginx
fi
EOF
chmod +x /home/admin/scripts/bash/check_nginx.sh
# Add to cron: */5 * * * * bash /home/admin/scripts/bash/check_nginx.sh
```

### Challenge 2: Disk alert
Write a script that emails you when any disk partition goes above 80%.
```bash
cat > /home/admin/scripts/bash/disk_alert.sh << 'EOF'
#!/bin/bash
THRESHOLD=80
df -h | grep -vE '^Filesystem|tmpfs' | while read line; do
    usage=$(echo "$line" | awk '{print $5}' | tr -d '%')
    mount=$(echo "$line" | awk '{print $6}')
    if [ "$usage" -ge "$THRESHOLD" ]; then
        echo "ALERT: $mount is at ${usage}%" | mail -s "Disk Alert" admin@company.com
    fi
done
EOF
```

### Challenge 3: Find and kill memory hogs
```bash
cat > /home/admin/scripts/bash/kill_hogs.sh << 'EOF'
#!/bin/bash
THRESHOLD=90  # kill processes using more than 90% memory
ps aux | awk '$4 > '"$THRESHOLD"' {print $2, $4, $11}' | while read pid mem cmd; do
    echo "Killing $cmd (PID $pid) using $mem% memory"
    kill -9 "$pid"
done
EOF
```

### Challenge 4: User audit
```bash
cat > /home/admin/scripts/bash/user_audit.sh << 'EOF'
#!/bin/bash
echo "=== Users with login shells ==="
grep -v nologin /etc/passwd | grep -v false

echo ""
echo "=== Users with sudo access ==="
grep -v '^#' /etc/sudoers | grep -v '^$'
getent group sudo

echo ""
echo "=== Last 10 logins ==="
last | head -10

echo ""
echo "=== Failed login attempts ==="
grep "Failed password" /var/log/auth.log 2>/dev/null | tail -10
EOF
```

---

## MODULE 7 — Docker Practice

```bash
# List all containers
docker ps -a

# See resource usage
docker stats

# Exec into a container
docker exec -it lab-nginx sh
docker exec -it lab-mariadb bash

# View logs
docker logs lab-nginx --tail 50
docker logs lab-nginx -f    # follow

# Inspect a container
docker inspect lab-nginx

# Copy file from container
docker cp lab-nginx:/etc/nginx/nginx.conf ./nginx_backup.conf

# Build and run custom image
docker build -t myapp:v1 ./docker/
docker run -d -p 9999:80 --name test myapp:v1

# Networking
docker network ls
docker network inspect sysadmin-lab_lab-net

# Volumes
docker volume ls
docker volume inspect sysadmin-lab_mariadb-data
```

---

## MODULE 8 — Git Practice

```bash
cd ~/git-practice

# Initialize a repo
git init
git config user.name "Your Name"
git config user.email "you@company.com"

# Create some files and commit
echo "# SysAdmin Scripts" > README.md
git add README.md
git commit -m "Initial commit"

# Branching workflow
git checkout -b feature/add-monitoring
echo "monitoring stuff" > monitoring.sh
git add monitoring.sh
git commit -m "Add monitoring script"
git checkout main
git merge feature/add-monitoring

# See history
git log --oneline --graph

# Useful in real life
git log --author="Your Name" --since="1 week ago"
git diff HEAD~1 HEAD
git blame monitoring.sh

# Undo mistakes
git revert HEAD        # undo last commit (safe)
git reset --hard HEAD  # undo all uncommitted changes (destructive)
```

---

## MODULE 9 — Monitoring (Grafana + Prometheus)

```
1. Open Prometheus:  http://localhost:9090
   - Go to Status > Targets — verify node-exporter is UP
   - Try queries:
     node_cpu_seconds_total
     node_memory_MemAvailable_bytes
     rate(node_cpu_seconds_total{mode="idle"}[5m])

2. Open Grafana:  http://localhost:8085
   - Login: admin / admin
   - Add data source: Prometheus → http://prometheus:9090
   - Import dashboard ID: 1860 (Node Exporter Full)
   - You now have a full server monitoring dashboard
```

---

## MODULE 10 — Ansible Practice

```bash
# From inside lab-ubuntu (or your machine if Ansible is installed):
cd ~/ansible

# Test connectivity to all hosts
ansible all -i inventory/hosts -m ping

# Run ad-hoc commands
ansible webservers -i inventory/hosts -m shell -a "df -h"
ansible databases  -i inventory/hosts -m shell -a "uptime"

# Run the web server setup playbook
ansible-playbook -i inventory/hosts playbooks/setup_webserver.yml

# Run security hardening
ansible-playbook -i inventory/hosts playbooks/security_hardening.yml

# Dry run (check mode)
ansible-playbook -i inventory/hosts playbooks/setup_webserver.yml --check

# Run with verbose output
ansible-playbook -i inventory/hosts playbooks/setup_webserver.yml -v
```

---

## INTERVIEW SIMULATION

Run through these questions out loud, then verify your answer works in the lab:

1. **"How do you find what's using the most memory right now?"**
   ```bash
   ps aux --sort=-%mem | head -10
   ```

2. **"Nginx is returning 502. What do you check first?"**
   ```bash
   systemctl status nginx
   tail -f /var/log/nginx/error.log
   # Check if backend (Apache) is running:
   systemctl status apache2
   curl -v http://apache:80
   ```

3. **"The server disk is full. How do you fix it without rebooting?"**
   ```bash
   df -h                          # find full partition
   du -sh /var/log/* | sort -rh   # find big directories
   find /var/log -name "*.gz" -mtime +30 -delete  # delete old logs
   truncate -s 0 /var/log/syslog  # clear current log
   journalctl --vacuum-size=100M  # clean systemd logs
   ```

4. **"How do you set up a cron job to back up MySQL every night at 2 AM?"**
   ```bash
   crontab -e
   # Add: 0 2 * * * mysqldump -u root -pPASS mydb | gzip > /backups/db_$(date +\%F).sql.gz
   ```

5. **"How do you block all traffic except SSH and HTTP?"**
   ```bash
   iptables -F
   iptables -P INPUT DROP
   iptables -P FORWARD DROP
   iptables -P OUTPUT ACCEPT
   iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
   iptables -A INPUT -p tcp --dport 22 -j ACCEPT
   iptables -A INPUT -p tcp --dport 80 -j ACCEPT
   iptables -A INPUT -lo -j ACCEPT
   ```

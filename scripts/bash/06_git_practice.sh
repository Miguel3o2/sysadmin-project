#!/bin/bash
# =============================================================================
# git_practice.sh — Sets up a realistic Git workflow to practice
# Run: bash scripts/bash/git_practice.sh
# =============================================================================

echo "============================================"
echo "  GIT PRACTICE LAB"
echo "============================================"

REPO_DIR="/home/admin/git-practice/sysadmin-scripts"
mkdir -p "$REPO_DIR"
cd "$REPO_DIR"

# Configure git (needed inside container)
git config --global user.name  "Umar Ahmad"
git config --global user.email "umarahmad32191@gmail.com"
git config --global init.defaultBranch main

# ── Initialize repo ───────────────────────────────────────────────────────
echo ""
echo "[1] Initializing repo..."
git init
echo "SysAdmin Scripts Repository" > README.md
echo "Scripts for managing lab servers" >> README.md
git add README.md
git commit -m "Initial commit: add README"

# ── Create files across multiple commits ─────────────────────────────────
echo ""
echo "[2] Creating realistic commit history..."

# Commit 1: add backup script
cat > backup.sh << 'EOF'
#!/bin/bash
mysqldump -u root -proot mydb > /backups/db_$(date +%F).sql
EOF
git add backup.sh
git commit -m "feat: add MySQL backup script"

# Commit 2: add nginx check
cat > check_nginx.sh << 'EOF'
#!/bin/bash
if ! systemctl is-active --quiet nginx; then
    systemctl restart nginx
    echo "$(date): restarted nginx" >> /var/log/nginx_restart.log
fi
EOF
git add check_nginx.sh
git commit -m "feat: add nginx health check script"

# Commit 3: add cron setup
cat > setup_crons.sh << 'EOF'
#!/bin/bash
(crontab -l 2>/dev/null; echo "0 2 * * * bash /opt/scripts/backup.sh") | crontab -
(crontab -l 2>/dev/null; echo "*/5 * * * * bash /opt/scripts/check_nginx.sh") | crontab -
echo "Cron jobs installed"
EOF
git add setup_crons.sh
git commit -m "feat: add cron job setup script"

# ── Branch workflow ───────────────────────────────────────────────────────
echo ""
echo "[3] Practicing branch workflow..."

# Create feature branch
git checkout -b feature/add-disk-monitoring
cat > disk_monitor.sh << 'EOF'
#!/bin/bash
THRESHOLD=80
df -h | grep -v Filesystem | while read line; do
    usage=$(echo $line | awk '{print $5}' | tr -d '%')
    mount=$(echo $line | awk '{print $6}')
    if [ "$usage" -ge "$THRESHOLD" ]; then
        echo "WARNING: $mount at ${usage}%"
    fi
done
EOF
git add disk_monitor.sh
git commit -m "feat: add disk usage monitoring script"

# Add another commit on the feature branch
echo "# monitors disk usage and alerts when over threshold" >> disk_monitor.sh
git add disk_monitor.sh
git commit -m "docs: add comment to disk monitor"

# Merge back to main
git checkout main
git merge feature/add-disk-monitoring --no-ff -m "merge: disk monitoring feature"

# ── Simulate a hotfix ─────────────────────────────────────────────────────
echo ""
echo "[4] Practicing hotfix workflow..."
git checkout -b hotfix/fix-backup-path
sed -i 's|/backups/|/data/backups/|g' backup.sh
git add backup.sh
git commit -m "fix: correct backup directory path"
git checkout main
git merge hotfix/fix-backup-path --no-ff -m "hotfix: fix backup path"
git branch -d hotfix/fix-backup-path

# ── Show the result ───────────────────────────────────────────────────────
echo ""
echo "[5] Repo summary:"
echo ""
echo "--- Commit History ---"
git log --oneline --graph --all

echo ""
echo "--- All branches ---"
git branch -a

echo ""
echo "--- Files in repo ---"
ls -la

echo ""
echo "============================================"
echo "  NOW PRACTICE THESE COMMANDS:"
echo ""
echo "  git log --oneline --graph"
echo "  git diff HEAD~2 HEAD"
echo "  git show HEAD"
echo "  git stash"
echo "  git stash pop"
echo "  git revert HEAD"
echo "  git blame backup.sh"
echo "  git log --author='Umar' --since='1 week ago'"
echo "============================================"

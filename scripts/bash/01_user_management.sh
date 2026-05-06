#!/bin/bash
# =============================================================================
# 01_user_management.sh
# Practice: Creating users, groups, permissions — exactly what you'll do daily
# Run: bash scripts/bash/01_user_management.sh
# =============================================================================

set -e   # Exit on any error

echo "============================================"
echo "  USER MANAGEMENT PRACTICE"
echo "============================================"

# ── 1. Create a new user ──────────────────────────────────────────────────
echo ""
echo "[1] Creating user 'webdev'..."
if id "webdev" &>/dev/null; then
    echo "  User webdev already exists — skipping"
else
    useradd -m -s /bin/bash -c "Web Developer" webdev
    echo "webdev:webdev123" | chpasswd
    echo "  Created user: webdev"
fi

# ── 2. Create groups and assign users ────────────────────────────────────
echo ""
echo "[2] Creating groups..."
groupadd -f developers
groupadd -f dbadmins
groupadd -f sysops

echo "  Adding webdev to developers group..."
usermod -aG developers webdev

echo "  Adding admin to sysops group..."
usermod -aG sysops admin 2>/dev/null || true

echo "  Groups created: developers, dbadmins, sysops"

# ── 3. Show current user info ─────────────────────────────────────────────
echo ""
echo "[3] User information:"
echo "--- /etc/passwd entries ---"
grep -E "webdev|admin|developer|dbadmin" /etc/passwd

echo ""
echo "--- Group memberships ---"
groups webdev
groups admin 2>/dev/null || echo "admin user not found in this session"

# ── 4. Set directory permissions ─────────────────────────────────────────
echo ""
echo "[4] Setting up directory permissions..."
mkdir -p /opt/apps/webapp
chown -R webdev:developers /opt/apps/webapp
chmod 775 /opt/apps/webapp
echo "  /opt/apps/webapp owned by webdev:developers with 775"

mkdir -p /data/db-backups
chmod 750 /data/db-backups
chown root:dbadmins /data/db-backups
echo "  /data/db-backups owned by root:dbadmins with 750 (group can read, others cannot)"

# ── 5. Lock and unlock a user ─────────────────────────────────────────────
echo ""
echo "[5] Locking and unlocking users..."
passwd -l webdev    # Lock
echo "  webdev locked (cannot login)"
passwd -u webdev    # Unlock
echo "  webdev unlocked"

# ── 6. Show who is logged in ─────────────────────────────────────────────
echo ""
echo "[6] Currently logged in users:"
who || echo "  (no active sessions)"
last | head -5

echo ""
echo "============================================"
echo "  PRACTICE TASKS:"
echo "  1. Delete user webdev:     userdel -r webdev"
echo "  2. Change password:        passwd webdev"
echo "  3. Set password expiry:    chage -M 90 webdev"
echo "  4. View all users:         cat /etc/passwd"
echo "  5. View sudoers:           cat /etc/sudoers"
echo "============================================"

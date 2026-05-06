#!/bin/bash
# =============================================================================
# 02_firewall.sh
# Practice: iptables, ufw, port forwarding, blocking IPs
# This script shows common firewall operations you'll need in the interview
# Run: sudo bash scripts/bash/02_firewall.sh
# =============================================================================

echo "============================================"
echo "  FIREWALL PRACTICE (iptables + ufw)"
echo "============================================"

# ── SECTION A: iptables ───────────────────────────────────────────────────
echo ""
echo "=== SECTION A: iptables ==="

# View current rules
echo ""
echo "[A1] Current iptables rules:"
iptables -L -n --line-numbers 2>/dev/null || echo "  (iptables not available — run inside lab-ubuntu container)"

# Allow SSH (critical — always do this FIRST before restricting anything)
echo ""
echo "[A2] Allowing SSH on port 22..."
iptables -A INPUT -p tcp --dport 22 -j ACCEPT 2>/dev/null || echo "  (skipped)"

# Allow established connections (stateful firewall)
echo "[A3] Allowing established/related connections..."
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || echo "  (skipped)"

# Allow HTTP and HTTPS
echo "[A4] Allowing HTTP (80) and HTTPS (443)..."
iptables -A INPUT -p tcp --dport 80  -j ACCEPT 2>/dev/null || echo "  (skipped)"
iptables -A INPUT -p tcp --dport 443 -j ACCEPT 2>/dev/null || echo "  (skipped)"

# Block a specific IP (bad actor simulation)
BLOCK_IP="192.168.100.50"
echo "[A5] Blocking IP $BLOCK_IP..."
iptables -A INPUT -s $BLOCK_IP -j DROP 2>/dev/null || echo "  (skipped)"
echo "  IP $BLOCK_IP is now blocked"

# Block a port range
echo "[A6] Blocking port range 6000-7000 (X11 forwarding — security best practice)..."
iptables -A INPUT -p tcp --dport 6000:7000 -j DROP 2>/dev/null || echo "  (skipped)"

# Port forwarding (NAT) — forward external 8080 to internal 80
echo "[A7] Port forwarding: 8080 → 80..."
iptables -t nat -A PREROUTING -p tcp --dport 8080 -j REDIRECT --to-port 80 2>/dev/null || echo "  (skipped)"

# Save rules so they survive reboot
echo "[A8] Saving iptables rules..."
if command -v iptables-save &>/dev/null; then
    iptables-save > /etc/iptables/rules.v4 2>/dev/null || \
    iptables-save > /tmp/iptables_rules.v4 && echo "  Saved to /tmp/iptables_rules.v4"
fi

echo ""
echo "[A9] Final iptables state:"
iptables -L -n --line-numbers 2>/dev/null | head -30

# ── SECTION B: ufw (easier interface over iptables) ──────────────────────
echo ""
echo "=== SECTION B: ufw (Uncomplicated Firewall) ==="
echo ""
echo "# These are the ufw commands — memorise all of these for the interview:"
echo ""
echo "  ufw enable                    # Enable firewall"
echo "  ufw disable                   # Disable firewall"
echo "  ufw status verbose            # Show all rules"
echo "  ufw allow 22/tcp              # Allow SSH"
echo "  ufw allow 80/tcp              # Allow HTTP"
echo "  ufw allow 443/tcp             # Allow HTTPS"
echo "  ufw allow from 10.0.0.0/8    # Allow entire subnet"
echo "  ufw deny 3306/tcp             # Block MySQL from outside"
echo "  ufw delete allow 80/tcp       # Remove a rule"
echo "  ufw reset                     # Reset all rules"
echo ""
echo "  # Block specific IP:"
echo "  ufw deny from 192.168.100.50 to any"
echo ""
echo "  # Allow specific IP to specific port:"
echo "  ufw allow from 10.0.0.5 to any port 22"

# ── SECTION C: Common security checks ────────────────────────────────────
echo ""
echo "=== SECTION C: Security Checks ==="
echo ""
echo "[C1] Open ports on this machine:"
ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null

echo ""
echo "[C2] Listening services:"
ss -ulnp 2>/dev/null | head -10

echo ""
echo "[C3] Failed login attempts (last 10):"
grep "Failed password" /var/log/auth.log 2>/dev/null | tail -10 || \
echo "  /var/log/auth.log not available in this environment"

echo ""
echo "============================================"
echo "  KEY CONCEPTS FOR INTERVIEW:"
echo "  - Always allow SSH before adding DROP rules"
echo "  - Use -I (insert) not -A (append) for priority rules"
echo "  - INPUT = incoming, OUTPUT = outgoing, FORWARD = routing"
echo "  - ACCEPT, DROP (silent), REJECT (sends error back)"
echo "  - Save rules: iptables-save > /etc/iptables/rules.v4"
echo "============================================"

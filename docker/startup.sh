#!/bin/bash
# startup.sh — starts all services inside the lab container

# Start SSH
service ssh start

# Start cron
service cron start

# Keep container running
echo "Lab server is ready. SSH in with: ssh admin@localhost -p 2222 (password: lab123)"
tail -f /dev/null

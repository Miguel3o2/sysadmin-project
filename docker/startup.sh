#!/bin/bash

service ssh start

service cron start

echo "Lab server is ready. SSH in with: ssh admin@localhost -p 2222 (password: lab123)"
tail -f /dev/null

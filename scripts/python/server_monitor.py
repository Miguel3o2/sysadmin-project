#!/usr/bin/env python3
"""
scripts/python/server_monitor.py
=================================
Python-based server monitoring tool.
Covers: psutil, database connections, HTTP checks, alerting.

Run: python3 scripts/python/server_monitor.py
"""

import os
import sys
import json
import time
import socket
import logging
import datetime
import subprocess
from typing import Optional

# Install: pip3 install psutil requests mysql-connector-python psycopg2-binary
try:
    import psutil
    HAS_PSUTIL = True
except ImportError:
    HAS_PSUTIL = False
    print("Note: pip3 install psutil for full functionality")

try:
    import requests
    HAS_REQUESTS = True
except ImportError:
    HAS_REQUESTS = False

# ── Logging setup ─────────────────────────────────────────────────────────
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler("/data/logs/python_monitor.log")
        if os.path.exists("/data/logs") else logging.NullHandler()
    ]
)
log = logging.getLogger("sysadmin.monitor")


# ── System metrics ────────────────────────────────────────────────────────
class SystemMonitor:
    """Collect and report system metrics using psutil."""

    THRESHOLDS = {
        "cpu":    80.0,   # percent
        "memory": 85.0,
        "disk":   80.0,
    }

    def get_cpu(self) -> dict:
        if not HAS_PSUTIL:
            return {"usage": "psutil not installed", "load_avg": os.getloadavg()}
        return {
            "usage_percent": psutil.cpu_percent(interval=1),
            "count":         psutil.cpu_count(),
            "load_avg":      os.getloadavg(),
        }

    def get_memory(self) -> dict:
        if not HAS_PSUTIL:
            return {}
        mem = psutil.virtual_memory()
        return {
            "total_gb":    round(mem.total / 1024**3, 2),
            "used_gb":     round(mem.used  / 1024**3, 2),
            "free_gb":     round(mem.free  / 1024**3, 2),
            "percent":     mem.percent,
        }

    def get_disk(self) -> list:
        if not HAS_PSUTIL:
            return []
        disks = []
        for part in psutil.disk_partitions():
            try:
                usage = psutil.disk_usage(part.mountpoint)
                disks.append({
                    "mount":       part.mountpoint,
                    "total_gb":    round(usage.total / 1024**3, 2),
                    "used_gb":     round(usage.used  / 1024**3, 2),
                    "free_gb":     round(usage.free  / 1024**3, 2),
                    "percent":     usage.percent,
                })
            except PermissionError:
                pass
        return disks

    def get_top_processes(self, n: int = 5) -> list:
        if not HAS_PSUTIL:
            return []
        procs = []
        for p in psutil.process_iter(["pid", "name", "cpu_percent", "memory_percent"]):
            try:
                procs.append(p.info)
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass
        return sorted(procs, key=lambda x: x.get("memory_percent", 0), reverse=True)[:n]

    def get_network(self) -> dict:
        if not HAS_PSUTIL:
            return {}
        net = psutil.net_io_counters()
        return {
            "bytes_sent_mb":  round(net.bytes_sent / 1024**2, 2),
            "bytes_recv_mb":  round(net.bytes_recv / 1024**2, 2),
            "packets_sent":   net.packets_sent,
            "packets_recv":   net.packets_recv,
            "errors_in":      net.errin,
            "errors_out":     net.errout,
        }

    def check_all(self) -> dict:
        alerts = []
        cpu  = self.get_cpu()
        mem  = self.get_memory()
        disk = self.get_disk()

        # Check thresholds
        if cpu.get("usage_percent", 0) > self.THRESHOLDS["cpu"]:
            alerts.append(f"HIGH CPU: {cpu['usage_percent']}%")

        if mem.get("percent", 0) > self.THRESHOLDS["memory"]:
            alerts.append(f"HIGH MEMORY: {mem['percent']}%")

        for d in disk:
            if d["percent"] > self.THRESHOLDS["disk"]:
                alerts.append(f"HIGH DISK on {d['mount']}: {d['percent']}%")

        return {
            "timestamp": datetime.datetime.now().isoformat(),
            "hostname":  socket.gethostname(),
            "cpu":       cpu,
            "memory":    mem,
            "disk":      disk,
            "network":   self.get_network(),
            "processes": self.get_top_processes(),
            "alerts":    alerts,
        }


# ── Port checker ─────────────────────────────────────────────────────────
class PortChecker:
    """Check if services are listening on expected ports."""

    SERVICES = {
        "SSH":        ("localhost", 22),
        "Nginx":      ("nginx",     80),
        "Apache":     ("apache",    80),
        "MariaDB":    ("mariadb",   3306),
        "PostgreSQL": ("postgresql",5432),
        "Jenkins":    ("jenkins",   8080),
        "Prometheus": ("prometheus",9090),
    }

    def check(self, host: str, port: int, timeout: float = 3.0) -> bool:
        try:
            sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            sock.settimeout(timeout)
            result = sock.connect_ex((host, port))
            sock.close()
            return result == 0
        except socket.error:
            return False

    def check_all(self) -> dict:
        results = {}
        for name, (host, port) in self.SERVICES.items():
            is_up = self.check(host, port)
            results[name] = {
                "host":   host,
                "port":   port,
                "status": "UP" if is_up else "DOWN",
            }
            level = logging.INFO if is_up else logging.WARNING
            log.log(level, f"Port check {name} ({host}:{port}): {'UP' if is_up else 'DOWN'}")
        return results


# ── HTTP health checker ───────────────────────────────────────────────────
class HttpChecker:
    """Check HTTP endpoints and measure response time."""

    ENDPOINTS = {
        "Nginx":      "http://nginx:80",
        "Apache":     "http://apache:80",
        "Grafana":    "http://grafana:3000/api/health",
        "Prometheus": "http://prometheus:9090/-/healthy",
        "Jenkins":    "http://jenkins:8080/login",
    }

    def check(self, name: str, url: str) -> dict:
        if not HAS_REQUESTS:
            return {"status": "requests not installed"}
        try:
            start  = time.time()
            resp   = requests.get(url, timeout=5)
            elapsed = round((time.time() - start) * 1000, 2)
            result = {
                "url":         url,
                "status_code": resp.status_code,
                "response_ms": elapsed,
                "ok":          resp.ok,
            }
            log.info(f"HTTP {name}: {resp.status_code} in {elapsed}ms")
            return result
        except requests.exceptions.ConnectionError:
            log.warning(f"HTTP {name}: Connection refused")
            return {"url": url, "ok": False, "error": "Connection refused"}
        except requests.exceptions.Timeout:
            log.warning(f"HTTP {name}: Timeout")
            return {"url": url, "ok": False, "error": "Timeout"}

    def check_all(self) -> dict:
        return {name: self.check(name, url) for name, url in self.ENDPOINTS.items()}


# ── Database checker ──────────────────────────────────────────────────────
class DatabaseChecker:
    """Check database connectivity and basic health."""

    def check_mariadb(self) -> dict:
        try:
            import mysql.connector
            conn = mysql.connector.connect(
                host="mariadb", user="dbuser",
                password="dbpass123", database="practicedb",
                connect_timeout=5
            )
            cursor = conn.cursor()
            cursor.execute("SELECT COUNT(*) FROM employees")
            count = cursor.fetchone()[0]
            cursor.execute("SHOW STATUS LIKE 'Threads_connected'")
            threads = cursor.fetchone()[1]
            cursor.close()
            conn.close()
            log.info(f"MariaDB: OK — {count} employees, {threads} connections")
            return {"status": "OK", "employee_count": count, "connections": threads}
        except Exception as e:
            log.warning(f"MariaDB check failed: {e}")
            return {"status": "FAILED", "error": str(e)}

    def check_postgresql(self) -> dict:
        try:
            import psycopg2
            conn = psycopg2.connect(
                host="postgresql", dbname="practicedb",
                user="pguser", password="pgpass123",
                connect_timeout=5
            )
            cur = conn.cursor()
            cur.execute("SELECT COUNT(*) FROM monitoring.alerts WHERE resolved = false")
            alerts = cur.fetchone()[0]
            cur.execute("SELECT pg_size_pretty(pg_database_size('practicedb'))")
            db_size = cur.fetchone()[0]
            cur.close()
            conn.close()
            log.info(f"PostgreSQL: OK — {alerts} open alerts, DB size: {db_size}")
            return {"status": "OK", "open_alerts": alerts, "db_size": db_size}
        except Exception as e:
            log.warning(f"PostgreSQL check failed: {e}")
            return {"status": "FAILED", "error": str(e)}


# ── Report generator ─────────────────────────────────────────────────────
def generate_report(results: dict) -> None:
    """Print a formatted monitoring report."""
    print("\n" + "=" * 60)
    print("  SYSTEM MONITORING REPORT")
    print(f"  {datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("=" * 60)

    # System metrics
    if "system" in results:
        sys_data = results["system"]
        print(f"\n{'SYSTEM':─<40}")
        print(f"  Hostname: {sys_data.get('hostname', 'unknown')}")

        cpu = sys_data.get("cpu", {})
        if isinstance(cpu.get("usage_percent"), (int, float)):
            print(f"  CPU:    {cpu['usage_percent']:.1f}%")

        mem = sys_data.get("memory", {})
        if mem.get("percent"):
            print(f"  Memory: {mem['percent']:.1f}% ({mem.get('used_gb', 0):.1f}GB / {mem.get('total_gb', 0):.1f}GB)")

        for disk in sys_data.get("disk", []):
            print(f"  Disk {disk['mount']}: {disk['percent']:.1f}%")

        if sys_data.get("alerts"):
            print(f"\n  ⚠  ALERTS:")
            for alert in sys_data["alerts"]:
                print(f"     - {alert}")

    # Port checks
    if "ports" in results:
        print(f"\n{'SERVICES':─<40}")
        for name, data in results["ports"].items():
            status = data["status"]
            symbol = "OK " if status == "UP" else "ERR"
            print(f"  [{symbol}] {name:<15} {data['host']}:{data['port']}")

    # HTTP checks
    if "http" in results:
        print(f"\n{'HTTP ENDPOINTS':─<40}")
        for name, data in results["http"].items():
            if data.get("ok"):
                print(f"  [OK ] {name:<15} {data.get('status_code')} in {data.get('response_ms')}ms")
            else:
                print(f"  [ERR] {name:<15} {data.get('error', 'Failed')}")

    # Database checks
    if "databases" in results:
        print(f"\n{'DATABASES':─<40}")
        for name, data in results["databases"].items():
            status = data.get("status", "UNKNOWN")
            if status == "OK":
                print(f"  [OK ] {name}")
            else:
                print(f"  [ERR] {name}: {data.get('error', 'Failed')}")

    print("\n" + "=" * 60)


# ── Main ──────────────────────────────────────────────────────────────────
def main():
    print("Running system checks...")

    results = {}

    # System metrics
    monitor = SystemMonitor()
    results["system"] = monitor.check_all()

    # Port checks
    port_checker = PortChecker()
    results["ports"] = port_checker.check_all()

    # HTTP checks
    http_checker = HttpChecker()
    results["http"] = http_checker.check_all()

    # Database checks
    db_checker = DatabaseChecker()
    results["databases"] = {
        "MariaDB":    db_checker.check_mariadb(),
        "PostgreSQL": db_checker.check_postgresql(),
    }

    # Generate report
    generate_report(results)

    # Save JSON report
    report_path = f"/data/logs/report_{datetime.datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
    try:
        with open(report_path, "w") as f:
            json.dump(results, f, indent=2, default=str)
        print(f"\nFull report saved: {report_path}")
    except Exception:
        pass

    # Exit with error code if alerts exist
    alerts = results.get("system", {}).get("alerts", [])
    if alerts:
        sys.exit(1)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
scripts/python/db_admin.py
===========================
Python database administration tool.
Covers: backup, restore, user management, health checks.

Run: python3 scripts/python/db_admin.py --help
"""

import os
import sys
import gzip
import shutil
import argparse
import logging
import datetime
import subprocess
from pathlib import Path

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s"
)
log = logging.getLogger("db_admin")

# ── Config ────────────────────────────────────────────────────────────────
MARIADB_CONFIG = {
    "host":     os.environ.get("MARIADB_HOST",     "mariadb"),
    "port":     os.environ.get("MARIADB_PORT",     "3306"),
    "user":     os.environ.get("MARIADB_USER",     "root"),
    "password": os.environ.get("MARIADB_PASSWORD", "rootpass123"),
}

POSTGRES_CONFIG = {
    "host":     os.environ.get("PGHOST",     "postgresql"),
    "port":     os.environ.get("PGPORT",     "5432"),
    "user":     os.environ.get("PGUSER",     "pguser"),
    "password": os.environ.get("PGPASSWORD", "pgpass123"),
    "dbname":   os.environ.get("PGDATABASE", "practicedb"),
}

BACKUP_DIR = Path(os.environ.get("BACKUP_DIR", "/data/backups"))


# ── MariaDB operations ────────────────────────────────────────────────────
class MariaDBAdmin:
    """Perform admin tasks on MariaDB."""

    def __init__(self, config: dict):
        self.cfg = config

    def _run(self, cmd: list) -> subprocess.CompletedProcess:
        env = os.environ.copy()
        env["MYSQL_PWD"] = self.cfg["password"]
        return subprocess.run(cmd, capture_output=True, text=True, env=env)

    def backup(self, database: str = "--all-databases") -> Path:
        """Dump database to compressed SQL file."""
        BACKUP_DIR.mkdir(parents=True, exist_ok=True)
        ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        db_slug = database.replace("--all-databases", "all").replace(" ", "_")
        out_path = BACKUP_DIR / f"mariadb_{db_slug}_{ts}.sql.gz"

        log.info(f"Backing up MariaDB {database} → {out_path}")

        cmd = [
            "mysqldump",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--user={self.cfg['user']}",
            "--single-transaction",
            "--routines",
            "--triggers",
            database if database != "--all-databases" else "",
            "--all-databases" if database == "--all-databases" else "",
        ]
        cmd = [c for c in cmd if c]   # remove empty strings

        result = self._run(cmd)
        if result.returncode != 0:
            log.error(f"Backup failed: {result.stderr}")
            return None

        # Write compressed
        with gzip.open(out_path, "wb") as f:
            f.write(result.stdout.encode())

        size = out_path.stat().st_size / 1024
        log.info(f"Backup complete: {out_path} ({size:.1f} KB)")
        return out_path

    def show_status(self) -> None:
        """Show MariaDB server status."""
        result = self._run([
            "mysql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--user={self.cfg['user']}",
            "--execute=SHOW STATUS LIKE 'Threads_connected'; SHOW STATUS LIKE 'Uptime'; SELECT COUNT(*) AS databases FROM information_schema.SCHEMATA;",
        ])
        if result.returncode == 0:
            print("\nMariaDB Status:")
            print(result.stdout)
        else:
            log.error(f"Status check failed: {result.stderr}")

    def list_users(self) -> None:
        """List all database users."""
        result = self._run([
            "mysql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--user={self.cfg['user']}",
            "--execute=SELECT User, Host, plugin FROM mysql.user ORDER BY User;",
        ])
        if result.returncode == 0:
            print("\nMariaDB Users:")
            print(result.stdout)

    def create_user(self, username: str, password: str, database: str) -> bool:
        """Create a database user with access to a specific database."""
        sql = f"""
        CREATE USER IF NOT EXISTS '{username}'@'%' IDENTIFIED BY '{password}';
        GRANT SELECT, INSERT, UPDATE, DELETE ON {database}.* TO '{username}'@'%';
        FLUSH PRIVILEGES;
        """
        result = self._run([
            "mysql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--user={self.cfg['user']}",
            f"--execute={sql}",
        ])
        if result.returncode == 0:
            log.info(f"User '{username}' created with access to '{database}'")
            return True
        else:
            log.error(f"Failed to create user: {result.stderr}")
            return False

    def check_slow_queries(self) -> None:
        """Check for slow query log status."""
        result = self._run([
            "mysql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--user={self.cfg['user']}",
            "--execute=SHOW VARIABLES LIKE 'slow_query%'; SHOW VARIABLES LIKE 'long_query_time';",
        ])
        print("\nSlow Query Log Status:")
        print(result.stdout if result.returncode == 0 else result.stderr)


# ── PostgreSQL operations ─────────────────────────────────────────────────
class PostgreSQLAdmin:
    """Perform admin tasks on PostgreSQL."""

    def __init__(self, config: dict):
        self.cfg = config
        self.env = {**os.environ, "PGPASSWORD": config["password"]}

    def _run(self, cmd: list) -> subprocess.CompletedProcess:
        return subprocess.run(cmd, capture_output=True, text=True, env=self.env)

    def backup(self, database: str = None) -> Path:
        """Backup PostgreSQL database using pg_dump."""
        db = database or self.cfg["dbname"]
        BACKUP_DIR.mkdir(parents=True, exist_ok=True)
        ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        out_path = BACKUP_DIR / f"postgres_{db}_{ts}.dump"

        log.info(f"Backing up PostgreSQL {db} → {out_path}")

        result = self._run([
            "pg_dump",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--username={self.cfg['user']}",
            "--format=custom",
            f"--file={out_path}",
            db,
        ])

        if result.returncode == 0:
            size = out_path.stat().st_size / 1024
            log.info(f"Backup complete: {out_path} ({size:.1f} KB)")
            return out_path
        else:
            log.error(f"Backup failed: {result.stderr}")
            return None

    def show_connections(self) -> None:
        """Show active database connections."""
        result = self._run([
            "psql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--username={self.cfg['user']}",
            "--dbname=postgres",
            "--command=SELECT datname, count(*) FROM pg_stat_activity GROUP BY datname ORDER BY count DESC;",
        ])
        print("\nPostgreSQL Connections:")
        print(result.stdout if result.returncode == 0 else result.stderr)

    def vacuum(self, database: str = None) -> None:
        """Run VACUUM ANALYZE for maintenance."""
        db = database or self.cfg["dbname"]
        log.info(f"Running VACUUM ANALYZE on {db}...")
        result = self._run([
            "psql",
            f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--username={self.cfg['user']}",
            f"--dbname={db}",
            "--command=VACUUM ANALYZE;",
        ])
        if result.returncode == 0:
            log.info("VACUUM ANALYZE complete")
        else:
            log.error(f"VACUUM failed: {result.stderr}")

    def show_table_sizes(self, database: str = None) -> None:
        """Show table sizes — useful for finding storage hogs."""
        db = database or self.cfg["dbname"]
        sql = """
        SELECT schemaname, tablename,
               pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS total_size
        FROM pg_tables
        ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC
        LIMIT 10;
        """
        result = self._run([
            "psql", f"--host={self.cfg['host']}",
            f"--port={self.cfg['port']}",
            f"--username={self.cfg['user']}",
            f"--dbname={db}",
            f"--command={sql}",
        ])
        print("\nTop 10 Tables by Size:")
        print(result.stdout if result.returncode == 0 else result.stderr)


# ── Backup cleanup ────────────────────────────────────────────────────────
def cleanup_old_backups(days: int = 7) -> None:
    """Remove backup files older than N days."""
    if not BACKUP_DIR.exists():
        return
    cutoff = datetime.datetime.now() - datetime.timedelta(days=days)
    deleted = 0
    for f in BACKUP_DIR.iterdir():
        if f.is_file():
            mtime = datetime.datetime.fromtimestamp(f.stat().st_mtime)
            if mtime < cutoff:
                f.unlink()
                deleted += 1
                log.info(f"Deleted old backup: {f.name}")
    log.info(f"Cleanup complete: removed {deleted} old backup(s)")


# ── CLI ───────────────────────────────────────────────────────────────────
def main():
    parser = argparse.ArgumentParser(
        description="SysAdmin DB Admin Tool",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python3 db_admin.py backup --db mariadb
  python3 db_admin.py backup --db postgres
  python3 db_admin.py backup --db both
  python3 db_admin.py status
  python3 db_admin.py users
  python3 db_admin.py cleanup --days 7
  python3 db_admin.py create-user --name appuser --password pass123 --database practicedb
        """
    )

    subparsers = parser.add_subparsers(dest="command")

    # backup
    backup_p = subparsers.add_parser("backup", help="Backup databases")
    backup_p.add_argument("--db", choices=["mariadb", "postgres", "both"], default="both")

    # status
    subparsers.add_parser("status", help="Show database status")

    # users
    subparsers.add_parser("users", help="List database users")

    # cleanup
    cleanup_p = subparsers.add_parser("cleanup", help="Remove old backups")
    cleanup_p.add_argument("--days", type=int, default=7)

    # create-user
    cu_p = subparsers.add_parser("create-user", help="Create a MariaDB user")
    cu_p.add_argument("--name",     required=True)
    cu_p.add_argument("--password", required=True)
    cu_p.add_argument("--database", required=True)

    args = parser.parse_args()

    if not args.command:
        parser.print_help()
        sys.exit(0)

    mariadb = MariaDBAdmin(MARIADB_CONFIG)
    postgres = PostgreSQLAdmin(POSTGRES_CONFIG)

    if args.command == "backup":
        if args.db in ("mariadb", "both"):
            mariadb.backup()
        if args.db in ("postgres", "both"):
            postgres.backup()

    elif args.command == "status":
        mariadb.show_status()
        postgres.show_connections()
        postgres.show_table_sizes()

    elif args.command == "users":
        mariadb.list_users()
        mariadb.check_slow_queries()

    elif args.command == "cleanup":
        cleanup_old_backups(args.days)

    elif args.command == "create-user":
        mariadb.create_user(args.name, args.password, args.database)


if __name__ == "__main__":
    main()

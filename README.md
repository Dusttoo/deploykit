# deploykit

A Bash-native deployment management toolkit for managing releases, health checks,
environment configuration, and rollbacks.

## Requirements

- Bash 4.3+
- `curl` (HTTP health checks)
- `nc` / netcat (TCP health checks)
- `openssl` (secret vault encryption)
- `flock` / `util-linux` (deploy locking)

## Structure

```
bin/dk              Main CLI entry point
lib/core.sh         Logging, error handling, utilities
lib/config.sh       .env-style config loading and validation
lib/deploy.sh       Deploy orchestration with hook support
lib/health.sh       HTTP and TCP health checks with retry/backoff
lib/rollback.sh     Symlink-based release rollback
lib/secrets.sh      AES-256 encrypted secret vault
lib/rotate.sh       Secret rotation with versioned slots and grace period
lib/audit.sh        Append-only audit log with checksum verification
config/             Environment config files (*.env)
hooks/pre/          Scripts run before each deployment
hooks/post/         Scripts run after each deployment
tests/              Pure-bash test suite
```

## Usage

```bash
# Deploy a release directory
dk deploy /var/releases/v1.2.3

# Deploy and verify with a health check
dk deploy /var/releases/v1.2.3 --health http http://localhost:8080/health

# Roll back to the previous release
dk rollback

# Load environment config
dk config load staging

# Validate required variables are set
dk config validate APP_NAME APP_PORT DATABASE_URL

# HTTP and TCP health checks
dk health http http://localhost:8080/ready 200
dk health tcp  localhost 5432

# Secret management (requires VAULT_PASS env var)
export VAULT_PASS="$(cat /run/secrets/vault_pass)"
dk secrets set DB_PASSWORD "$(cat /run/secrets/db_pass)"
dk secrets get DB_PASSWORD
dk secrets rotate DB_PASSWORD "$(cat /run/secrets/new_db_pass)"
```

## Config files

Config files live in `config/<env>.env` and use simple `KEY=value` syntax:

```bash
# config/staging.env
APP_NAME=myapp
APP_PORT=8080
DATABASE_URL=postgres://db:5432/myapp
LOG_LEVEL=info
```

Secret references use the `${SECRET:name}` syntax and are resolved at load time
when `lib/secrets.sh` is available:

```bash
DATABASE_PASSWORD=${SECRET:db_password}
```

## Hooks

Place executable `.sh` scripts in `hooks/pre/` or `hooks/post/` to run them
automatically before or after each deployment. Hook failure aborts the deployment.

## Running tests

```bash
bash tests/run_tests.sh
```

Or via Docker:

```bash
docker build -t deploykit .
docker run --rm deploykit
```

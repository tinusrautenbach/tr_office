#!/bin/bash

set -euo pipefail

CONTAINER_NAME="tr_office_timescaledb"
DB_NAME="2z5"
BACKUP_DIR="/mnt/data/2z5/2z5_hz_cluster/tr_office/backups"
DB_USER="postgres"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

wait_for_db() {
    log "Waiting for database to be ready..."
    until docker exec "$CONTAINER_NAME" pg_isready -U "$DB_USER" -p 5432 > /dev/null 2>&1; do
        sleep 2
    done
    log "Database is ready"
}

find_latest_backup() {
    local latest_backup=$(ls -t "$BACKUP_DIR"/*.dump 2>/dev/null | head -1)
    if [ -z "$latest_backup" ]; then
        log "ERROR: No backup files found in $BACKUP_DIR"
        exit 1
    fi
    echo "$latest_backup"
}

restore_backup() {
    local backup_file="$1"
    local filename=$(basename "$backup_file")
    
    log "Restoring backup: $filename"
    log "This may take several minutes..."
    
    log "Copying backup file to container..."
    docker cp "$backup_file" "$CONTAINER_NAME:/tmp/restore.dump"
    
    log "Running pg_restore..."
    docker exec "$CONTAINER_NAME" pg_restore \
        -U "$DB_USER" \
        -p 5432 \
        -d "$DB_NAME" \
        -Fc \
        --verbose \
        --no-owner \
        --no-privileges \
        "/tmp/restore.dump" 2>&1 | tee /tmp/restore.log | tail -50
    
    log "pg_restore completed"
    
    log "Cleaning up..."
    docker exec "$CONTAINER_NAME" rm -f "/tmp/restore.dump"
}

main() {
    log "=== Starting database restore ==="
    
    if ! docker ps | grep -q "$CONTAINER_NAME"; then
        log "ERROR: Container $CONTAINER_NAME is not running"
        log "Start it first: docker compose up -d"
        exit 1
    fi
    
    wait_for_db
    
    LATEST_BACKUP=$(find_latest_backup)
    log "Found backup: $(basename "$LATEST_BACKUP")"
    
    log "Checking if database $DB_NAME exists..."
    DB_EXISTS=$(docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -p 5432 -tAc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" 2>/dev/null || echo "0")
    
    if [ "$DB_EXISTS" = "1" ]; then
        log "Database $DB_NAME exists, dropping..."
        docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -p 5432 -c "DROP DATABASE \"$DB_NAME\" WITH (FORCE);"
    fi
    
    log "Running pre-restore.sql..."
    docker cp "$SCRIPT_DIR/pre-restore.sql" "$CONTAINER_NAME:/tmp/pre-restore.sql"
    docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -p 5432 -f "/tmp/pre-restore.sql"
    docker exec "$CONTAINER_NAME" rm -f "/tmp/pre-restore.sql"
    
    restore_backup "$LATEST_BACKUP"
    
    log "Running post-restore.sql..."
    docker cp "$SCRIPT_DIR/post-restore.sql" "$CONTAINER_NAME:/tmp/post-restore.sql"
    docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -p 5432 -d "$DB_NAME" -f "/tmp/post-restore.sql"
    docker exec "$CONTAINER_NAME" rm -f "/tmp/post-restore.sql"
    
    log "=== Restore completed successfully ==="
    log "Database $DB_NAME ready on localhost:5433"
    log "Connection: postgres://postgres:qwer1234@localhost:5433/2z5"
}

main "$@"

#!/bin/bash

set -euo pipefail

DB_NAME="${1:-2z5}"
BUCKET_NAME="hz2-backups-eu-20260222-d805d994"
S3_PREFIX="app-backups/${DB_NAME}/daily"
LOCAL_DIR="/mnt/data/2z5/2z5_hz_cluster/tr_office/backups"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

mkdir -p "$LOCAL_DIR"

log "Finding latest backup for database: $DB_NAME"

LATEST_BACKUP=$(aws s3 ls "s3://${BUCKET_NAME}/${S3_PREFIX}/" --recursive 2>/dev/null | \
    grep "\.dump$" | \
    sort | \
    tail -1 | \
    awk '{$1="";$2="";$3=""; sub(/^ +/, ""); print}')

if [ -z "$LATEST_BACKUP" ]; then
    log "ERROR: No backup files found in s3://${BUCKET_NAME}/${S3_PREFIX}/"
    exit 1
fi

BACKUP_FILENAME=$(basename "$LATEST_BACKUP")
LOCAL_PATH="$LOCAL_DIR/$BACKUP_FILENAME"

log "Latest backup found: $BACKUP_FILENAME"
log "S3 path: s3://${BUCKET_NAME}/${LATEST_BACKUP}"
log "Local destination: $LOCAL_PATH"

if [ -f "$LOCAL_PATH" ]; then
    log "Backup file already exists locally, checking size..."
    LOCAL_SIZE=$(stat -f%z "$LOCAL_PATH" 2>/dev/null || stat -c%s "$LOCAL_PATH" 2>/dev/null)
    S3_SIZE=$(aws s3 ls "s3://${BUCKET_NAME}/${LATEST_BACKUP}" 2>/dev/null | awk '{print $3}')
    
    if [ "$LOCAL_SIZE" = "$S3_SIZE" ]; then
        log "File already downloaded and size matches, skipping download"
        echo "$LOCAL_PATH"
        exit 0
    else
        log "Size mismatch (local: $LOCAL_SIZE, S3: $S3_SIZE), re-downloading..."
    fi
fi

log "Starting download..."
aws s3 cp "s3://${BUCKET_NAME}/${LATEST_BACKUP}" "$LOCAL_PATH" --only-show-errors

if [ -f "$LOCAL_PATH" ]; then
    LOCAL_SIZE=$(stat -f%z "$LOCAL_PATH" 2>/dev/null || stat -c%s "$LOCAL_PATH" 2>/dev/null)
    log "Download complete: $BACKUP_FILENAME ($(numfmt --to=iec $LOCAL_SIZE 2>/dev/null || echo "${LOCAL_SIZE} bytes"))"
    echo "$LOCAL_PATH"
else
    log "ERROR: Download failed"
    exit 1
fi

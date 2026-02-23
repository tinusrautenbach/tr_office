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
    log "ERROR: No backup files found"
    exit 1
fi

BACKUP_FILENAME=$(basename "$LATEST_BACKUP")
LOCAL_PATH="$LOCAL_DIR/$BACKUP_FILENAME"

log "Latest backup: $BACKUP_FILENAME"
FILE_SIZE=$(aws s3 ls "s3://${BUCKET_NAME}/${LATEST_BACKUP}" | awk '{print $3}')
log "Size: $(echo "$FILE_SIZE" | numfmt --to=iec 2>/dev/null || echo "${FILE_SIZE} bytes")"
log ""
log "Generating presigned URL with transfer acceleration..."

ACCEL_URL=$(aws s3 presign "s3://${BUCKET_NAME}/${LATEST_BACKUP}" \
    --endpoint-url https://s3-accelerate.amazonaws.com \
    --expires-in 3600)

log "Starting download with S3 Transfer Acceleration + 16 parallel connections..."
log "This uses CloudFront edge locations closer to South Africa"
log ""

aria2c \
    --dir="$LOCAL_DIR" \
    --out="$BACKUP_FILENAME" \
    --split=16 \
    --max-connection-per-server=16 \
    --min-split-size=10M \
    --max-tries=10 \
    --retry-wait=5 \
    --timeout=120 \
    --connect-timeout=60 \
    --file-allocation=none \
    --console-log-level=notice \
    --summary-interval=10 \
    --disable-ipv6 \
    "$ACCEL_URL"

if [ -f "$LOCAL_PATH" ]; then
    LOCAL_SIZE=$(stat -c%s "$LOCAL_PATH" 2>/dev/null || stat -f%z "$LOCAL_PATH" 2>/dev/null)
    log ""
    log "Download complete: $(numfmt --to=iec $LOCAL_SIZE 2>/dev/null || echo "${LOCAL_SIZE} bytes")"
    echo "$LOCAL_PATH"
else
    log "ERROR: Download failed"
    exit 1
fi

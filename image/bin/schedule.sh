#!/bin/bash

set -emuo pipefail
shopt -s nullglob

. /run/mariadb-backup.env

### BEGIN Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh
# The functions in this section should always match the official implementation.

# logging functions
mysql_log() {
    local type="$1"
    shift
    printf '%s [%s] [Schedule]: %s\n' "$(date --rfc-3339=seconds)" "$type" "$*"
}
mysql_note() {
    mysql_log Note "$@"
}
mysql_warn() {
    mysql_log Warn "$@" >&2
}
mysql_error() {
    mysql_log ERROR "$@" >&2
    exit 1
}
### END Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh

mysql_debug() {
    if "$DEBUG"; then
        mysql_log DEBUG "$@" >&2
    fi
}

# Check configuration
if [[ "$#" -ne 0 ]]; then
    mysql_error "This script does not accept arguments."
fi

check_config() {
    if [[ ! -e "$BACKUP_PID_FILE" ]]; then
        return
    fi
    if [[ ! -f "$BACKUP_PID_FILE" ]]; then
        mysql_warn "\"$BACKUP_PID_FILE\" exists but is no regular file. Removing..."
        rm -r "$BACKUP_PID_FILE"
        return
    fi
    local backup_pid
    backup_pid="$(<"$BACKUP_PID_FILE")"
    if [[ -n "$backup_pid" && "$backup_pid" != "$$" ]] && kill -0 "$backup_pid" 2>/dev/null; then
        mysql_error "schedule.sh is already running!"
    else
        mysql_warn "schedule.sh did not shut down properly. (Did your system crash?)"
    fi
}
check_config
unset -f check_config

# Handle shutdown signal
running="true"

handle_shutdown() {
    mysql_note "Received shutdown signal."
    running="false"
}

cleanup_on_exit() {
    rm "$BACKUP_PID_FILE"
}

trap handle_shutdown HUP INT QUIT TERM
trap cleanup_on_exit EXIT

# Determine sleep duration
get_sleep_seconds() {
    local -i minimum_sleep_seconds="$1"
    local backup_path
    local -i backup_timestamp
    local -i last_backup_timestamp="0"
    for backup_path in "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-"*.sql.zst; do
        backup_timestamp="$(stat --printf=%W "$backup_path")"
        if [[ "$last_backup_timestamp" -lt "$backup_timestamp" ]]; then
            last_backup_timestamp="$backup_timestamp"
        fi
    done
    local -i now_timestamp
    now_timestamp="$(date '+%s')"
    local -i interval_expiry_seconds="$last_backup_timestamp+$BACKUP_INTERVAL_SECONDS-$now_timestamp"
    if [[ "$interval_expiry_seconds" -le "$minimum_sleep_seconds" ]]; then
        mysql_warn "Backup is overdue according to BACKUP_INTERVAL_SECONDS. Backing up ASAP."
        echo -n "$minimum_sleep_seconds"
        return
    fi
    local -i next_backup_seconds
    next_backup_seconds="$(date --date="$BACKUP_NEXT_DATE" '+%s')-$now_timestamp"
    if [[ "$next_backup_seconds" -le "$minimum_sleep_seconds" ]]; then
        mysql_warn "Evaluation of BACKUP_NEXT_DATE gave timestamp in the past. You should change the environment variable's value to prevent this from happening! Using BACKUP_INTERVAL_SECONDS instead."
        echo -n "$interval_expiry_seconds"
        return
    fi
    if [[ "$interval_expiry_seconds" -le "$next_backup_seconds" ]]; then
        mysql_debug "Backing up by interval."
        echo -n "$interval_expiry_seconds"
    else
        mysql_debug "Backing up by next backup."
        echo -n "$next_backup_seconds"
    fi
}

# Main backup loop
echo $$ >"$BACKUP_PID_FILE"
declare -i sleep_seconds
sleep_seconds="$(get_sleep_seconds "0")"
while "$running"; do
    sleep "$sleep_seconds" &
    if ! wait; then
        break
    fi
    if ! "$running"; then
        break
    fi
    if ! prune.sh; then
        mysql_warn "Prune failed."
    fi
    if backup.sh; then
        sleep_seconds="$(get_sleep_seconds "$BACKUP_RETRY_INTERVAL_SECONDS")"
    else
        mysql_warn "Backup failed. Retrying ASAP."
        sleep_seconds="$BACKUP_RETRY_INTERVAL_SECONDS"
    fi
done
mysql_note "Shutdown successful."
exit 0

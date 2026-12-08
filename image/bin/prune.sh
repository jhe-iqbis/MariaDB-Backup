#!/bin/bash

set -euo pipefail
shopt -s nullglob

. /run/mariadb-backup.env

### BEGIN Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh
# The functions in this section should always match the official implementation.

# logging functions
mysql_log() {
    local type="$1"
    shift
    printf '%s [%s] [Prune]: %s\n' "$(date --rfc-3339=seconds)" "$type" "$*"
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

if [[ "$#" -ne 0 ]]; then
    mysql_error "This script does not accept arguments."
fi

declare -i exitcode="0"
declare -i prune_timestamp
prune_timestamp="$(date '+%s')-$PRUNE_AGE_SECONDS"
declare -i backup_count="0"
for backup_path in "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-"*.sql.zst; do
    backup_timestamp="$(stat --printf=%W "$backup_path")"
    if [[ "$backup_timestamp" -lt "$prune_timestamp" ]]; then
        if rm "$backup_path"; then
            mysql_note "Pruned backup \"$backup_path\" by age."
        else
            mysql_warn "Unable to prune backup \"$backup_path\" by age."
            exitcode="2"
            # Consider the following scenario: prune:age,count prune:count OK OK
            # If pruning the first backup by age fails and we wouldn't increment here, the second backup would not be pruned by count.
            backup_count+="1"
        fi
    else
        backup_count+="1"
    fi
done
for backup_path in "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-"*.sql.zst; do
    if [[ "$backup_count" -le "$PRUNE_RETAIN_COUNT" ]]; then
        break
    fi
    # Consider the following scenario: prune:count OK OK
    # If pruning the first backup by count fails and we wouldn't decrement here, the second backup would be pruned by count instead.
    backup_count+="-1"
    if rm "$backup_path"; then
        mysql_note "Pruned backup \"$backup_path\" by count."
    else
        mysql_warn "Unable to prune backup \"$backup_path\" by count."
        exitcode="3"
    fi
done
for backup_path in "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-"*.sql.zst.tmp; do
    if rm "$backup_path"; then
        mysql_note "Pruned incomplete backup \"$backup_path\"."
    else
        mysql_warn "Unable to prune incomplete backup \"$backup_path\"."
        exitcode="4"
    fi
done
exit "$exitcode"

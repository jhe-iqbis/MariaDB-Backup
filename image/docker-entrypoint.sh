#!/bin/bash

set -euo pipefail
shopt -s nullglob

: "${DEBUG:="false"}"
: "${MARIADB_ARGS:="--skip-ssl"}"
: "${BACKUP_DIR:="/backup"}"
: "${BACKUP_INTERVAL_SECONDS:="60 * 60 * 26"}"
: "${BACKUP_RETRY_INTERVAL_SECONDS:="30"}"
: "${BACKUP_NEXT_DATE:="tomorrow 03:00"}"
: "${PRUNE_AGE_SECONDS:="60 * 60 * 24 * 30"}"
: "${PRUNE_RETAIN_COUNT:="64"}"

### BEGIN Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh
# The functions in this section should always match the official implementation.

# logging functions
mysql_log() {
    local type="$1"
    shift
    printf '%s [%s] [Entrypoint]: %s\n' "$(date --rfc-3339=seconds)" "$type" "$*"
}
mysql_note() {
    mysql_log Note "$@" >&2
}
mysql_warn() {
    mysql_log Warn "$@" >&2
}
mysql_error() {
    mysql_log ERROR "$@" >&2
    exit 1
}

# usage: file_env VAR [DEFAULT]
#    ie: file_env 'XYZ_DB_PASSWORD' 'example'
# (will allow for "$XYZ_DB_PASSWORD_FILE" to fill in the value of
#  "$XYZ_DB_PASSWORD" from a file, especially for Docker's secrets feature)
file_env() {
    local var="$1"
    local fileVar="${var}_FILE"
    local def="${2:-}"
    if [ "${!var:-}" ] && [ "${!fileVar:-}" ]; then
        mysql_error "Both $var and $fileVar are set (but are exclusive)"
    fi
    local val="$def"
    if [ "${!var:-}" ]; then
        val="${!var}"
    elif [ "${!fileVar:-}" ]; then
        val="$(<"${!fileVar}")"
    fi
    export "$var"="$val"
    unset "$fileVar"
}

# set MARIADB_xyz from MYSQL_xyz when MARIADB_xyz is unset
# and make them the same value (so user scripts can use either)
_mariadb_file_env() {
    local var="$1"
    shift
    local maria="MARIADB_${var#MYSQL_}"
    file_env "$var" "$@"
    file_env "$maria" "${!var}"
    if [ "${!maria:-}" ]; then
        export "$var"="${!maria}"
    fi
}
### END Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh

mysql_debug() {
    if "$DEBUG"; then
        mysql_log DEBUG "$@" >&2
    fi
}

# like _mariadb_file_env, but the variable is required
_mariadb_file_env_req() {
    local var="$1"
    shift
    local maria="MARIADB_${var#MYSQL_}"
    _mariadb_file_env "$var" "$@"
    if [[ -z "${!maria:-}" ]]; then
        mysql_error "Missing value for environment variable $maria."
    fi
}

# Handle shutdown signal
handle_shutdown() {
    mysql_warn "Received shutdown signal."
    exit 0
}

trap handle_shutdown HUP INT QUIT TERM

# Configuration checks
if [[ "$DEBUG" != "false" && "$DEBUG" != "true" ]]; then
    mysql_error "DEBUG must be \"false\" or \"true\"."
fi
declare -i BACKUP_INTERVAL_SECONDS="$BACKUP_INTERVAL_SECONDS"
if [[ "$BACKUP_INTERVAL_SECONDS" -lt 1 ]]; then
    mysql_error "BACKUP_INTERVAL_SECONDS must evaluate to a positive integer."
fi
declare -i BACKUP_RETRY_INTERVAL_SECONDS="$BACKUP_RETRY_INTERVAL_SECONDS"
if [[ "$BACKUP_RETRY_INTERVAL_SECONDS" -lt 1 ]]; then
    mysql_error "BACKUP_RETRY_INTERVAL_SECONDS must evaluate to a positive integer."
fi
if ! date --date="$BACKUP_NEXT_DATE" >/dev/null; then
    mysql_error "Invalid definition of BACKUP_NEXT_DATE: The string must be understood by \`date --date=BACKUP_NEXT_DATE\`."
fi
if [[ "$(date --date="$BACKUP_NEXT_DATE" '+%s')" -lt "$(date '+%s')" ]]; then
    mysql_error "Evaluation of BACKUP_NEXT_DATE gave timestamp in the past."
fi
declare -i PRUNE_AGE_SECONDS="$PRUNE_AGE_SECONDS"
if [[ "$PRUNE_AGE_SECONDS" -lt 1 ]]; then
    mysql_error "PRUNE_AGE_SECONDS must evaluate to a positive integer."
fi
declare -i PRUNE_RETAIN_COUNT="$PRUNE_RETAIN_COUNT"
if [[ "$PRUNE_RETAIN_COUNT" -lt 0 ]]; then
    mysql_error "PRUNE_RETAIN_COUNT must evaluate to a non-negative integer."
fi
if [[ ! -d "$BACKUP_DIR" ]]; then
    mysql_error "BACKUP_DIR \"$BACKUP_DIR\" not mounted."
fi
if [[ ! -r "$BACKUP_DIR" || ! -x "$BACKUP_DIR" ]]; then
    mysql_error "Cannot read BACKUP_DIR \"$BACKUP_DIR\"."
fi
if [[ ! -w "$BACKUP_DIR" ]]; then
    mysql_error "Cannot write to BACKUP_DIR \"$BACKUP_DIR\"."
fi
write_test_path="$BACKUP_DIR/mariadb-backup_write-test"
if [[ -e "$write_test_path" ]] && ! rm "$write_test_path"; then
    mysql_error "Cannot remove \"$write_test_path\"."
fi
if ! touch "$write_test_path"; then
    mysql_error "Cannot create \"$write_test_path\"."
fi
if ! rm "$write_test_path"; then
    mysql_error "Cannot remove \"$write_test_path\"."
fi
unset write_test_path
_mariadb_file_env_req 'MYSQL_DATABASE'
_mariadb_file_env_req 'MYSQL_USER'
_mariadb_file_env_req 'MYSQL_PASSWORD'
_mariadb_file_env_req 'MYSQL_HOST'
if ! mariadb $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE" -e'SELECT 1' >/dev/null; then
    mysql_error "Cannot connect to database."
fi
mysql_note "Configuration OK"

# Export configuration
export DEBUG
export MARIADB_ARGS
export BACKUP_PID_FILE="/run/mariadb-backup.pid"
export BACKUP_DIR
export BACKUP_INTERVAL_SECONDS
export BACKUP_RETRY_INTERVAL_SECONDS
export BACKUP_NEXT_DATE
export PRUNE_AGE_SECONDS
export PRUNE_RETAIN_COUNT
export >/run/mariadb-backup.env
mysql_note "Configuration written to /run/mariadb-backup.env"

# Exec command
exec "$@"

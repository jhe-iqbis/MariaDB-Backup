#!/usr/bin/env bash

set -uo pipefail

# Log and execute the given command.
log_cmd() {
    echo "$(date --rfc-3339=seconds) [Test] [exec]: $*"
    "$@"
    local err="$?"
    if test "$err" -ne 0; then
        echo "$(date --rfc-3339=seconds) [Test] [ERROR]: Command exited with code $err."
        log_cmd docker compose down
        exit "$err"
    fi
}

# Log and assign the current BACKUP_PATH to the variable named $1.
log_set() {
    echo "$(date --rfc-3339=seconds) [Test] [ set]: $1=$BACKUP_PATH"
    declare -g "$1"="$BACKUP_PATH"
}

# Sets the database `test_table`.`test_value` to $1.
db_update() {
    docker compose exec db-backup connect.sh -e 'UPDATE `test_table` SET `test_value`='"$1"
}

# Test if the `test_table`.`test_value` is set to $2 in the dump of the variable named $1.
test_backup_value() {
    zstd -cd "${!1}" | grep -Pqz 'INSERT INTO `test_table` VALUES(\n| )?\('"$2"'\);'
}

# Test if a backup becomes available in the next $1 seconds. Default is 2 seconds.
# If SUCCESS, BACKUP_PATH is set to the path of the backup that was found.
test_new_backup() {
    local i
    for ((i = 0; i <= "${1:-2}00"; i++)); do
        BACKUP_PATH="$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-$(date -Is).sql.zst"
        if test -f "$BACKUP_PATH"; then
            return 0
        else
            sleep 0.01
        fi
    done
    echo "\"$BACKUP_PATH\" does not exist."
    return 1
}

# Test if the backup from the variable named $1 exists.
test_backup_present() {
    test -f "${!1}"
}

# Test if the backup from the variable named $1 becomes unavailable in the next $2 seconds. Default is 1 second.
test_backup_pruned() {
    local i
    for ((i = 0; i <= "${2:-1}00"; i++)); do
        if test -f "${!1}"; then
            sleep 0.01
        else
            return 0
        fi
    done
    echo "\"$BACKUP_PATH\" still exists."
    return 1
}

cd "$(dirname "$0")/test" || exit
. .env
export MARIADB_DATABASE="$DB_DATABASE"
export MARIADB_USER="$DB_USER"
export MARIADB_PASSWORD="$DB_PASSWORD"
export MARIADB_HOST="db"
export BACKUP_DIR="./backup"
log_cmd "../build.sh"
log_cmd docker compose down
log_cmd sudo rm -rf backup data
log_cmd docker compose up -d
log_cmd test_new_backup 10
log_set backup00
log_cmd db_update 5
log_cmd test_backup_value backup00 0
log_cmd sleep 5
log_cmd docker compose exec db-backup backup.sh
log_cmd test_new_backup 0
log_set backup05
log_cmd test_backup_present backup00
log_cmd db_update 10
log_cmd test_backup_value backup05 5
log_cmd sleep 4
log_cmd test_new_backup
log_set backup10
log_cmd test_backup_present backup00
log_cmd test_backup_present backup05
log_cmd db_update 20
log_cmd test_backup_value backup10 10
log_cmd sleep 9
log_cmd test_new_backup
log_set backup20
log_cmd test_backup_pruned backup00 0
log_cmd test_backup_present backup05
log_cmd test_backup_present backup10
log_cmd db_update 35
log_cmd test_backup_value backup20 20
log_cmd docker compose stop db-backup
log_cmd sleep 8
log_cmd docker compose start db-backup
log_cmd test_backup_present backup05
log_cmd test_backup_present backup10
log_cmd test_backup_present backup20
log_cmd sleep 5
log_cmd test_new_backup 3
log_set backup35
log_cmd test_backup_pruned backup05 0
log_cmd test_backup_pruned backup10 0
log_cmd test_backup_present backup20
log_cmd db_update 45
log_cmd test_backup_value backup35 35
log_cmd docker compose exec db-backup restore.sh "$backup20"
log_cmd sleep 9
log_cmd test_new_backup
log_set backup45
log_cmd test_backup_pruned backup20 0
log_cmd test_backup_present backup35
log_cmd sleep 0.1
log_cmd test_backup_value backup45 20
log_cmd docker compose exec db-backup prune.sh
log_cmd test_backup_present backup35
log_cmd test_backup_present backup45
log_cmd docker compose logs db-backup
log_cmd docker compose down
log_cmd sudo rm -rf backup data
echo "Tests successful."

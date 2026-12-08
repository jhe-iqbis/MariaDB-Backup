#!/usr/bin/env bash

set -uo pipefail

# Log and execute the given command.
test_cmd() {
    echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[33mexec\e[0m]: $*"
    "$@"
    local err="$?"
    if [[ "$err" -ne 0 ]]; then
        echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[31mERROR\e[0m]: Command exited with code $err."
        exit "$err"
    fi
}

# Log and assign the current BACKUP_PATH to the variable named $1.
test_set() {
    echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[32m set\e[0m]: $1=$BACKUP_PATH"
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
        if [[ -f "$BACKUP_PATH" ]]; then
            return 0
        else
            sleep 0.01
        fi
    done
    echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[31mERROR\e[0m]: \"$BACKUP_PATH\" does not exist."
    return 1
}

# Test if the backup from the variable named $1 exists.
test_backup_present() {
    if [[ -f "${!1}" ]]; then
        return 0
    fi
    echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[31mERROR\e[0m]: \"${!1}\" does not exist."
    return 1
}

# Test if the backup from the variable named $1 becomes unavailable in the next $2 seconds. Default is 1 second.
test_backup_pruned() {
    local i
    for ((i = 0; i <= "${2:-1}00"; i++)); do
        if [[ -f "${!1}" ]]; then
            sleep 0.01
        else
            return 0
        fi
    done
    echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[31mERROR\e[0m]: \"${!1}\" still exists."
    return 1
}

cd "$(dirname "$0")/test" || exit
. .env
export MARIADB_DATABASE="$DB_DATABASE"
export MARIADB_USER="$DB_USER"
export MARIADB_PASSWORD="$DB_PASSWORD"
export MARIADB_HOST="db"
export BACKUP_DIR="./backup/db/mysql"
test_cmd "../build.sh" "$@"
test_cmd docker compose down -v
test_cmd sudo rm -rf backup data

# Stop stack on exit
cleanup_on_exit() {
    test_cmd docker compose down
}

trap cleanup_on_exit EXIT

test_cmd docker compose up -d
test_cmd test_new_backup 10
test_set backup00
test_cmd db_update 5
test_cmd test_backup_value backup00 0
test_cmd sleep 5
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd docker compose exec db-backup backup.sh
test_cmd test_new_backup 0
test_set backup05
test_cmd test_backup_present backup00
test_cmd db_update 10
test_cmd test_backup_value backup05 5
test_cmd sleep 4
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup
test_set backup10
test_cmd test_backup_present backup00
test_cmd test_backup_present backup05
test_cmd db_update 20
test_cmd test_backup_value backup10 10
test_cmd sleep 9
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup
test_set backup20
test_cmd test_backup_pruned backup00 0
test_cmd test_backup_present backup05
test_cmd test_backup_present backup10
test_cmd db_update 35
test_cmd test_backup_value backup20 20
test_cmd docker compose stop db-backup
test_cmd sleep 8
test_cmd docker compose start db-backup
test_cmd sleep 0.1
test_cmd test_backup_present backup05
test_cmd test_backup_present backup10
test_cmd test_backup_present backup20
test_cmd sleep 5
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup 3
test_set backup35
test_cmd test_backup_pruned backup05 0
test_cmd test_backup_pruned backup10 0
test_cmd test_backup_present backup20
test_cmd db_update 45
test_cmd test_backup_value backup35 35
test_cmd docker compose exec db-backup restore.sh "${backup20##*/}"
test_cmd sleep 8
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup 3
test_set backup45
test_cmd test_backup_pruned backup20 0
test_cmd test_backup_present backup35
test_cmd sleep 0.1
test_cmd test_backup_value backup45 20
test_cmd docker compose exec db-backup prune.sh
test_cmd test_backup_present backup35
test_cmd test_backup_present backup45
test_cmd docker compose kill db-backup
test_cmd sleep 8
test_cmd docker compose start db-backup
test_cmd sleep 0.1
test_cmd test_backup_present backup35
test_cmd test_backup_present backup45
test_cmd sleep 5
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup 3
test_set backup60
test_cmd test_backup_pruned backup35 0
test_cmd test_backup_present backup45
test_cmd test_backup_present backup60
test_cmd docker compose kill db-backup
test_cmd docker compose start db-backup
test_cmd sleep 9
test_cmd docker compose exec db-backup healthcheck.sh
test_cmd test_new_backup
test_set backup70
test_cmd test_backup_pruned backup45 0
test_cmd test_backup_present backup60
test_cmd test_backup_present backup70
test_cmd docker compose logs db-backup
test_cmd docker compose down -v
test_cmd sudo rm -rf backup data
echo -e "$(date --rfc-3339=seconds) [\e[34mTest\e[0m] [\e[32m OK \e[0m]: Tests successful."

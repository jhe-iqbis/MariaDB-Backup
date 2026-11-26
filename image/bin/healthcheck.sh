#!/bin/bash

set -eu

. /run/mariadb-backup.env

test -f "$BACKUP_PID_FILE"
backup_pid="$(<"$BACKUP_PID_FILE")"
kill -0 "$backup_pid"

#! /bin/bash

set -eu

. /etc/environment

test -f "$BACKUP_PID_FILE"
BACKUP_PID="$(<"$BACKUP_PID_FILE")"
test -f "/proc/$BACKUP_PID/status"


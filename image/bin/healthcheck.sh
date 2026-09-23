#!/bin/bash

set -eu

. /etc/environment

test -f "$BACKUP_PID_FILE"
backup_pid="$(<"$BACKUP_PID_FILE")"
kill -0 "$backup_pid"

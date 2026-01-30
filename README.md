# ghcr.io/jhe-iqbis/mariadb-backup

Lightweight Docker image for scheduled MariaDB backups

## Key Features

-   **Reliable Scheduled Backups**
    -   Automatically performs a backup if a scheduled backup was missed due to the service being inactive.
    -   Allows scheduling of backups during periods of low database traffic.
    -   Fully respects timezone settings, including daylight saving time adjustments.
    -   Backup scheduling logic is verified with automated test cases.
-   **Backup Retention and Pruning**
    -   Prunes old backups based on configurable retention policies.
    -   Limits the total number of retained backups by removing the oldest when the maximum is exceeded.
-   **User-Friendly Operations**  
    Provides simple scripts for common backup, restore, and maintenance tasks. See "Included Scripts" below.
-   **Lightweight and Maintainable**
    -   Compact image size (~55MB) based on Alpine Linux.
    -   Entirely implemented in Bash for ease of understanding, modification, and forking.
-   **Efficient zstd Compression**
    -   All backups are compressed using [zstd](https://facebook.github.io/zstd/) for fast and space-efficient storage.
    -   Provides rapid backup and restore performance compared to traditional gzip compression.
-   **Rapid Startup and Shutdown**
    -   Designed for quick container startup and shutdown, enabling seamless and efficient stack updates.

## Included Scripts

This image includes several scripts to simplify backup operations and container management:

### Utility Scripts

-   **backup.sh**  
    Creates a new backup immediately, using the current environment configuration. The backup is compressed with zstd and stored in the backup directory.  
    _Does not accept any arguments._
-   **connect.sh**  
    Opens an interactive MariaDB shell with the configured credentials. Use **fallback-connect.sh** instead if the configured database does not exist.  
    _All arguments are forwarded to the `mariadb` command-line client._
-   **prune.sh**  
    Prunes old backups according to the configured retention policy, removing files that exceed the age or count limits.  
    _Does not accept any arguments._
-   **restore.sh**  
    Restores the database from a specified backup file in the backup directory.  
    _Accepts a backup file path as its argument._

### Internal Scripts

-   **docker-entrypoint.sh**  
    The main entrypoint script that initializes the environment, loads secrets, and starts the container command. By default, it runs `schedule.sh`.  
    _Accepts a command and its arguments to run._
-   **schedule.sh**  
    Handles backup scheduling, ensuring backups are performed at the correct times and missed backups are handled.  
    _Does not accept any arguments._
-   **healthcheck.sh**  
    Used as a Docker healthcheck to verify that `schedule.sh` is running.  
    _Does not accept any arguments._

## License

This project is licensed under the GNU General Public License v2.0 (GPLv2).

**Notice:**  
This project contains code and documentation copied or derived from the official MariaDB Docker image (https://github.com/MariaDB/mariadb-docker), which is licensed under GPLv2. As a result, this project as a whole is distributed under the terms of the GPLv2.

See the [LICENSE](LICENSE) file for details.

## Configuration

The following environment variables can be used to configure the image. Default values are shown below:

| Variable Names                                                                          | Default Value         | Description                                                                                                                                                                                                                                                                                                                                    |
| --------------------------------------------------------------------------------------- | --------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `TZ`                                                                                    | `""` (UTC)            | Timezone to use for scheduling and timestamps (e.g. `"Europe/Berlin"` or `"America/New_York"`). See the [IANA Time Zone Database](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones) for a full list of values. For instructions on finding your system's timezone value, see below.                                                |
| `MARIADB_DATABASE` / `MYSQL_DATABASE` / `MARIADB_DATABASE_FILE` / `MYSQL_DATABASE_FILE` | _(required)_          | Name of the database to back up. Required. See [MariaDB Docker docs](https://mariadb.com/docs/server/server-management/install-and-upgrade-mariadb/installing-mariadb/binary-packages/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables) for details.              |
| `MARIADB_USER` / `MYSQL_USER` / `MARIADB_USER_FILE` / `MYSQL_USER_FILE`                 | _(required)_          | Database user with sufficient privileges. Required. See [MariaDB Docker docs](https://mariadb.com/docs/server/server-management/install-and-upgrade-mariadb/installing-mariadb/binary-packages/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables) for details.     |
| `MARIADB_PASSWORD` / `MYSQL_PASSWORD` / `MARIADB_PASSWORD_FILE` / `MYSQL_PASSWORD_FILE` | _(required)_          | Password for the database user. Required. See [MariaDB Docker docs](https://mariadb.com/docs/server/server-management/install-and-upgrade-mariadb/installing-mariadb/binary-packages/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables) for details.               |
| `MARIADB_HOST` / `MYSQL_HOST` / `MARIADB_HOST_FILE` / `MYSQL_HOST_FILE`                 | _(required)_          | Hostname or IP address of the MariaDB server. Required. See [MariaDB Docker docs](https://mariadb.com/docs/server/server-management/install-and-upgrade-mariadb/installing-mariadb/binary-packages/automated-mariadb-deployment-and-administration/docker-and-mariadb/mariadb-server-docker-official-image-environment-variables) for details. |
| `DEBUG`                                                                                 | `"false"`             | Enable debug output.                                                                                                                                                                                                                                                                                                                           |
| `MARIADB_ARGS`                                                                          | `"--skip-ssl"`        | Additional arguments passed to the `mariadb` client.                                                                                                                                                                                                                                                                                           |
| `BACKUP_DIR`                                                                            | `"/backup"`           | Directory where backups are stored inside the container.                                                                                                                                                                                                                                                                                       |
| `BACKUP_INTERVAL_SECONDS`                                                               | `"60 * 60 * 26"`      | Maximum interval between backups (in seconds).                                                                                                                                                                                                                                                                                                 |
| `BACKUP_RETRY_INTERVAL_SECONDS`                                                         | `"30"`                | Minimum duration to wait before retrying a failed backup (in seconds).                                                                                                                                                                                                                                                                         |
| `BACKUP_NEXT_DATE`                                                                      | `"tomorrow 03:00"`    | Time for the next scheduled backup (parsed by `date --date=BACKUP_NEXT_DATE`).                                                                                                                                                                                                                                                                 |
| `PRUNE_AGE_SECONDS`                                                                     | `"60 * 60 * 24 * 30"` | Maximum age for backups before pruning (in seconds).                                                                                                                                                                                                                                                                                           |
| `PRUNE_RETAIN_COUNT`                                                                    | `"64"`                | Maximum number of backups to retain.                                                                                                                                                                                                                                                                                                           |

### How to determine your system's timezone value for `TZ`

To use your local timezone, set the `TZ` environment variable to a value from the [IANA Time Zone Database](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones), such as `Europe/Berlin` or `America/New_York`.

To find your system's current timezone value:

-   On Linux, run:
    ```sh
    timedatectl | grep "Time zone"
    ```
    or
    ```sh
    cat /etc/timezone
    ```
-   On macOS, run:
    ```sh
    systemsetup -gettimezone
    ```
-   Alternatively, check the `TZ` value in your environment:
    ```sh
    echo $TZ
    ```

Set this value as the `TZ` environment variable in your container configuration.

## Example Usage

An example Docker Compose stack is included in the `example` directory of this repository, demonstrating how to run both a MariaDB container and the `mariadb-backup` image together. Refer to the files in `example/` for a quick start.

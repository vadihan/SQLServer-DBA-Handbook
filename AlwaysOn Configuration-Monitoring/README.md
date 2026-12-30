
# SQL Server Transaction Log Restore Generator

## Automated Transaction Log Restore for Large SQL Server Databases

### Overview

Initializing a SQL Server Always On Availability Group (AG) with very large databases can be a challenging and time-consuming operation, especially in mission-critical environments such as banking and financial systems.

The initialization process typically involves:

1. Taking a FULL backup on the Primary replica and restoring it on the Secondary replica using `NORECOVERY`.
2. Taking a DIFFERENTIAL backup on the Primary replica and restoring it on the Secondary replica using `NORECOVERY`.
3. Regularly taking TRANSACTION LOG backups on the Primary replica and restoring them sequentially on the Secondary replica.

### The Challenge

For very large databases, the initialization process can take several hours.

In mission-critical environments where data loss is unacceptable, transaction log backups may need to be taken at very short intervals, such as every 10 seconds or every minute.

Even with a one-minute backup interval, transaction log backup files can reach several gigabytes in size.

For example:

- Database size: 100 TB
- Differential backup restore duration: 10 hours
- Transaction log backup interval: 1 minute
- Accumulated transaction log files: Hundreds or thousands

Manually preparing and executing individual restore commands for all these files is inefficient and operationally difficult.

### The Solution

This T-SQL script scans a specified transaction log backup directory, identifies `.trn` files belonging to the target database, and generates an individual SQL Server `RESTORE LOG` command for each backup file.

The generated commands can be copied directly from the SSMS Messages window into a new query window and executed on the Secondary replica.

### Key Features

- **Automatic File Discovery:** Scans the specified transaction log backup directory.
- **Database-Specific Filtering:** Identifies transaction log backup files based on the database name and `.trn` extension.
- **Automated Restore Script Generation:** Generates individual `RESTORE LOG ... WITH NORECOVERY` commands for each backup file.
- **Resume-Friendly Execution:** If the restore process is interrupted, the generated script can be executed again. Previously restored backups may generate SQL Server messages or errors, while subsequent independent SSMS batches can continue executing.

### Usage

1. Set the database name and transaction log backup directory in the script.
2. Execute the generator script in SSMS.
3. Copy the generated SQL commands from the Messages window.
4. Paste them into a new SSMS query window connected to the Secondary replica.
5. Execute the generated restore commands.

### Requirements

- Microsoft SQL Server and SQL Server Management Studio (SSMS).
- `xp_cmdshell` enabled.
- Appropriate permissions to access the backup directory.

### Important Notes

- FULL and DIFFERENTIAL backups must already be restored.
- Transaction log backups must belong to the same valid backup chain and follow the correct LSN sequence.
- The script generates restore commands; it does not execute them.
- File ordering and restore chain validity should be verified before production use.

**Designed to reduce manual effort and simplify transaction log restore operations during large-scale SQL Server Always On Availability Group initialization.**

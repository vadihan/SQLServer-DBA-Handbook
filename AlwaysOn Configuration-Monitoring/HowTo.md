# How To: Restore Transaction Log Backups to a Secondary Replica

## Overview

This guide explains how to generate and execute SQL Server transaction log restore commands for a secondary replica.

The process scans a specified backup directory, identifies the relevant `.trn` files, sorts them, and generates `RESTORE LOG` commands. The generated commands are then executed manually in SQL Server Management Studio (SSMS).

> **Important:** The generator creates the restore commands; it does not execute the restore operations.

## Workflow

```mermaid
flowchart TD
    A["1. Prepare backup directory"] --> B["2. Specify backup directory path"]
    B --> C["3. Generate RESTORE LOG commands"]
    C --> D["4. Copy generated SQL script"]
    D --> E["5. Execute RESTORE commands"]
    E --> F{"Execution interrupted?"}
    F -- "Yes" --> G["Execute the generated commands again"]
    G --> H["Previously restored files return 'already restored' messages"]
    H --> I["Continue with remaining log backups"]
    F -- "No" --> J["6. Complete the restore process"]
```

## Usage

### Step 1 – Prepare Transaction Log Backup Files

Copy all transaction log backup files generated after the last restored differential backup into a dedicated directory.

Example directory:

```text
D:\SQLBackups\TransactionLogs\
    DatabaseName_001.trn
    DatabaseName_002.trn
    DatabaseName_003.trn
    DatabaseName_004.trn
    ...
```

### Step 2 – Configure the Script

Open the SQL script in SQL Server Management Studio (SSMS).

Update the following variables with your database name and backup directory:

```sql
SET @dbName = 'YourDatabaseName';
SET @backupPath = 'D:\SQLBackups\TransactionLogs\YourBackupFileLocation';
```

### Step 3 – Generate Restore Commands

Execute the generator script.

The script scans the specified directory and identifies files matching these criteria:

- The `.TRN` extension.
- The specified database name prefix.

The matching transaction log backup files are sorted and used to generate the restore commands.

### Step 4 – Execute the Generated SQL Commands

The generated commands are displayed in the SSMS **Messages** window.

Copy the output, paste it into a new SSMS query window connected to the secondary replica, and execute it.

Example generated commands:

```sql
RESTORE LOG [YourDatabaseName]
FROM DISK = N'D:\SQLBackups\TransactionLogs\DatabaseName_001.trn'
WITH NORECOVERY;
GO

RESTORE LOG [YourDatabaseName]
FROM DISK = N'D:\SQLBackups\TransactionLogs\DatabaseName_002.trn'
WITH NORECOVERY;
GO

RESTORE LOG [YourDatabaseName]
FROM DISK = N'D:\SQLBackups\TransactionLogs\DatabaseName_003.trn'
WITH NORECOVERY;
GO
```

### Step 5 – Complete the Restore Process

After all required transaction log backups have been successfully restored, proceed with the appropriate Always On Availability Group database-joining procedure.

## Requirements

- Microsoft SQL Server.
- SQL Server Management Studio (SSMS).
- `xp_cmdshell` enabled.
- Appropriate permissions to execute `xp_cmdshell` and access the backup directory.
- Access to the transaction log backup files.

## Important Notes

- The FULL and DIFFERENTIAL backups must already have been restored before applying the corresponding transaction log backups.
- Transaction log backups must belong to the same valid backup chain and must be restored in the correct LSN sequence.
- The backup directory should contain the relevant transaction log backup files for the target database.
- The generator creates restore commands; it does not execute the restore operations itself.
- Verify the generated command sequence before executing it in a production environment.
- `WITH NORECOVERY` keeps the database in the restoring state. Do not recover the database until all required transaction log backups have been applied.
- This utility does not independently validate transaction log LSN continuity.

## Related Files

- `SQL-Commands.sql` – SQL script used to generate the transaction log restore commands.

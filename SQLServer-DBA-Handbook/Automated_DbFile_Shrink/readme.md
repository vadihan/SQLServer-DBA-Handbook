# Automatic Database File Shrinking Process

### Overview

A controlled and automated SQL Server database file shrinking process using a stored procedure.

Instead of manually executing `DBCC SHRINKFILE` repeatedly, this script performs shrinking operations in configurable batches and logs the execution details.

### Key Features

- Configurable shrink amount per batch.
- Configurable waiting time between operations.
- Configurable maximum execution duration.
- Target free space threshold.
- Execution logging for monitoring the process.
- Print or execute mode.

### Files

- `AutomaticShrinkingProcess.sql` – SQL script containing the logging table, stored procedure, and execution example.
- `HOWTO.md` – Setup and usage instructions.

**Note:** Database shrinking can cause index fragmentation and performance degradation. Use this script only when there is a justified space reclamation requirement, and evaluate the impact before production execution.


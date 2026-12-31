# Explanation: Why a SQL Server Transaction Log Does Not Shrink

## 1. Understand truncation versus shrinking

SQL Server writes transaction log records sequentially into a logical log that is made up of virtual log files (VLFs).

**Truncation** makes inactive VLFs available for reuse. It does not reduce the physical `.ldf` file.

**Shrink** removes inactive VLFs from the physical end of the log file. It cannot remove active VLFs, and it cannot necessarily reach the requested target size.

Therefore, these are separate questions:

1. Why is SQL Server not reusing log space?
2. Is there enough inactive space at the physical end of the file for shrink to remove?

A database can have a large physical log file and very little active log. Conversely, it can have a large amount of active log and no useful space to shrink.

## 2. Interpret `sys.databases.log_reuse_wait_desc`

The value is a current diagnostic clue, not a complete root-cause report. Re-check it after resolving a condition because the value can change.

| Value | Meaning | What to investigate / action |
|---|---|---|
| `NOTHING` | There are reusable VLFs. | Truncation is not currently held up. Inspect active VLF placement near the end of the file, then consider a controlled shrink if genuinely needed. |
| `CHECKPOINT` | A checkpoint has not occurred since the last truncation, or the log head has not moved beyond a VLF. | Allow/perform a checkpoint where appropriate; inspect long-running transactions and I/O/checkpoint health if it persists. |
| `LOG_BACKUP` | A transaction log backup is required before log space can be reused. | Take a regular log backup to the established backup destination. Keep the log backup chain. A copy-only log backup does not truncate the log. |
| `ACTIVE_BACKUP_OR_RESTORE` | A data backup or restore operation is active. | Identify the operation and allow it to complete. Investigate a stalled operation; do not cancel it casually. |
| `ACTIVE_TRANSACTION` | An active transaction is holding the log. | Use `DBCC OPENTRAN` and transaction/session DMVs. Have the application complete or safely roll back the transaction. A rollback can take time. |
| `DATABASE_MIRRORING` | Database mirroring is holding log reuse. | Check mirroring role/state, partner connectivity, and send/synchronization health. |
| `REPLICATION` | Replication has not consumed required log records. | Check Log Reader Agent, SQL Server Agent jobs, Distributor connectivity, and replication latency. Do not force-mark transactions as delivered. |
| `DATABASE_SNAPSHOT_CREATION` | Database snapshot creation is in progress. | Let the snapshot operation complete; investigate the operation if it is stalled. |
| `LOG_SCAN` | A log scan consumer is holding log reuse. | Investigate the applicable log consumer, such as CDC or replication-related processing, and its errors/backlog. |
| `AVAILABILITY_REPLICA` | An Availability Group replica has not received or hardened required log records. | Check replica connectivity, synchronization health, log-send queue, and send rate. |
| `OLDEST_PAGE` | The oldest page/checkpoint-related condition is holding log truncation. | Investigate checkpoint progress, I/O latency, and database workload. Do not assume shrink or a recovery-model change is the fix. |
| `XTP_CHECKPOINT` | In-Memory OLTP checkpoint activity is holding log reuse. | Check memory-optimized filegroup/checkpoint activity and storage/I/O health. |
| `SLOG_SCAN` | ADR secondary-log (sLog) scanning is holding log reuse. | On SQL Server versions with ADR, inspect long-running transactions, ADR/PVS cleanup, and I/O. |
| `OTHER_TRANSIENT` | A transient internal condition is temporarily holding log reuse. | Recheck after a short interval and correlate with workload/engine activity. If persistent, collect diagnostics and investigate the workload/version. |

The set of values can vary by SQL Server version. Use the Microsoft documentation for the version being investigated.

## 3. Recovery model considerations

### SIMPLE

Log truncation normally occurs after a checkpoint, subject to other reuse blockers. Transaction log backups are not supported in SIMPLE recovery.

### FULL

Regular transaction log backups are required to make inactive log space reusable (subject to other blockers). A full database backup alone does not replace regular log backups.

### BULK_LOGGED

Like FULL, it requires transaction log backups. Bulk-logged operations can affect point-in-time restore options for the backup interval containing those operations.

Do not switch recovery model simply to shrink a file. A change from FULL to SIMPLE breaks the log backup chain; returning to FULL requires a new data backup to start a new log backup chain.

## 4. Why shrink may still fail after truncation

Shrink removes inactive VLFs from the physical end of the log. If the end of the file contains active VLFs, shrink cannot remove them even if there is reusable space earlier in the file.

Use `sys.dm_db_log_info` to inspect VLF positions and active status. A subsequent log backup/checkpoint may move the logical log head and make additional VLFs reusable; then retrying a controlled shrink may produce a different result.

Do not repeatedly loop shrink commands. Diagnose the VLF layout and the reason for active log records first.


To test the observation responsibly:

1. Capture `log_reuse_wait_desc`, `sys.dm_db_log_stats`, and VLF details.
2. Record the time and workload.
3. Do not run `FREEPROCCACHE` on production solely for this test.
4. In an isolated test environment, compare before/after measurements.
5. Check whether the reuse wait changed and whether active VLF placement changed.
6. Remember that clearing the plan cache can cause widespread recompilation and CPU pressure.

## 6. Right-sizing after the incident

After resolving the blocker:

- Estimate the log size required by normal peak workload, maintenance, and recovery operations.
- Pre-size the log to a realistic size.
- Configure a fixed-size autogrowth increment (MB), not a percentage.
- Keep sufficient disk capacity and monitor log usage.
- Maintain a log backup schedule for FULL/BULK_LOGGED recovery.
- Avoid routine shrink-and-regrow cycles.

A log file that grows to a predictable size during normal business operations should generally remain sized for that workload.

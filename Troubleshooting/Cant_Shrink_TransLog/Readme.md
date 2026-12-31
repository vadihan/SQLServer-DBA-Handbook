# SQL Server Transaction Log File Does Not Shrink

A practical DBA troubleshooting guide for SQL Server databases where the transaction log (`.ldf`) remains large after running `DBCC SHRINKFILE`.

## Problem

A transaction log file has grown significantly, but a shrink operation does not reduce its physical size as expected.

The key is to distinguish two different operations:

- **Log truncation** makes inactive virtual log files (VLFs) reusable inside the existing log file.
- **Log shrinking** removes inactive VLFs from the physical end of the log file and returns that space to the operating system.

A successful log backup or checkpoint may permit truncation, but it does not automatically reduce the physical `.ldf` size. Shrink can only remove inactive VLFs located at the end of the file.

## Recommended troubleshooting sequence

1. **Confirm the database and recovery model.** Do not change `FULL` to `SIMPLE` just to make a log file shrink.
2. **Check `sys.databases.log_reuse_wait_desc`.** This identifies the current reason SQL Server cannot reuse log space.
3. **Measure log usage.** Compare physical file size with active log size; a large file is not necessarily a currently full log.
4. **Investigate the reported wait.** Check open transactions, log backups, backup/restore activity, Availability Groups, mirroring, replication, CDC/log scanning, ADR, and checkpoint activity as applicable.
5. **Resolve the cause safely.** For example, resume the log backup chain, complete or roll back the responsible transaction, or restore replica/agent health.
6. **Re-check truncation and VLFs.** Use `sys.dm_db_log_stats` and `sys.dm_db_log_info` where supported.
7. **Shrink only if there is a genuine one-time need.** Choose a realistic target size based on normal workload and recovery requirements.
8. **Set sensible file growth.** Prefer a fixed MB growth increment over percentage growth, and pre-size the log for normal workload.
9. **Monitor after the change.** Ensure the file does not repeatedly grow back to its previous size.

See [EXPLANATION.md](EXPLANATION.md) for the wait reasons and [SQL-Commands.sql](SQL-Commands.sql) for diagnostic queries.

## Quick diagnostic

Run in the database context:

```sql
SELECT
    d.name,
    d.recovery_model_desc,
    d.log_reuse_wait_desc
FROM sys.databases AS d
WHERE d.database_id = DB_ID();
```

Then inspect log usage:

```sql
SELECT
    total_log_size_mb,
    active_log_size_mb,
    active_vlf_count,
    total_vlf_count,
    log_truncation_holdup_reason
FROM sys.dm_db_log_stats(DB_ID());
```

## Important: `DBCC FREEPROCCACHE`

`DBCC FREEPROCCACHE` clears cached execution plans. It is **not** a transaction-log truncation command and does not directly mark VLFs inactive or shrink an `.ldf` file.

If a shrink appears to work after `FREEPROCCACHE`, treat that as an observed correlation, not proof of causation. Other events may have occurred at the same time (for example, a log backup, checkpoint, transaction completion, or replica catch-up). Capture `log_reuse_wait_desc`, log usage, and VLF state immediately before and after each test.

Do not run a global `DBCC FREEPROCCACHE` in production merely to shrink a log. Clearing the plan cache can cause widespread recompilation and a temporary CPU/performance impact.

## Safety notes

- Do not switch a `FULL` recovery database to `SIMPLE` unless the recovery strategy has explicitly been changed and the consequences are understood. Switching recovery models can break the log backup chain.
- Do not delete, rename, or detach the `.ldf` file to solve a log-space issue.
- Do not use undocumented procedures such as `sp_repldone` to force log reuse.
- Do not kill a session until its transaction, application owner, rollback impact, and business effect are understood.
- Shrinking a log that is expected to grow again is usually counterproductive. Right-size it for the workload instead.
- Take and verify appropriate backups before maintenance that changes file layout.

## Compatibility

The main diagnostics use SQL Server catalog views and DMVs. Some DMVs have version/service-pack requirements:

- `sys.dm_db_log_stats` and `sys.dm_db_log_info` are available on supported SQL Server versions beginning with SQL Server 2016 SP2 (and later releases).
- ADR/PVS diagnostics are relevant to SQL Server 2019 and later.
- Always On and replication queries apply only when those features are configured.


/*
    SQL Server Transaction Log Shrink Troubleshooting
    --------------------------------------------------
    Run this script in the target database context.
    Replace [YourDatabase] and logical file names where indicated.

    Read-only diagnostics are separated from optional maintenance commands.
    Do not execute the optional commands blindly in production.
*/

USE [YourDatabase];
GO

SET NOCOUNT ON;

-------------------------------------------------------------------------------
-- 1. Database state and current log reuse wait
-------------------------------------------------------------------------------
SELECT
    d.name AS database_name,
    d.state_desc,
    d.recovery_model_desc,
    d.log_reuse_wait,
    d.log_reuse_wait_desc,
    d.is_auto_shrink_on
FROM sys.databases AS d
WHERE d.database_id = DB_ID();
GO

-------------------------------------------------------------------------------
-- 2. Physical log file size and growth configuration
-------------------------------------------------------------------------------
SELECT
    DB_NAME() AS database_name,
    mf.name AS logical_file_name,
    mf.physical_name,
    CAST(mf.size / 128.0 AS decimal(18,2)) AS file_size_mb,
    CASE
        WHEN mf.is_percent_growth = 1
            THEN CONCAT(mf.growth, '%')
        ELSE CONCAT(CAST(mf.growth / 128.0 AS decimal(18,2)), ' MB')
    END AS file_growth,
    CASE
        WHEN mf.max_size = -1 THEN 'UNLIMITED'
        ELSE CONCAT(CAST(mf.max_size / 128.0 AS decimal(18,2)), ' MB')
    END AS max_size
FROM sys.database_files AS mf
WHERE mf.type_desc = 'LOG';
GO

-------------------------------------------------------------------------------
-- 3. Log space usage
-------------------------------------------------------------------------------
SELECT
    DB_NAME() AS database_name,
    total_log_size_in_bytes / 1024.0 / 1024.0 AS total_log_size_mb,
    used_log_space_in_bytes / 1024.0 / 1024.0 AS used_log_space_mb,
    used_log_space_in_percent
FROM sys.dm_db_log_space_usage;
GO

-------------------------------------------------------------------------------
-- 4. Detailed log statistics
--    Requires a SQL Server version that supports sys.dm_db_log_stats.
-------------------------------------------------------------------------------
SELECT
    total_log_size_mb,
    active_log_size_mb,
    active_vlf_count,
    total_vlf_count,
    log_truncation_holdup_reason,
    log_backup_time,
    log_since_last_log_backup_mb,
    log_checkpoint_lsn,
    log_recovery_lsn
FROM sys.dm_db_log_stats(DB_ID());
GO

-------------------------------------------------------------------------------
-- 5. VLF layout
--    Active VLFs near the physical end of the file can prevent shrink
--    from reaching the requested target.
-------------------------------------------------------------------------------
SELECT
    file_id,
    vlf_begin_offset / 1024.0 / 1024.0 AS vlf_start_mb,
    vlf_size_mb,
    vlf_sequence_number,
    vlf_active,
    vlf_status
FROM sys.dm_db_log_info(DB_ID())
ORDER BY file_id, vlf_begin_offset;
GO

-------------------------------------------------------------------------------
-- 6. Oldest active transaction
-------------------------------------------------------------------------------
DBCC OPENTRAN;
GO

-------------------------------------------------------------------------------
-- 7. Active transactions associated with this database
-------------------------------------------------------------------------------
SELECT
    DB_NAME(dbt.database_id) AS database_name,
    at.transaction_id,
    at.name AS transaction_name,
    at.transaction_begin_time,
    DATEDIFF(MINUTE, at.transaction_begin_time, SYSDATETIME())
        AS transaction_age_minutes,
    at.transaction_state,
    st.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    r.status AS request_status,
    r.command AS request_command,
    r.wait_type,
    r.blocking_session_id
FROM sys.dm_tran_database_transactions AS dbt
JOIN sys.dm_tran_active_transactions AS at
    ON at.transaction_id = dbt.transaction_id
LEFT JOIN sys.dm_tran_session_transactions AS st
    ON st.transaction_id = at.transaction_id
LEFT JOIN sys.dm_exec_sessions AS s
    ON s.session_id = st.session_id
LEFT JOIN sys.dm_exec_requests AS r
    ON r.session_id = st.session_id
WHERE dbt.database_id = DB_ID()
ORDER BY at.transaction_begin_time;
GO

-------------------------------------------------------------------------------
-- 8. Recent transaction log backup history
-------------------------------------------------------------------------------
SELECT TOP (30)
    bs.backup_start_date,
    bs.backup_finish_date,
    bs.type AS backup_type, -- L = log, D = full, I = differential
    bs.is_copy_only,
    bs.backup_size / 1024.0 / 1024.0 AS backup_size_mb,
    bmf.physical_device_name
FROM msdb.dbo.backupset AS bs
LEFT JOIN msdb.dbo.backupmediafamily AS bmf
    ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = DB_NAME()
ORDER BY bs.backup_start_date DESC;
GO

-------------------------------------------------------------------------------
-- 9. Backup / restore requests currently running on this instance
-------------------------------------------------------------------------------
SELECT
    r.session_id,
    r.command,
    r.status,
    r.percent_complete,
    r.start_time,
    r.estimated_completion_time / 1000.0 / 60.0
        AS estimated_remaining_minutes
FROM sys.dm_exec_requests AS r
WHERE r.command LIKE '%BACKUP%'
   OR r.command LIKE '%RESTORE%'
ORDER BY r.start_time;
GO

-------------------------------------------------------------------------------
-- 10. Availability Group state (returns rows only when applicable)
-------------------------------------------------------------------------------
SELECT
    ar.replica_server_name,
    drs.database_id,
    drs.is_local,
    drs.synchronization_state_desc,
    drs.synchronization_health_desc,
    drs.log_send_queue_size,
    drs.log_send_rate,
    drs.redo_queue_size,
    drs.redo_rate
FROM sys.dm_hadr_database_replica_states AS drs
JOIN sys.availability_replicas AS ar
    ON ar.replica_id = drs.replica_id
WHERE drs.database_id = DB_ID();
GO

-------------------------------------------------------------------------------
-- 11. ADR / Persistent Version Store diagnostics (SQL Server 2019+)
--     Run this section only on SQL Server 2019 or later.
-------------------------------------------------------------------------------
/*
SELECT
    name,
    is_accelerated_database_recovery_on
FROM sys.databases
WHERE database_id = DB_ID();
GO

SELECT
    DB_NAME(database_id) AS database_name,
    *
FROM sys.dm_tran_persistent_version_store_stats
WHERE database_id = DB_ID();
GO
*/

-------------------------------------------------------------------------------
-- 12. Optional actions - execute only after diagnosing the cause
-------------------------------------------------------------------------------

/*
-- SIMPLE recovery: checkpoint may allow log truncation if no other blocker.
CHECKPOINT;
GO

-- FULL / BULK_LOGGED recovery: take a regular log backup to the approved
-- backup location. Do not use COPY_ONLY if the goal is log truncation.
BACKUP LOG [YourDatabase]
TO DISK = N'X:\SQLBackups\YourDatabase_Log.trn'
WITH COMPRESSION, STATS = 10;
GO

-- Re-check log_reuse_wait_desc, log statistics, and VLF layout after
-- resolving the blocker and performing the required backup/checkpoint.

-- Shrink using the actual logical log file name discovered in section 2.
-- Choose a realistic target size in MB; do not blindly use 1 MB or 1024 MB.
DBCC SHRINKFILE (N'YourDatabase_Log', 4096);
GO

-- Verify the physical file size again using section 2.
*/

-------------------------------------------------------------------------------
-- 13. FREEPROCCACHE observation - NOT a recommended log maintenance action
-------------------------------------------------------------------------------

/*
    DBCC FREEPROCCACHE clears cached execution plans. It does not truncate
    the transaction log, perform a log backup, checkpoint the database,
    or deactivate VLFs.

    Do not run this globally in production to try to shrink a log file.
    It can cause widespread recompilation and CPU/performance impact.

    If investigating an observation in an isolated test environment:
      1. Capture sections 1, 3, 4, and 5 before the test.
      2. Record the exact time and workload.
      3. Run the test only with an approved change/test plan.
      4. Capture the same diagnostics afterward.
      5. Compare log_reuse_wait_desc, active log size, and VLF placement.
*/

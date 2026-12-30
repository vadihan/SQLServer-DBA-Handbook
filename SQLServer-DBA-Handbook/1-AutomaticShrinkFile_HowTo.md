# How to Use – Automatic Database File Shrinking

## Step 1 – Execute the SQL Script

Execute `AutomaticShrinkingProcess.sql` in SSMS.

The script creates:

- `LogTbl_ShrinkFileOperation` – Stores execution details.
- `DBFileShrink` – Stored procedure responsible for the shrinking process.

Both objects are created in the `DBAHandBook` database.

## Step 2 – Configure Parameters

Update the execution parameters according to your requirements.

| Parameter | Description |
|---|---|
| `@DbName` | Target database name |
| `@FileName` | Database file logical name |
| `@WaitingDurationSecond` | Waiting time between batches |
| `@DurationOfOperationHR` | Maximum operation duration in hours |
| `@TargetEmptySpaceMB` | Target free space in MB |
| `@ShrinkAmountMB` | Shrink amount per batch in MB |
| `@Exec_Print` | 0 = Print mode, 1 = Execute mode |

## Step 3 – Execute the Procedure

Example:

```sql
EXEC [DBAHandBook]..[DBFileShrink]
    @DbName = 'TestDb',
    @FileName = 'TestDb2',
    @WaitingDurationSecond = 180,
    @DurationOfOperationHR = 2,
    @TargetEmptySpaceMB = 20000,
    @ShrinkAmountMB = 1000,
    @Exec_Print = 1;
```

## Step 4 – Monitor Execution

Review the operation history:

```sql
SELECT *
FROM LogTbl_ShrinkFileOperation
ORDER BY LogTime;
```

The log table stores operation timestamps, database and file names, file sizes, target free space, and process stage.

## Important Notes

- Verify the database and logical file names before execution.
- Start with print mode to inspect the generated shrink command.
- Print mode currently prints the first generated command and exits; it does not generate the entire execution sequence.
- Execute mode performs repeated shrink operations until the target free space is reached or the configured duration expires.
- Test thoroughly before production use.
- Database shrinking can cause index fragmentation and additional I/O overhead. Avoid routine shrinking unless there is a justified requirement.

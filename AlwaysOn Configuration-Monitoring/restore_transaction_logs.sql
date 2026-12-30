DECLARE @dbName sysname
DECLARE @backupPath NVARCHAR(500)
DECLARE @cmd NVARCHAR(500)
DECLARE @fileList TABLE (backupFile NVARCHAR(255))
DECLARE @lastFullBackup NVARCHAR(500)
DECLARE @lastDiffBackup NVARCHAR(500)
DECLARE @backupFile NVARCHAR(500)
 
-- 2 - Initialize variables
SET @dbName = 'type_db_name'
SET @backupPath = 'type_transaction_log_file_path'

-- 3 - get list of files
SET @cmd = 'DIR /b /O:D ' + @backupPath
 
INSERT INTO @fileList(backupFile)
EXEC master.sys.xp_cmdshell @cmd
 
  
--select * from @fileList
 
DECLARE backupFiles CURSOR FOR 
   SELECT backupFile 
   FROM @fileList
   WHERE backupFile LIKE '%.TRN' 		-- if the extension of transaction backup files are different from TRN, type your extension name
   AND backupFile LIKE @dbName + '%'
--   AND backupFile > @lastDiffBackup
 
OPEN backupFiles 
 
-- Loop through all the files for the database 
FETCH NEXT FROM backupFiles INTO @backupFile 
 
WHILE @@FETCH_STATUS = 0 
BEGIN 
   SET @cmd = 'RESTORE LOG ' + @dbName + ' FROM DISK = ''' 
       + @backupPath + @backupFile + ''' WITH NORECOVERY' + '
GO'
   PRINT @cmd
   FETCH NEXT FROM backupFiles INTO @backupFile 
END
 
CLOSE backupFiles 
DEALLOCATE backupFiles 
 
 
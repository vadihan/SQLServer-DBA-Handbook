USE [DBAHandBook]
GO



-- Step-1 : create table for logging

CREATE TABLE LogTbl_ShrinkFileOperation
(
LogTime datetime,
DBName varchar(200),
FileName varchar(200),
ProcessEndDate  datetime, 
CurrentFileSizeMB bigint,
TargetEmptySpaceMB bigint,
FreeSpaceMB bigint,
ProcessStage varchar(20),
Exec_Print bit 
)

GO



-- Step-2 :  create procedure to automatize shrink operation

CREATE PROCEDURE [DBFileShrink]   
       
  @DbName varchar(200),        
  @FileName varchar(200),    
  @WaitingDurationSecond int = 300,          
  @DurationOfOperationHR int = 3,          
  @TargetEmptySpaceMB int ,          
  @ShrinkAmountMB int = 250,          
  @Exec_Print bit = 0   	--  IF @Exec_Print = 0   print else execute
   
AS  
  
BEGIN          
  DECLARE @execStatement nvarchar(max) 
  DECLARE @FreeSpaceMB bigint          
  DECLARE @SqlStatment AS nvarchar(1000)   
  DECLARE @CurrentFileSizeMB int     
   
  DECLARE @ProcessEndDate datetime = dateadd(hour, @DurationOfOperationHR, getdate() )               
  DECLARE @WaitDurationForDelay varchar(12) = convert(char(8),dateadd(second,@WaitingDurationSecond,0),108)           
          
  SELECT   @CurrentFileSizeMB =  size/128.0  FROM sys.master_files  WHERE DB_NAME(database_id) = @DbName  And [name] = @FileName          
  
  SET @SqlStatment =  'USE [' + @DbName +  ']; SELECT  @Result= (a.size - fileproperty(a.NAME, ''SpaceUsed'')) / 128 FROM sys.master_files a    
  WHERE DB_NAME(database_id) = ''' + @DbName +'''  And [name] = ''' + @FileName +''';';  
  
  EXEC sp_executesql @SqlStatment , N'@Result bigint OUTPUT' , @Result = @FreeSpaceMB OUTPUT  
  
  insert into LogTbl_ShrinkFileOperation values (getdate(), @DbName, @FileName , @ProcessEndDate,  @CurrentFileSizeMB, 
  @TargetEmptySpaceMB, @FreeSpaceMB, 'START', @Exec_Print)


  WHILE (getdate() < @ProcessEndDate AND @FreeSpaceMB > @TargetEmptySpaceMB )         
  BEGIN          
         
     SELECT   @CurrentFileSizeMB =  size/128.0  FROM sys.master_files WHERE DB_NAME(database_id) = @DbName  And [name] = @FileName           
          
     SELECT @execStatement  = '          
     USE [' + @DbName + ']  ;        
           
     DBCC SHRINKFILE (N'''+ @FileName +''', '+ CAST((@CurrentFileSizeMB - @ShrinkAmountMB) AS varchar(50)) +' )         
     WAITFOR DELAY ''' + @WaitDurationForDelay + ''''          
          
  insert into LogTbl_ShrinkFileOperation values (getdate(), @DbName, @FileName , @ProcessEndDate,  @CurrentFileSizeMB, 
  @TargetEmptySpaceMB, @FreeSpaceMB, 'START', @Exec_Print)

   IF @Exec_Print = 0          
   BEGIN          
       PRINT @execStatement          
       RETURN          
   END                   
   ELSE           
   BEGIN          
       EXEC (@execStatement)   
   END          
          
        
   -- SELECT  @FreeSpaceMB = (a.size - fileproperty(a.NAME, 'SpaceUsed')) / 128 FROM sys.master_files a WHERE DB_NAME(database_id) = @DbName  And [name] = @FileName         
  
    SET @SqlStatment =  ' USE [' + @DbName + ']; SELECT  @Result= (a.size - fileproperty(a.NAME, ''SpaceUsed'')) / 128 FROM sys.master_files a    
    WHERE DB_NAME(database_id) = ''' + @DbName +'''  And [name] = ''' + @FileName +''';';  
  
    EXEC sp_executesql @SqlStatment , N'@Result bigint OUTPUT' , @Result = @FreeSpaceMB OUTPUT        
        
    print ('Current size: ' + CAST(@CurrentFileSizeMB AS varchar(20)))          
  
 END    
 
  insert into LogTbl_ShrinkFileOperation values (getdate(), @DbName, @FileName , @ProcessEndDate,  @CurrentFileSizeMB, 
  @TargetEmptySpaceMB, @FreeSpaceMB, 'END', @Exec_Print)
          
END 
GO


-- Step-3 :  execute procedure to operate shrink process


EXEC  [DBAHandBook]..[DBFileShrink]  
 @DbName  = 'TestDb', -- name of db
 @FileName  = 'TestDb2', -- name of file to shrink
 @WaitingDurationSecond  = 180, -- how many seconds to wait between batches
 @DurationOfOperationHR  = 2, -- how long to keep the process ongoing, will terminate if this time elapses even if target size not reached
 @TargetEmptySpaceMB  = 20000, -- empty space size should be shrunk to
 @ShrinkAmountMB  = 1000, -- how much to shrink the file in 1 batch
 @Exec_Print  = 0 -- whether to print intial shrink command or execute



-- Step-4 :  check log table to monitor shrink process


select * from LogTbl_ShrinkFileOperation order by 1

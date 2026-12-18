/*
    Orphaned SQL users across user databases

    Purpose
    Inventory instance-authenticated SQL users whose SID has no matching
    server login. Return a reviewable DROP USER command for each result.

    Usage
    1. Connect to the intended SQL Server instance in SSMS.
    2. Run the script with sufficient metadata visibility for all target
       databases and server logins.
    3. Review the report and any scan errors in the second result set.
    4. Copy only approved DropStatement cells without column headers.
       Each command includes its database context.

    The script never executes DROP USER. A missing login can be a
    mapping issue. Consider ALTER USER ... WITH LOGIN when access is
    still required. Users owning schemas may need ownership transferred
    before removal.

    Scope
    Online, accessible, non-system databases, excluding distribution
    and database snapshots. Contained users and Windows identities
    are outside this SQL-login orphan check.
*/
SET NOCOUNT ON;

DROP TABLE IF EXISTS #OrphanScanReport;
DROP TABLE IF EXISTS #OrphanScanErrors;

CREATE TABLE #OrphanScanReport
(
    DatabaseName  sysname       NOT NULL,
    UserName      sysname       NOT NULL,
    UserSid       varbinary(85) NULL,
    DropStatement nvarchar(max) NOT NULL
);

CREATE TABLE #OrphanScanErrors
(
    DatabaseName sysname        NOT NULL,
    ErrorNumber  int            NOT NULL,
    ErrorMessage nvarchar(4000) NOT NULL
);

DECLARE @DatabaseName sysname;
DECLARE @Statement nvarchar(max);

-- Each database is scanned separately so a failure can be recorded
-- without discarding results from the remaining databases.
DECLARE database_scan CURSOR LOCAL FAST_FORWARD FOR
    SELECT name
    FROM sys.databases
    WHERE database_id > 4
      AND name <> N'distribution'
      AND state_desc = N'ONLINE'
      AND source_database_id IS NULL
      AND HAS_DBACCESS(name) = 1
    ORDER BY name;

OPEN database_scan;
FETCH NEXT FROM database_scan INTO @DatabaseName;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Quote database and user identifiers, including names containing ].
    SET @Statement = N'USE ' + QUOTENAME(@DatabaseName) + N';
        INSERT INTO #OrphanScanReport
            (DatabaseName, UserName, UserSid, DropStatement)
        SELECT
            DB_NAME(),
            dp.name,
            dp.sid,
            N''USE '' + QUOTENAME(DB_NAME()) + N''; DROP USER ''
                + QUOTENAME(dp.name) + N'';''
        FROM sys.database_principals AS dp
        WHERE dp.type = ''S''
          AND dp.authentication_type_desc = ''INSTANCE''
          AND NOT EXISTS
          (
              SELECT 1
              FROM sys.server_principals AS sp
              WHERE sp.sid = dp.sid
          );';

    BEGIN TRY
        EXEC sys.sp_executesql @Statement;
    END TRY
    BEGIN CATCH
        INSERT INTO #OrphanScanErrors (DatabaseName, ErrorNumber, ErrorMessage)
        VALUES (@DatabaseName, ERROR_NUMBER(), ERROR_MESSAGE());
    END CATCH;

    FETCH NEXT FROM database_scan INTO @DatabaseName;
END;

CLOSE database_scan;
DEALLOCATE database_scan;

SELECT DatabaseName, UserName AS OrphanedUser, UserSid, DropStatement
FROM #OrphanScanReport
ORDER BY DatabaseName, UserName;

-- Review this result set for databases that could not be scanned.
SELECT DatabaseName, ErrorNumber, ErrorMessage
FROM #OrphanScanErrors
ORDER BY DatabaseName;

DROP TABLE #OrphanScanReport;
DROP TABLE #OrphanScanErrors;

/*
    Find orphaned SQL Server database users

    Usage
    1. Select the target user database in SSMS.
    2. Run this query to list instance-authenticated users whose SID
       has no matching server login.
    3. Review the results and select only the DropStatement cells
       for users that have been approved for removal.
    4. Copy the selected cells without headers into a new query
       window connected to the same database. Review before running.

    This query generates statements only. It does not remove users.
    Run with sufficient permissions to see database users and server
    logins. Limited metadata visibility can affect the results.

    If a user still needs access, consider mapping the user to the
    correct existing login with ALTER USER ... WITH LOGIN instead.
    A user that owns a schema may require ownership transfer before
    DROP USER can succeed.
*/

-- Select the target database in SSMS or uncomment and edit this line.
-- USE [YourDatabase];
-- GO

SELECT
    DB_NAME() AS DatabaseName,
    dp.name AS OrphanedUser,
    'DROP USER ' + QUOTENAME(dp.name) + ';' AS DropStatement
FROM sys.database_principals AS dp
LEFT JOIN sys.server_principals AS sp
    ON dp.sid = sp.sid
WHERE sp.sid IS NULL
  AND dp.authentication_type_desc = 'INSTANCE'
  AND dp.type = 'S'
ORDER BY dp.name;

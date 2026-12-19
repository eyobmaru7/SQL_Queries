# SQL_Queries
SQL statements

        Report_Orphaned_Users_AllDatabases.sql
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

        USP_GET_OBJECT_PERMISSION
STEP 1: Execute this script to create the SP in DB
--   a) USE DB Name
--   b) Paste script (in SSMS)
--   c) Execute code (that will create the SP in db)
-- STEP 2: Execute the stored procedure
-- View output
-- STEP 3: Save the output
-- execute the out
-- run this script from the user database
-- exec usp_get_object_permissions
-- drop proc usp_get_object_permissions
-- go

-- This will create the sp in the DB

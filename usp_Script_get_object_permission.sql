/****** Permission inventory and security reconstruction: dbo.usp_ScriptDatabaseSecurity ******/
-- Installation and usage
-- 1. Select the intended user database in SSMS.
-- 2. Run the definition below to create the procedure.
--    The procedure returns text for review.
-- 3. Run EXEC dbo.usp_ScriptDatabaseSecurity.
-- 4. Inspect each result set before using the generated commands.
-- 5. Export the required results for your records.
--    Review generated statements before executing any of them.

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Execute in the database whose security configuration you want to capture.
-- Example: EXEC dbo.usp_ScriptDatabaseSecurity;
-- To remove the procedure, review and run DROP PROCEDURE separately.
-- Batch separator

-- Procedure definition

CREATE PROCEDURE [dbo].[usp_ScriptDatabaseSecurity]
AS
BEGIN
    SET NOCOUNT ON;
    SET QUOTED_IDENTIFIER OFF;

    DECLARE @as_ObjectName sysname;
    SET @as_ObjectName = NULL;

    -- Capture the current database owner.
    SELECT '--alter authorization on database::[' + DB_NAME() + '] to [' + SUSER_SNAME(owner_sid) + ']'
    AS '-- Database owner at capture time'
    FROM master.sys.databases
    WHERE name = DB_NAME();

    -- Generate user removal and creation statements for review.

    SELECT '-- User recreation may be unnecessary. Assess the intended recovery scenario first.';

    SELECT 'drop user [' + name + ']'
    FROM sys.database_principals
    WHERE principal_id > 4
      AND owning_principal_id IS NULL
      AND type != 'A'
    ORDER BY name;

    SELECT
        'CREATE USER [' + dp.name COLLATE database_default + '] FOR LOGIN [' + sp.name + ']'
        + CASE dp.type
            WHEN 'G' THEN ''
            ELSE ' WITH DEFAULT_SCHEMA=[' + dp.default_schema_name + ']'
          END
        AS '-- Orphaned users are excluded by this login mapping'
    FROM sys.server_principals sp
    INNER JOIN sys.database_principals dp
        ON dp.sid = sp.sid
    WHERE dp.principal_id > 4
      AND dp.owning_principal_id IS NULL
      AND sp.name <> ''
    ORDER BY dp.name;

    -- Generate definitions for non-fixed database roles.
    SELECT '-- Handle server-level roles through the appropriate administration process.';

    SELECT 'CREATE ROLE [' + name + '] AUTHORIZATION [' + USER_NAME(owning_principal_id) + ']'
    FROM sys.database_principals
    WHERE name != 'public'
      AND type = 'R'
      AND is_fixed_role = 0;

    -- Generate application role definitions.
    SELECT 'CREATE APPLICATION ROLE [' + name + '] WITH PASSWORD = '
           + QUOTENAME('insertpwdhere', '''')
           + ', default_schema = [' + default_schema_name + ']'
    FROM sys.database_principals
    WHERE type = 'A';

    -- Generate database role membership commands.

    SELECT 'EXEC sp_addrolemember [' + dp.name + '],[' + USER_NAME(drm.member_principal_id) + ']'
           AS [-- Role membership commands]
    FROM sys.database_role_members drm
    INNER JOIN sys.database_principals dp
        ON dp.principal_id = drm.role_principal_id
    WHERE USER_NAME(drm.member_principal_id) != 'dbo'
    ORDER BY drm.role_principal_id;

    -- Generate object and column permission statements.

    SELECT
        REPLACE(state_desc, '_WITH_GRANT_OPTION', '') + ' ' + permission_name
        + ' ON [' + OBJECT_SCHEMA_NAME(major_id) + '].[' + OBJECT_NAME(major_id) + ']'
        + CASE minor_id
            WHEN 0 THEN ''
            ELSE '.([' + COL_NAME(sys.database_permissions.major_id, sys.database_permissions.minor_id) + '])'
          END
        + ' TO [' + USER_NAME(grantee_principal_id) + ']'
        + CASE
            WHEN state_desc LIKE '%WITH_GRANT_OPTION' THEN ' WITH GRANT OPTION'
            ELSE ''
          END
        AS '-- Object and column permission commands'
    FROM sys.database_permissions (NOLOCK)
    WHERE class NOT IN (0,3)
      AND major_id = ISNULL(OBJECT_ID(@as_ObjectName), major_id)
      -- Optional filter: AND OBJECT_SCHEMA_NAME(major_id) != 'sys'
    ORDER BY USER_NAME(grantee_principal_id), OBJECT_SCHEMA_NAME(major_id), OBJECT_NAME(major_id);

    -- Generate schema-level permission statements.
    SELECT
        REPLACE(state_desc, '_WITH_GRANT_OPTION', '') + ' ' + permission_name
        + ' ON SCHEMA::[' + SCHEMA_NAME(major_id) + ']'
        + ' TO [' + USER_NAME(grantee_principal_id) + ']'
        + CASE
            WHEN state_desc LIKE '%WITH_GRANT_OPTION' THEN ' WITH GRANT OPTION'
            ELSE ''
          END
        AS '-- Schema permission commands'
    FROM sys.database_permissions (NOLOCK)
    WHERE class_desc = 'SCHEMA'
    ORDER BY USER_NAME(grantee_principal_id), SCHEMA_NAME(major_id);

    SELECT
        REPLACE(state_desc, '_WITH_GRANT_OPTION', '') + ' ' + permission_name
        + ' TO [' + USER_NAME(grantee_principal_id) + ']'
        + CASE
            WHEN state_desc LIKE '%WITH_GRANT_OPTION' THEN ' WITH GRANT OPTION'
            ELSE ''
          END
    FROM sys.database_permissions (NOLOCK)
    WHERE permission_name = 'VIEW DEFINITION'
      AND class_desc = 'DATABASE'
    ORDER BY USER_NAME(grantee_principal_id);
END
GO

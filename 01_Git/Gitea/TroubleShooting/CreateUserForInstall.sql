USE [master];
GO

-- 1. Create Gitea database
IF DB_ID(N'gitea') IS NULL
BEGIN
    CREATE DATABASE [gitea];
END
GO

-- 2. Create/reset Gitea SQL login
IF EXISTS (
    SELECT 1
    FROM sys.sql_logins
    WHERE name = N'gitea'
)
BEGIN
    ALTER LOGIN [gitea]
        ENABLE;

    ALTER LOGIN [gitea]
        WITH PASSWORD = N'ChangeMe_Gitea#2026',  -- demo placeholder: change before use, keep real value out of Git
             CHECK_POLICY = ON,
             CHECK_EXPIRATION = OFF,
             DEFAULT_DATABASE = [gitea];
END
ELSE
BEGIN
    CREATE LOGIN [gitea]
        WITH PASSWORD = N'ChangeMe_Gitea#2026',  -- demo placeholder: change before use, keep real value out of Git
             CHECK_POLICY = ON,
             CHECK_EXPIRATION = OFF,
             DEFAULT_DATABASE = [gitea];
END
GO

-- 3. Create database user
USE [gitea];
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.database_principals
    WHERE name = N'gitea'
)
BEGIN
    CREATE USER [gitea] FOR LOGIN [gitea];
END
GO

-- 4. Give Gitea full control of its own database
ALTER ROLE [db_owner] ADD MEMBER [gitea];
GO

-- 5. Verify
SELECT
    DB_NAME() AS DatabaseName,
    dp.name AS DatabaseUser,
    dp.type_desc AS UserType
FROM sys.database_principals dp
WHERE dp.name = N'gitea';
GO

USE [master];
GO

SELECT
    sl.name AS LoginName,
    sl.is_disabled,
    sl.default_database_name,
    LOGINPROPERTY(sl.name, 'IsLocked') AS IsLocked
FROM sys.sql_logins sl
WHERE sl.name = N'gitea';
GO

SELECT
    name,
    is_disabled
FROM sys.sql_logins
WHERE name = 'gitea';

ALTER LOGIN [gitea]
WITH DEFAULT_DATABASE = [gitea];
GO

SELECT name, is_disabled, default_database_name
FROM sys.sql_logins
WHERE name = 'gitea';

USE [gitea];
GO

SELECT name, type_desc
FROM sys.database_principals
WHERE name = 'gitea';

USE [master];
GO

ALTER LOGIN [gitea] ENABLE;
GO

ALTER LOGIN [gitea]
WITH PASSWORD = N'ChangeMe_Gitea#2026',  -- demo placeholder: change before use, keep real value out of Git
     CHECK_POLICY = OFF,
     CHECK_EXPIRATION = OFF,
     DEFAULT_DATABASE = [gitea];
GO

SELECT
    name,
    is_disabled,
    default_database_name,
    LOGINPROPERTY(name, 'IsLocked') AS IsLocked,
    LOGINPROPERTY(name, 'BadPasswordCount') AS BadPasswordCount
FROM sys.sql_logins
WHERE name = 'gitea';


EXEC xp_readerrorlog 0, 1, N'Login failed for user ''gitea''';
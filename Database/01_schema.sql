/* =============================================================
   下载中心数据库结构脚本
   目标数据库: SQL Server (含 LocalDB / Express)
   说明:
     - Downloads     : 下载项主表（要展示在列表里的内容）
     - DownloadLogs  : 下载记录表（每次点击下载先往这里写一条记录）
   ============================================================= */

-- 如果数据库不存在则创建（使用 LocalDB 时可直接执行）
IF DB_ID(N'DownloadCenterDb') IS NULL
BEGIN
    CREATE DATABASE [DownloadCenterDb];
END
GO

USE [DownloadCenterDb];
GO

/* -------------------------------------------------------------
   下载项主表
   ------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.Downloads', N'U') IS NOT NULL
    DROP TABLE dbo.Downloads;
GO

CREATE TABLE dbo.Downloads
(
    Id          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Downloads PRIMARY KEY,
    Title       NVARCHAR(200)     NOT NULL,                 -- 显示名称
    Description NVARCHAR(1000)    NULL,                      -- 描述
    FileName    NVARCHAR(260)     NOT NULL,                  -- 下载时呈现给用户的文件名
    FilePath    NVARCHAR(500)     NOT NULL,                  -- 服务器上文件的相对/绝对路径
    FileSize    BIGINT            NOT NULL CONSTRAINT DF_Downloads_FileSize DEFAULT(0), -- 字节
    ContentType NVARCHAR(150)     NOT NULL CONSTRAINT DF_Downloads_ContentType DEFAULT(N'application/octet-stream'),
    UploadDate  DATETIME          NOT NULL CONSTRAINT DF_Downloads_UploadDate DEFAULT(GETDATE()),
    IsActive    BIT               NOT NULL CONSTRAINT DF_Downloads_IsActive DEFAULT(1) -- 是否在列表中显示
);
GO

/* -------------------------------------------------------------
   下载记录表：每次点击下载先写入一条
   ------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.DownloadLogs', N'U') IS NOT NULL
    DROP TABLE dbo.DownloadLogs;
GO

CREATE TABLE dbo.DownloadLogs
(
    Id           BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DownloadLogs PRIMARY KEY,
    DownloadId   INT            NOT NULL,                    -- 对应 Downloads.Id
    ClientIP     NVARCHAR(45)   NULL,                        -- 客户端 IP（兼容 IPv6）
    UserAgent    NVARCHAR(500)  NULL,                        -- 浏览器 UA
    Referrer     NVARCHAR(500)  NULL,                        -- 来源页
    DownloadTime DATETIME       NOT NULL CONSTRAINT DF_DownloadLogs_Time DEFAULT(GETDATE()),
    CONSTRAINT FK_DownloadLogs_Downloads
        FOREIGN KEY (DownloadId) REFERENCES dbo.Downloads(Id)
);
GO

-- 便于按下载项快速统计/查询的索引
CREATE INDEX IX_DownloadLogs_DownloadId ON dbo.DownloadLogs(DownloadId);
GO

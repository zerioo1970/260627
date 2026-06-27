/* =============================================================
   种子数据：往 Downloads 表里插入几条示例下载项
   注意: FilePath 指向 Web 项目 Files 目录下的示例文件
        （相对路径以 ~/Files/ 开头，由后台代码用 Server.MapPath 解析）
   ============================================================= */

USE [DownloadCenterDb];
GO

SET IDENTITY_INSERT dbo.Downloads OFF;

INSERT INTO dbo.Downloads (Title, Description, FileName, FilePath, FileSize, ContentType, IsActive)
VALUES
    (N'示例文档 - 用户手册', N'产品使用说明书 PDF 版本。', N'user-manual.pdf', N'~/Files/user-manual.pdf', 0, N'application/pdf', 1),
    (N'示例压缩包 - 安装程序', N'软件安装包 ZIP。',          N'setup.zip',       N'~/Files/setup.zip',       0, N'application/zip', 1),
    (N'示例文本 - 更新日志', N'最近版本的变更说明。',         N'changelog.txt',   N'~/Files/changelog.txt',   0, N'text/plain', 1),
    (N'已下架示例（不显示）', N'IsActive=0，不会出现在列表中。', N'hidden.txt',     N'~/Files/changelog.txt',   0, N'text/plain', 0);
GO

PRINT N'种子数据插入完成。';
GO

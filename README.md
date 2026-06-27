# 下载中心（ASP.NET Web Forms 单文件版）

一个独立的 ASP.NET Web Forms 网页：前端 HTML 和后端 C# 代码全部写在同一个 `Default.aspx` 文件里。

功能：
1. 从数据库读取下载列表并显示；
2. 点击某个「下载」链接时，**先往数据库的 `DownloadLogs` 表写入一条下载记录，然后再把文件推送给浏览器下载**。

---

## 一、项目结构

```
DownloadCenter/
├─ Default.aspx           # 核心：单文件页面（前端 + 后端写在一起）
├─ Web.config            # 配置（数据库连接字符串等）
├─ Files/                # 可供下载的实际文件存放目录
│  ├─ changelog.txt
│  ├─ user-manual.pdf    # 占位文件，请替换为真实文件
│  └─ setup.zip          # 占位文件，请替换为真实文件
├─ Database/
│  ├─ 01_schema.sql      # 建库 + 建表（Downloads、DownloadLogs）
│  └─ 02_seed.sql        # 示例下载项数据
└─ README.md
```

> ⚠️ **运行环境说明**：ASP.NET Web Forms 依赖 **.NET Framework**，只能在 **Windows** 上运行（需要 IIS 或 Visual Studio 自带的 IIS Express）。无法在 Linux / macOS 上原生运行。

---

## 二、运行步骤

### 1. 准备数据库

需要 SQL Server（任意版本均可，包括 Visual Studio 自带的 **LocalDB**）。

用 SQL Server Management Studio (SSMS)、Azure Data Studio，或 Visual Studio 的「SQL Server 对象资源管理器」依次执行：

```
Database/01_schema.sql      -- 创建数据库 DownloadCenterDb 和两张表
Database/02_seed.sql        -- 插入示例下载项
```

### 2. 配置连接字符串

打开 `Web.config`，确认 `DownloadCenterDb` 连接字符串指向你的数据库。默认用的是 LocalDB：

```xml
<add name="DownloadCenterDb"
     connectionString="Data Source=(localdb)\MSSQLLocalDB;Initial Catalog=DownloadCenterDb;Integrated Security=True;MultipleActiveResultSets=True"
     providerName="System.Data.SqlClient" />
```

如果你用的是 SQL Server Express / 完整版，改成例如：

```
Data Source=.\SQLEXPRESS;Initial Catalog=DownloadCenterDb;Integrated Security=True
```

### 3. 放入实际可下载的文件

`Files/` 目录里的 `user-manual.pdf`、`setup.zip` 目前是**占位文本**，请替换成你真正想提供下载的文件。
文件名要和数据库 `Downloads.FilePath`（形如 `~/Files/setup.zip`）对应。

### 4. 运行网页（任选其一）

**方式 A：Visual Studio（推荐）**
1. 打开 Visual Studio → 文件 → 打开 → 网站 → 选择 `DownloadCenter` 文件夹；
2. 直接按 `F5` 运行，会用 IIS Express 启动并打开 `Default.aspx`。

**方式 B：部署到 IIS**
1. 把整个 `DownloadCenter` 文件夹复制到 IIS 站点目录；
2. 应用程序池选择 **.NET Framework v4.0/4.8**（不要选「无托管代码」）；
3. 访问站点根，默认打开 `Default.aspx`。

---

## 三、工作原理

`Default.aspx` 通过 URL 参数区分两种模式：

| 访问地址 | 行为 |
|---|---|
| `Default.aspx` | 查询 `Downloads` 表中 `IsActive=1` 的项，渲染下载列表 |
| `Default.aspx?id=N` | 1) 向 `DownloadLogs` 写入一条记录（IP、UA、来源、时间）；2) 再用 `Response.TransmitFile` 把文件推送给浏览器 |

数据库写入使用**参数化 SQL**，避免 SQL 注入；文件名做了 UTF-8 编码以兼容中文。

---

## 四、数据表说明

**Downloads（下载项主表）**

| 字段 | 含义 |
|---|---|
| Id | 主键 |
| Title | 显示名称 |
| Description | 描述 |
| FileName | 下载时呈现给用户的文件名 |
| FilePath | 服务器上文件路径（如 `~/Files/setup.zip`）|
| FileSize | 字节数（仅用于列表展示）|
| ContentType | MIME 类型 |
| UploadDate | 上传时间 |
| IsActive | 是否在列表显示（1 显示 / 0 隐藏）|

**DownloadLogs（下载记录表）**

| 字段 | 含义 |
|---|---|
| Id | 主键 |
| DownloadId | 对应 Downloads.Id（外键）|
| ClientIP | 客户端 IP |
| UserAgent | 浏览器 UA |
| Referrer | 来源页 |
| DownloadTime | 下载时间 |

---

## 五、常见问题

- **列表是空的**：确认 `02_seed.sql` 已执行，且连接字符串指向正确的数据库。
- **点击下载报「文件在服务器上不存在」**：确认 `Files/` 目录下有对应文件，且 `Downloads.FilePath` 与之匹配。
- **应用程序池报错**：IIS 应用池必须使用「.NET CLR 版本 v4.0」，不能选「无托管代码」。

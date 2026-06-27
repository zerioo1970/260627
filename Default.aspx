<%@ Page Language="C#" %>
<%@ Import Namespace="System.Data" %>
<%@ Import Namespace="System.Data.SqlClient" %>
<%@ Import Namespace="System.Configuration" %>
<%@ Import Namespace="System.IO" %>
<%@ Import Namespace="System.Collections.Generic" %>

<script runat="server">
    /* =====================================================================
       下载中心 —— 单文件 Web Forms 页面（前端 + 后端写在一起）

       两种工作模式（由 URL 决定）：
         1) 普通访问 Default.aspx          -> 显示数据库里的下载列表
         2) 访问 Default.aspx?id=N         -> 先往 DownloadLogs 写一条记录，
                                              然后把对应文件推送给浏览器下载
       ===================================================================== */

    // 读取连接字符串（在 Web.config 的 connectionStrings 里配置）
    private string ConnString
    {
        get { return ConfigurationManager.ConnectionStrings["DownloadCenterDb"].ConnectionString; }
    }

    protected void Page_Load(object sender, EventArgs e)
    {
        // 如果带了 id 参数，说明用户点击了某个下载链接 -> 走下载流程
        string idText = Request.QueryString["id"];
        if (!string.IsNullOrEmpty(idText))
        {
            HandleDownload(idText);
            return; // 下载流程内部已结束响应
        }

        // 否则显示下载列表
        if (!IsPostBack)
        {
            BindDownloadList();
        }
    }

    /* ---------------------------------------------------------------
       绑定下载列表（仅显示 IsActive = 1 的项），附带每项的下载次数
       --------------------------------------------------------------- */
    private void BindDownloadList()
    {
        var items = new List<DownloadItem>();

        const string sql = @"
            SELECT  d.Id, d.Title, d.Description, d.FileName,
                    d.FileSize, d.UploadDate,
                    (SELECT COUNT(*) FROM dbo.DownloadLogs l WHERE l.DownloadId = d.Id) AS DownloadCount
            FROM    dbo.Downloads d
            WHERE   d.IsActive = 1
            ORDER BY d.UploadDate DESC, d.Id DESC;";

        using (var conn = new SqlConnection(ConnString))
        using (var cmd = new SqlCommand(sql, conn))
        {
            conn.Open();
            using (var reader = cmd.ExecuteReader())
            {
                while (reader.Read())
                {
                    items.Add(new DownloadItem
                    {
                        Id = (int)reader["Id"],
                        Title = reader["Title"] as string,
                        Description = reader["Description"] as string,
                        FileName = reader["FileName"] as string,
                        FileSize = reader["FileSize"] == DBNull.Value ? 0L : Convert.ToInt64(reader["FileSize"]),
                        UploadDate = Convert.ToDateTime(reader["UploadDate"]),
                        DownloadCount = Convert.ToInt32(reader["DownloadCount"])
                    });
                }
            }
        }

        rptDownloads.DataSource = items;
        rptDownloads.DataBind();

        litEmpty.Visible = (items.Count == 0);
    }

    /* ---------------------------------------------------------------
       下载流程：先写日志记录，再把文件推送给浏览器
       --------------------------------------------------------------- */
    private void HandleDownload(string idText)
    {
        int downloadId;
        if (!int.TryParse(idText, out downloadId))
        {
            Response.StatusCode = 400;
            Response.Write("无效的下载编号。");
            Response.End();
            return;
        }

        // 1) 取出该下载项信息
        string filePath = null, fileName = null, contentType = null;
        bool isActive = false;

        const string selectSql = @"
            SELECT FilePath, FileName, ContentType, IsActive
            FROM   dbo.Downloads
            WHERE  Id = @Id;";

        using (var conn = new SqlConnection(ConnString))
        using (var cmd = new SqlCommand(selectSql, conn))
        {
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = downloadId;
            conn.Open();
            using (var reader = cmd.ExecuteReader())
            {
                if (reader.Read())
                {
                    filePath = reader["FilePath"] as string;
                    fileName = reader["FileName"] as string;
                    contentType = reader["ContentType"] as string;
                    isActive = Convert.ToBoolean(reader["IsActive"]);
                }
            }
        }

        if (filePath == null || !isActive)
        {
            Response.StatusCode = 404;
            Response.Write("找不到该下载项，或它已下架。");
            Response.End();
            return;
        }

        // 把 ~/Files/xxx 这类虚拟路径解析为服务器物理路径
        string physicalPath = filePath.StartsWith("~") || filePath.StartsWith("/")
            ? Server.MapPath(filePath)
            : filePath;

        if (!File.Exists(physicalPath))
        {
            Response.StatusCode = 404;
            Response.Write("文件在服务器上不存在：" + Server.HtmlEncode(fileName));
            Response.End();
            return;
        }

        // 2) 先写一条下载记录（关键需求：下载前先记录）
        InsertDownloadLog(downloadId);

        // 3) 再把文件推送给浏览器
        var fileInfo = new FileInfo(physicalPath);
        Response.Clear();
        Response.ClearHeaders();
        Response.Buffer = false; // 大文件分块发送，避免占用过多内存
        Response.ContentType = string.IsNullOrEmpty(contentType) ? "application/octet-stream" : contentType;

        // 文件名做 URL 编码，兼容中文文件名
        string encodedName = Server.UrlEncode(fileName).Replace("+", "%20");
        Response.AddHeader("Content-Disposition", "attachment; filename=\"" + fileName + "\"; filename*=UTF-8''" + encodedName);
        Response.AddHeader("Content-Length", fileInfo.Length.ToString());

        Response.TransmitFile(physicalPath); // 高效推送文件
        Response.Flush();
        Response.SuppressContent = true;
        HttpContext.Current.ApplicationInstance.CompleteRequest();
    }

    /* ---------------------------------------------------------------
       向 DownloadLogs 表插入一条下载记录
       --------------------------------------------------------------- */
    private void InsertDownloadLog(int downloadId)
    {
        const string insertSql = @"
            INSERT INTO dbo.DownloadLogs (DownloadId, ClientIP, UserAgent, Referrer, DownloadTime)
            VALUES (@DownloadId, @ClientIP, @UserAgent, @Referrer, GETDATE());";

        using (var conn = new SqlConnection(ConnString))
        using (var cmd = new SqlCommand(insertSql, conn))
        {
            cmd.Parameters.Add("@DownloadId", SqlDbType.Int).Value = downloadId;
            cmd.Parameters.Add("@ClientIP", SqlDbType.NVarChar, 45).Value =
                (object)(Request.UserHostAddress ?? "") ;
            cmd.Parameters.Add("@UserAgent", SqlDbType.NVarChar, 500).Value =
                (object)(Request.UserAgent ?? "");
            cmd.Parameters.Add("@Referrer", SqlDbType.NVarChar, 500).Value =
                (object)(Request.UrlReferrer != null ? Request.UrlReferrer.ToString() : "");

            conn.Open();
            cmd.ExecuteNonQuery();
        }
    }

    /* ---------------------------------------------------------------
       供前端模板调用的辅助方法：把字节数格式化为易读单位
       --------------------------------------------------------------- */
    protected string FormatFileSize(object sizeObj)
    {
        long size = 0;
        long.TryParse(Convert.ToString(sizeObj), out size);
        if (size <= 0) return "—";
        string[] units = { "B", "KB", "MB", "GB", "TB" };
        double len = size;
        int order = 0;
        while (len >= 1024 && order < units.Length - 1) { order++; len /= 1024; }
        return string.Format("{0:0.##} {1}", len, units[order]);
    }

    // 下载项的内存模型
    public class DownloadItem
    {
        public int Id { get; set; }
        public string Title { get; set; }
        public string Description { get; set; }
        public string FileName { get; set; }
        public long FileSize { get; set; }
        public DateTime UploadDate { get; set; }
        public int DownloadCount { get; set; }
    }
</script>

<!DOCTYPE html>
<html lang="zh-CN">
<head runat="server">
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>下载中心</title>
    <style>
        * { box-sizing: border-box; }
        body {
            font-family: "Segoe UI", "Microsoft YaHei", Arial, sans-serif;
            background: #f4f6f9; color: #2c3e50; margin: 0; padding: 24px;
        }
        .container { max-width: 920px; margin: 0 auto; }
        h1 { font-size: 24px; margin-bottom: 4px; }
        .subtitle { color: #7f8c8d; margin-bottom: 24px; font-size: 14px; }
        .card {
            background: #fff; border: 1px solid #e6e9ee; border-radius: 10px;
            padding: 16px 20px; margin-bottom: 14px; display: flex;
            align-items: center; justify-content: space-between; gap: 16px;
            transition: box-shadow .15s ease;
        }
        .card:hover { box-shadow: 0 4px 16px rgba(0,0,0,.06); }
        .info { flex: 1; min-width: 0; }
        .title { font-size: 16px; font-weight: 600; margin: 0 0 4px; }
        .desc { color: #7f8c8d; font-size: 13px; margin: 0 0 8px; }
        .meta { font-size: 12px; color: #95a5a6; }
        .meta span { margin-right: 16px; }
        .btn {
            background: #2d8cf0; color: #fff; text-decoration: none;
            padding: 9px 18px; border-radius: 6px; font-size: 14px;
            white-space: nowrap; display: inline-block;
        }
        .btn:hover { background: #1f7ae0; }
        .empty { text-align: center; color: #95a5a6; padding: 60px 0; }
    </style>
</head>
<body>
    <form id="form1" runat="server">
        <div class="container">
            <h1>下载中心</h1>
            <div class="subtitle">下载前会自动记录一条下载日志</div>

            <asp:Repeater ID="rptDownloads" runat="server">
                <ItemTemplate>
                    <div class="card">
                        <div class="info">
                            <p class="title"><%# Server.HtmlEncode(Convert.ToString(Eval("Title"))) %></p>
                            <p class="desc"><%# Server.HtmlEncode(Convert.ToString(Eval("Description"))) %></p>
                            <div class="meta">
                                <span>文件名：<%# Server.HtmlEncode(Convert.ToString(Eval("FileName"))) %></span>
                                <span>大小：<%# FormatFileSize(Eval("FileSize")) %></span>
                                <span>上传：<%# Convert.ToDateTime(Eval("UploadDate")).ToString("yyyy-MM-dd") %></span>
                                <span>已下载：<%# Eval("DownloadCount") %> 次</span>
                            </div>
                        </div>
                        <a class="btn" href='Default.aspx?id=<%# Eval("Id") %>'>下载</a>
                    </div>
                </ItemTemplate>
            </asp:Repeater>

            <asp:Literal ID="litEmpty" runat="server" Visible="false">
                <div class="empty">暂无可下载的内容。</div>
            </asp:Literal>
        </div>
    </form>
</body>
</html>

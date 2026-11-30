namespace backend.Models;

/// <summary>登出紀錄（用於撤銷已登出的 JWT，保留至 Token 到期後刪除）</summary>
public class BasicLogoutlog
{
    public long Id { get; set; }

    public string Username { get; set; } = string.Empty;

    public string Jti { get; set; } = string.Empty;

    public DateTime ExpiresAt { get; set; }

    public DateTime CreatedAt { get; set; }
}

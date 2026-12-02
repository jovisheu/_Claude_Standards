using System.Runtime.Versioning;
using System.Security.Cryptography;
using System.Text;

namespace backend.Extensions;

/// <summary>
/// 機密設定讀取：連線字串、JWT 金鑰、SMTP 密碼存於 appsettings.json 的 SecretsFile 指向的 secrets.json，
/// 值為 Windows DPAPI（LocalMachine）加密後的 "DPAPI:&lt;Base64&gt;"，只能在產生該檔的主機解密。
/// secrets.json 以專案根目錄 Secrets\Protect-Secrets.ps1 產生，entropy 須與該腳本的 $ProjectName 一致。
/// </summary>
[SupportedOSPlatform("windows")]
public static class SecretStore
{
    public const string FileSettingName = "SecretsFile";
    public const string ConnectionStringKey = "ConnectionStrings:DefaultConnection";
    public const string JwtKeyKey = "Jwt:Key";
    public const string SmtpPasswordKey = "Smtp:Password";

    private const string Prefix = "DPAPI:";
    private static readonly byte[] Entropy = Encoding.UTF8.GetBytes("__PROJECT_NAME__");
    private static readonly string[] SecretKeys = [ConnectionStringKey, JwtKeyKey, SmtpPasswordKey];

    /// <summary>
    /// 讀取並解密機密檔；必要值缺少、無法解密或 appsettings 留有機密值時丟出例外（拒絕啟動），訊息不含任何機密
    /// </summary>
    public static Secrets Load(IConfiguration configuration, string contentRootPath)
    {
        // 一般設定（appsettings、環境變數、命令列）的機密欄位一律為空字串，避免明文留在網站目錄
        foreach (var key in SecretKeys)
        {
            if (!string.IsNullOrEmpty(configuration[key]))
            {
                throw new InvalidOperationException($"設定 {key} 須為空字串（appsettings、環境變數、命令列皆不可設定），機密值一律存於 {FileSettingName}");
            }
        }

        var setting = configuration[FileSettingName];
        if (string.IsNullOrWhiteSpace(setting))
        {
            throw new InvalidOperationException($"缺少設定值 {FileSettingName}（機密檔路徑）");
        }

        // 相對路徑以 ContentRoot 為基準（開發為 backend\，指向專案根目錄的 Secrets\）
        var path = Path.GetFullPath(setting, contentRootPath);
        if (!File.Exists(path))
        {
            throw new InvalidOperationException($"找不到機密檔 {path}，請在本機執行 Secrets\\Protect-Secrets.ps1 產生，或修正 {FileSettingName}");
        }

        var file = new ConfigurationBuilder().AddJsonFile(path, optional: false, reloadOnChange: false).Build();
        return new Secrets(
            Decrypt(file, ConnectionStringKey, required: true),
            Decrypt(file, JwtKeyKey, required: true),
            Decrypt(file, SmtpPasswordKey, required: false));
    }

    private static string Decrypt(IConfiguration file, string key, bool required)
    {
        var stored = file[key];
        if (string.IsNullOrEmpty(stored))
        {
            return required ? throw new InvalidOperationException($"機密檔缺少必要設定 {key}") : string.Empty;
        }

        if (!stored.StartsWith(Prefix, StringComparison.Ordinal))
        {
            throw new InvalidOperationException($"機密檔的 {key} 不是 DPAPI 加密值，請以 Protect-Secrets.ps1 重新產生");
        }

        try
        {
            var cipher = Convert.FromBase64String(stored[Prefix.Length..]);
            var plain = ProtectedData.Unprotect(cipher, Entropy, DataProtectionScope.LocalMachine);
            return Encoding.UTF8.GetString(plain);
        }
        catch (Exception ex) when (ex is FormatException or CryptographicException)
        {
            throw new InvalidOperationException($"無法解密機密檔的 {key}：機密檔須在本機以 Protect-Secrets.ps1 產生（不可複製其他主機的檔案）");
        }
    }

    /// <summary>解密後的機密值；只存於區域變數，不寫回 IConfiguration</summary>
    public sealed record Secrets(string ConnectionString, string JwtKey, string SmtpPassword);
}

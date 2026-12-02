// new-project 一次性工具：產生預設管理員、一般使用者（訪客）密碼雜湊
// 機密設定（連線字串、JWT 金鑰、SMTP 密碼）改由專案的 Secrets\Protect-Secrets.ps1 以 DPAPI 產生，不由本工具處理
// 用法：dotnet run --project <scratchpad>\keygen -- "<管理員初始密碼>" "<訪客初始密碼>"
// 輸出只供建立專案時填入範本，不得寫入回報或專案以外的檔案

if (args.Length > 0 && !string.IsNullOrEmpty(args[0]))
{
    Console.WriteLine("AdminPasswordHash=" + BCrypt.Net.BCrypt.HashPassword(args[0], 12));
}

if (args.Length > 1 && !string.IsNullOrEmpty(args[1]))
{
    Console.WriteLine("GuestPasswordHash=" + BCrypt.Net.BCrypt.HashPassword(args[1], 12));
}

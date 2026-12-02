# Secrets（機密設定）

連線字串、JWT 金鑰、SMTP 密碼不放在 `appsettings.json`（該檔的這些欄位一律為空字串），改存於本資料夾的 `secrets.json`，以 Windows DPAPI（LocalMachine）加密。

| 檔案 | 說明 | 版控 |
| --- | --- | --- |
| `Protect-Secrets.ps1` | 產生、更新、驗證 `secrets.json`（UTF-8 with BOM） | 納入 |
| `README.md` | 本說明 | 納入 |
| `secrets.json` | 加密後的機密值，**只能在產生它的主機解密** | 排除（`.gitignore`） |

## 規則

- `secrets.json` 須在**執行網站的主機上**以 `Protect-Secrets.ps1` 產生；不可複製其他主機（含開發機）的檔案，複製過去也無法解密。
- 網站啟動時依 `appsettings` 的 `SecretsFile` 讀取；找不到、缺少必要值或無法解密時拒絕啟動。
  - 開發：`appsettings.Development.json` 為 `..\Secrets\secrets.json`（相對於 `backend\`）。
  - 正式：`appsettings.json` 為 `D:\Secrets\<專案名稱>\secrets.json`。
- 腳本沒有「解密成明文」的功能。原始帳密另行妥善保存，作為重建依據。

## 開發機（建立專案或 clone 後一次）

```powershell
powershell -ExecutionPolicy Bypass -File .\Secrets\Protect-Secrets.ps1
powershell -ExecutionPolicy Bypass -File .\Secrets\Protect-Secrets.ps1 -Verify
```

開發機不要加 `-AppPoolName`（會讓一般權限的帳號無法讀取）。

## 正式機（部署或網站移轉）

本資料夾**須搬移到網站資料夾外**，並調整參照路徑：

1. 將本資料夾的 `Protect-Secrets.ps1`、`README.md` 複製到 `D:\Secrets\<專案名稱>\`（不要複製 `secrets.json`）。
2. 以系統管理員身分開啟 Windows PowerShell，在該資料夾執行：
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\Protect-Secrets.ps1 -AppPoolName "<應用程式集區名稱>"
   powershell -ExecutionPolicy Bypass -File .\Protect-Secrets.ps1 -Verify
   ```
3. 存放路徑不是 `D:\Secrets\<專案名稱>\` 時，修改網站 `appsettings.json` 的 `SecretsFile`（JSON 的反斜線寫成兩個）。發佈會覆蓋 `appsettings.json`，路徑不同的主機須在每次發佈後確認。
4. 重新啟動網站（回收應用程式集區）。

## 日常維護

| 情境 | 做法 |
| --- | --- |
| 修改其中一項 | 重新執行腳本，要修改的項目輸入新值，其他按 Enter 保留；正式機仍加 `-AppPoolName`。完成後 `-Verify`，再重新啟動網站 |
| 更換 JWT 金鑰 | 加 `-NewJwtKey` 執行；所有使用者須重新登入 |
| 移轉或新增主機 | 依「正式機」步驟在新主機重新產生 |

## 輸入注意事項

- 輸入時畫面不顯示字元；按 Enter 後出現長度即已收到。
- 貼上請用**滑鼠右鍵**，傳統主控台按 Ctrl+V 會存入看不見的控制字元（腳本會擋下）。
- 腳本執行中會等待輸入，指令請一次貼一行。
- 連線字串須含 `TrustServerCertificate=True`（SQL Server 使用自簽憑證時）。

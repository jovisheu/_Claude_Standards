---
name: new-project
description: 依 _Claude_Standards 通用規範建立新的 .NET 10 + Vue 3 專案。在使用者要求建立新專案、初始化專案骨架時使用；設定取自 _Project_Info 與預設值，全部綠燈時直接建立不詢問，只有紅燈項目才詢問。
---

# 建立新專案

## 用途

- **做什麼**：依通用規範建立一個可直接登入使用的 .NET 10 + Vue 3 後台專案骨架：登入／登出、忘記密碼、逾期變更密碼、使用者管理、群組與權限管理、異動歷程、系統錯誤紀錄、資安設定與發佈腳本；建好後建表、驗證、執行 `owasp-check` 並發佈一次。
- **何時使用**：開始一個新系統時。先填好 `_Project_Info\Project_Info.txt`（專案名稱、用途必填）。
- **不適用**：已存在的專案（新增功能用 `/add-feature`、發佈用 `/publish-project`）；目標目錄已有檔案或目標資料庫已有資料表時會停下詢問，不覆蓋。
- **使用方式**：`/new-project`（設定全部取自 `_Project_Info` 與預設值；全部綠燈時不詢問直接建立）。
- **產出**：`<存放路徑>\<專案名稱>\`（`backend/`、`frontend/`、`Secrets/`、`publish.ps1`、`dotnet-tools.json`、專案 `CLAUDE.md`）、已建表的資料庫、`publish/` 發佈結果與完成回報；git 已初始化但**不 commit**。

規則來源：`D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\CLAUDE.md`、同目錄 `rules\` 下的 `backend-data.md`（異動歷程寫入、資料表與 Service 規則）與 `frontend-ui.md`（UI 慣例），以及 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\references\` 下的 `auth-baseline.md`（登入、密碼、忘記密碼、前端登入狀態）、`basic-tables.md`（基本資料表與種子）。先完整讀過這些檔案，建立的所有程式碼都須符合其中的技術棧、目錄結構、資安規範與 API 格式；不使用範本時另讀 `logging-baseline.md`（系統錯誤紀錄與異動歷程）。

建立方式依第 25 項（`Project_Info.txt` 的 `使用範本`）決定：

- **使用範本（預設）**：程式碼一律取自本 skill 的專案範本 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\new-project\templates\project\`（後端、前端、UI 樣式皆固定，確保每個專案一致），只替換佔位符與加入第 23 項業務功能，依第 3 節建立；不重新撰寫範本已有的程式。範本與規範不一致時以規範為準，並提醒使用者更新範本。
- **不使用範本**：改讀 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\new-project\no-template.md`，以其步驟取代第 3 節，依規範重新產生所有程式碼。

兩種方式都不參考 `存放路徑` 下的其他既有專案。

## 0. 指令寫法（減少權限詢問）

一律依 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\references\command-style.md`，另加：

- 全程不刪除檔案：使用範本時由範本複製建立；不使用範本時後端以空白範本 `dotnet new web` 建立、前端不使用 `npm create vite`（見 `no-template.md`），兩者都不會產生需要刪除的檔案。（發佈腳本會清空 `backend/wwwroot/` 與 `publish/` 後重建，新專案首次發佈時兩者皆不存在，不會刪除既有檔案。）
- 發佈腳本以 `powershell -NoProfile -File "<專案目錄>\publish.ps1" -SkipNpmInstall` 執行（單一指令、絕對路徑）。
- 佔位符一律以 Edit 工具替換。
- 驗證時不異動資料庫資料（見第 4 節）。

## 1. 環境檢查

先確認以下工具已安裝並記錄版本，缺少時為紅燈（告知使用者，不自行安裝）：

```bash
dotnet --list-sdks   # 須有 10.x
node -v; npm -v
git --version
sqlcmd -?            # 選用，用於確認資料庫連線與版本（SELECT SERVERPROPERTY('ProductVersion')，須 15 以上，即 SQL Server 2019 以上）
```

同時確認目標目錄（第 3 項的 `<存放路徑>\<專案名稱>`）不存在或為空；不為空時為紅燈（列出內容），不覆蓋既有檔案。

## 2. 紅綠燈判斷

先讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\_Project_Info\` 下的檔案並完成第 1 節檢查，再依下表判斷燈號；下列 25 項的值一律取自 `_Project_Info` 或預設值，不逐項詢問。

- **全部綠燈**：不詢問、不等待回覆，直接進入第 3 節（不使用範本時改依 `no-template.md`）。開工時輸出一次「採用設定摘要」（各項採用值，含第 25 項建立方式，以及「將建立的資料表」，含第 23 項的業務資料表），明文密碼以 `***` 表示。
- **任一紅燈**：只列出紅燈項目、原因與建議值詢問，綠燈項目不再列出；取得回覆後即開工，不再另外確認。
- 建立過程中才出現的紅燈（如建置失敗、要覆蓋既有資料）同樣停下詢問；其餘步驟不中途詢問。
- 例外：第 3 節第 4 步的機密檔由使用者人工執行 `Protect-Secrets.ps1` 產生，為固定的暫停點（不論燈號），等使用者回覆完成後再繼續。

| 項目 | 紅燈條件 |
| --- | --- |
| 環境 | 缺 .NET 10 SDK、node 或 git |
| 目標目錄（第 3 項） | `存放路徑` 不是絕對路徑、磁碟機不存在，或目標目錄已存在且不為空 |
| 專案名稱（第 1 項） | `Project_Info.txt` 不存在、`專案名稱` 空白，或不可作為識別字（含空白、特殊字元、以數字開頭） |
| 資料庫（第 5～8 項） | `DB_DefaultConnection.txt` 不存在、連線測試失敗、SQL Server 版本低於 2019（`ProductVersion` 主版本小於 15），或目標資料庫已存在且含資料表 |
| 業務功能（第 23 項） | 有填，但無法判斷資料表欄位、型別或關聯 |
| 部署（第 19、20 項） | `部署方式` 不是 IIS／Kestrel，或指定前後端分開部署卻未提供來源白名單 |
| 版面（第 24 項） | `主色` 不是 6 碼 Hex，也無法對應第 24 項列出的中文色名；或 `Logo` 檔案不存在 |
| 建立方式（第 25 項） | `使用範本` 不是留白、「是」或「否」；或使用範本但 `templates\project\` 不存在 |
| 建置與驗證 | `dotnet build`、`npm run build` 或 Migration 失敗，自行修正 2 次仍失敗；發佈腳本執行失敗（不修改腳本繞過） |
| 破壞性動作 | 任何會覆蓋、刪除既有檔案或資料庫的步驟 |

`SendMail_Info.txt` 不存在、`Project_Info.txt` 的選填欄位留白、`sqlcmd` 未安裝（改以 Migration 結果確認連線）皆為綠燈，採預設值。

### 一、專案基本資訊
1. 專案名稱／系統名稱（用於方案、資料庫、頁面標題、JWT Issuer/Audience）— 預設：讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\_Project_Info\Project_Info.txt`的`專案名稱`
2. 專案用途（一兩句，寫入專案 CLAUDE.md）— 預設：讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\_Project_Info\Project_Info.txt`的`專案用途`
3. 專案目錄與結構 — 專案建立於 `<存放路徑>\<專案名稱>`，`存放路徑` 預設：讀取 `Project_Info.txt` 的 `存放路徑`，留白為 `D:\Jovi\Localhost\_ClaudeCode`（上層資料夾不存在時自動建立）；結構預設：`backend/` + `frontend/`，後端專案名 `backend`
4. 是否初始化 git — 預設：是，含 `.gitignore`

### 二、資料庫（MSSQL）
5. 連線字串 — 預設：讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\_Project_Info\DB_DefaultConnection.txt` 的 `DefaultConnection`（`<專案名稱>` 替換為第 1 項；含明文密碼，由使用者以 `Secrets\Protect-Secrets.ps1` 輸入至 DPAPI 加密的 `secrets.json`，不寫入 `appsettings.json`，見第 3 節第 4 步）；檔案不存在時為紅燈，詢問第 6、7 項
6. SQL Server 執行個體與資料庫名稱 — 預設：同第 5 項（資料庫 `<專案名稱>Db`）
7. 驗證方式：Windows 整合驗證／SQL 帳密 — 預設：同第 5 項
8. 建立後是否直接執行 Migration 建表 — 預設：是

**將建立的資料表**：`references\basic-tables.md` 的基本資料表與種子資料（「採用設定摘要」或紅燈詢問時須完整列出）。

- 第 23 項有業務功能時，另列出該功能的資料表與欄位（含資料表與欄位描述）；業務資料表一律加上 `CreatedAt`、`UpdatedAt`（規則見通用規範「後端架構與目錄規範」），`Project_Info.txt` 未列也要補上。

### 三、預設帳號（種子資料）
9. 帳號、Email、顯示名稱：
   - 管理員 — 預設帳號：`skyeyes`；Email：`jovi@skyeyes.tw`；顯示名稱：`系統管理員`
   - 一般使用者（訪客群組，只能檢視）— 預設帳號：`guest`；Email：`guest@skyeyes.tw`；顯示名稱：`訪客`
10. 初始密碼（建表時寫入雜湊，須符合密碼規則）：
   - 管理員 — 預設：`J@vi1212`
   - 一般使用者 — 預設：`Guest@1234`（初始密碼為已知值，完成回報與專案 CLAUDE.md 待辦須提醒正式上線前停用或變更）

### 四、安全參數（寫入 `appsettings.json`）
11. 登入錯誤鎖定 — 預設：15 分鐘內錯 5 次，鎖定 15 分鐘
12. 密碼歷程／期限／到期提醒 — 預設：前 3 次不得重複、180 天須變更、到期前 10 天起每日寄送即將到期通知（`Security:Password:ChecklogintimeSendMailDay`，0 為不寄送）
13. JWT 有效時間 — 預設：60 分鐘
14. 重設密碼連結時效與申請頻率 — 預設：10 分鐘；同帳號 5 分鐘內限申請 1 次
15. 登入速率限制 — 預設：每 IP 每分鐘 10 次
16. 登入與忘記密碼是否使用驗證碼 — 預設：是（後端以 SkiaSharp 產生的圖形驗證碼，5 碼；兩者共用 `Security:Login:CaptchaEnabled`）

系統錯誤紀錄與系統異動歷程的保留天數固定寫入 `BasicExceptionlog:RetentionDays = 30`、`BasicSyslog:RetentionDays = 30`，不列入詢問項目。

### 五、郵件（忘記密碼）
17. SMTP：主機、Port、SSL、寄件者名稱與地址、帳密 — 預設：讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\_Project_Info\SendMail_Info.txt`（`Smtp` 區段，`<專案名稱>` 替換為第 1 項；`Password` 為明文，由使用者以 `Secrets\Protect-Secrets.ps1` 輸入，`appsettings.json` 的 `Password` 維持空字串）；檔案不存在時先寫入本機檔案（`Enabled = false`）
18. 前端網址（重設連結取自設定檔，須含部署子路徑）— 預設：`http://localhost/<專案名稱>`；`Project_Info.txt` 的 `正式網址` 有填時一併寫入

### 六、部署
19. 部署方式：IIS（產生 `web.config` 移除標頭，需 IIS 10+）／Kestrel 獨立執行 — 預設：`Project_Info.txt` 的 `部署方式`，留白為 IIS；部署子路徑預設 `/<專案名稱>/`（站台根目錄為 `/`）
20. 前後端是否同源 — 預設：同源（SPA 由後端 `wwwroot` 提供，不開 CORS）；分開部署時提供來源白名單
21. 是否附發佈用 `.ps1` 腳本並於建立完成後發佈 — 預設：是（以 `publish-project` skill 的範本建立，UTF-8 with BOM；驗證完成後依 `publish-project` 流程執行一次發佈並測試發佈結果，見第 5 節）

### 七、功能範圍
22. 第一版基本功能 — 預設：登入／登出、忘記密碼、逾期變更密碼、使用者管理、群組與權限管理
23. 其他業務功能：功能名稱與主要欄位（依規範產生 Controller／Service／DTO／Model 與前端功能資料夾）— 預設：`Project_Info.txt` 的 `業務功能`，留白為無
24. 版面需求 — 側邊選單 + 頂列的後台版面（使用範本時沿用範本版面）；主色、Logo 取自 `Project_Info.txt` 的 `主色`、`Logo`（Logo 填檔案路徑），留白時：使用範本沿用範本樣式（主色 `#1e6fd9`、側邊選單顯示系統名稱文字），不使用範本則自行採用預設樣式
   - 主色須為 6 碼 Hex（如 `#16A34A`），作為色階的 `600`。填中文色名時採 Tailwind 同名色系的 `600`（紅 `red`、橙 `orange`、黃 `amber`、綠 `green`、青 `teal`、藍 `blue`、靛 `indigo`、紫 `violet`、粉 `pink`、灰 `slate`），並於「採用設定摘要」列出換算後的 Hex；無法對應的值為紅燈，詢問 Hex 色碼

### 八、建立方式
25. 是否使用範本 — 預設：`Project_Info.txt` 的 `使用範本`，留白為「是」（複製 `templates\project\`，程式與 UI 和範本一致）；「否」時依 `no-template.md` 重新產生

## 3. 建立專案（使用範本）

第 25 項為「否」時跳過本節，改依 `no-template.md` 建立，完成後接第 4 節驗證與第 5 節發佈。

燈號判斷完成（全部綠燈，或紅燈已取得回覆）後依序建立，每完成一個階段簡短回報，不中途詢問。以下 `<範本>` 指 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\new-project\templates`。

範本已包含規範要求的所有基本功能與資安設定（JWT 驗證、預設 `[Authorize]`、權限查資料庫、全域例外處理與系統錯誤紀錄（`BasicExceptionlog` 寫入與每日轉存）、系統異動歷程（`BasicSyslog` 自動寫入與轉存）、各狀態碼的 `ApiResponse`、安全標頭、速率限制、驗證碼、DPAPI 機密檔讀取（`Extensions/SecretStore.cs`）與 `Secrets\Protect-Secrets.ps1`、單一密碼設定方法、登出撤銷 JWT（`BasicLogoutlog`）、密碼即將到期通知（背景服務與 `BasicChecklogintimeSendMailLog`）、郵件範本、前端 interceptor 與登入狀態、部署子路徑、`web.config`），不需另外撰寫。

1. **複製範本**：
   - `Copy-Item -LiteralPath "<範本>\project" -Destination "<專案目錄>" -Recurse`（目標目錄不存在時會一併建立；上層資料夾不存在時先以 `New-Item -ItemType Directory` 建立）。
   - 發佈腳本另外複製：`Copy-Item -LiteralPath "D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\publish-project\templates\publish.ps1" -Destination "<專案目錄>\publish.ps1"`（範本為 UTF-8 with BOM，複製即保留）。
2. **產生密碼雜湊**：將 `<範本>\keygen` 以 `Copy-Item -Recurse` 複製到 scratchpad，執行 `dotnet run --project <scratchpad>\keygen\keygen.csproj -- "<第 10 項管理員密碼>" "<第 10 項一般使用者密碼>"`，取得 `AdminPasswordHash`、`GuestPasswordHash`，只用於填入範本，不寫入回報。（JWT 金鑰由 `Protect-Secrets.ps1` 自動產生，不由 keygen 處理。）
3. **替換佔位符**：以 Edit 工具將範本中的 `__名稱__` 換成實際值：

   | 佔位符 | 值 | 所在檔案 |
   | --- | --- | --- |
   | `__PROJECT_NAME__` | 第 1 項 | `backend/appsettings.json`、`backend/Extensions/SecretStore.cs`（DPAPI entropy）、`Secrets/Protect-Secrets.ps1`（`$ProjectName`，須與前者一致）、`frontend/.env`、`CLAUDE.md` |
   | `__PROJECT_NAME_LOWER__` | 第 1 項轉小寫 | `frontend/package.json`、`frontend/package-lock.json`（兩處） |
   | `__PROJECT_PURPOSE__` | 第 2 項 | `CLAUDE.md` |
   | `__BACKEND_PORT__` | 5100～5999 中未被其他專案使用的埠號 | `backend/Properties/launchSettings.json`、`frontend/vite.config.ts`、`CLAUDE.md` |
   | `__FRONTEND_URL__` | 第 18 項（`正式網址` 有填時用正式網址，否則 `http://localhost/<專案名稱>`） | `backend/appsettings.json`、`CLAUDE.md` |
   | `__SMTP_ENABLED__`、`__SMTP_HOST__`、`__SMTP_PORT__`、`__SMTP_USE_SSL__`、`__SMTP_SENDER_NAME__`、`__SMTP_SENDER_EMAIL__`、`__SMTP_USERNAME__` | 第 17 項（`SendMail_Info.txt` 不存在時 `Enabled` 為 `false`、其餘留空字串、Port `587`、UseSsl `true`） | `backend/appsettings.json` |
   | `__SEED_YEAR__`、`__SEED_MONTH__`、`__SEED_DAY__` | 建立專案當日（數字，不補 0） | `backend/Data/SeedData.cs` |
   | `__SEED_DATE__` | 建立專案當日（`yyyy-MM-dd`） | `CLAUDE.md` |
   | `__ADMIN_USERNAME__`、`__ADMIN_EMAIL__`、`__ADMIN_DISPLAY_NAME__` | 第 9 項管理員 | `backend/Data/SeedData.cs`（帳號為常數，一處）、`CLAUDE.md` |
   | `__ADMIN_PASSWORD_HASH__` | keygen 輸出的 `AdminPasswordHash` | `backend/Data/SeedData.cs` |
   | `__GUEST_USERNAME__`、`__GUEST_EMAIL__`、`__GUEST_DISPLAY_NAME__` | 第 9 項一般使用者 | `backend/Data/SeedData.cs`（帳號為常數，一處）、`CLAUDE.md`（帳號兩處） |
   | `__GUEST_PASSWORD_HASH__` | keygen 輸出的 `GuestPasswordHash` | `backend/Data/SeedData.cs` |
   | `__DB_SERVER__`、`__DB_NAME__`、`__DB_AUTH__` | 第 6、7 項（`__DB_AUTH__` 為「SQL 帳密驗證」或「Windows 整合驗證」） | `CLAUDE.md` |
   | `__DEPLOY_DESCRIPTION__` | 第 19 項：「IIS（需 IIS 10 以上與 ASP.NET Core Hosting Bundle）」或「Kestrel 獨立執行」 | `CLAUDE.md` |

   - `Secrets/Protect-Secrets.ps1` 須維持 UTF-8 with BOM：替換後檢查前 3 個位元組為 `EF BB BF`（規範檢查 hook 也會提示），遺失時以 PowerShell 重新以含 BOM 的 UTF-8 寫回。
   - 替換完成後以 Grep 搜尋 `__[A-Z0-9_]+__`（排除 `node_modules`），須為 0 筆。
4. **機密檔（人工產生，固定暫停點）**：機密值不經 Claude，也不放在命令列參數，由使用者在本機執行腳本輸入。
   - 停下並請使用者執行以下指令（開發機，**不加** `-AppPoolName`），一次貼一行：

     ```powershell
     powershell -ExecutionPolicy Bypass -File "<專案目錄>\Secrets\Protect-Secrets.ps1"
     ```

   - 同時告知各項的來源，**不顯示明文**：
     - `ConnectionStrings:DefaultConnection`：`_Project_Info\DB_DefaultConnection.txt` 的 `DefaultConnection`，`<專案名稱>` 換成第 1 項；未含 `TrustServerCertificate` 時加上 `TrustServerCertificate=True;`（SqlClient 預設加密連線，本機 SQL Server 為自簽憑證）。
     - `Jwt:Key`：自動產生，不需輸入。
     - `Smtp:Password`：`_Project_Info\SendMail_Info.txt` 的 `Password`；檔案不存在時直接按 Enter 跳過。
     - 輸入時畫面不顯示字元；貼上用滑鼠右鍵，不要按 Ctrl+V。
   - 使用者回覆完成後，執行 `powershell -NoProfile -ExecutionPolicy Bypass -File "<專案目錄>\Secrets\Protect-Secrets.ps1" -Verify`，必要項目須為 OK（結束代碼 0）；失敗時列出結果請使用者重新執行，不自行產生或修改 `secrets.json`。
   - 等待期間可先完成不需要資料庫的第 5～7 步；第 8 步 Migration 與第 4 節驗證須在 `-Verify` 通過後才執行。
   - Claude 不代為產生 `secrets.json`（不以管線或參數傳入明文），也不把明文寫入專案任何檔案或回報內容。
5. **主色與 Logo**（第 24 項，留白則略過）：
   - 主色：將 `frontend/src/style.css` 的 `@theme` 中 `--color-primary-50`～`--color-primary-900` 換成以主色為 `600` 的同色系深淺；郵件範本 `backend/Template/ResetPassword.html`、`backend/Template/PasswordExpireNotice.html` 按鈕的 `background` 一併換成主色。
   - Logo：複製圖檔至 `frontend/src/assets/logo.<副檔名>`，在 `frontend/src/layouts/AdminLayout.vue` 側邊選單標題與 `frontend/src/views/Login/Index.vue` 標題前加上 `<img>`（以 `import logoUrl from '@/assets/logo.<副檔名>'` 引用，`alt` 為系統名稱），保留系統名稱文字；`frontend/index.html` 加上 `<link rel="icon" href="/src/assets/logo.<副檔名>" />`。
6. **業務功能**（第 23 項，留白則略過）：先讀 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\add-feature\SKILL.md`，依其第 1.1 節整理規格、第 2.1 節（後端）、第 2.2 節（前端）與第 2.4 節（文件）建立，比照範本的使用者管理（`BasicUsers`）。Migration 不另外新增，併入第 8 步的 `InitialCreate`；規格不明的紅燈已於第 2 節判斷，這裡不重複詢問。
7. **安裝前端套件**：`npm ci --prefix <frontend 絕對路徑>`（依範本的 `package-lock.json` 安裝，不升級版本）。
   - **SBOM 工具版本**（CycloneDX，發佈腳本產生 SBOM 用）：建立時自動選用「發佈滿 14 天的最新穩定版」並鎖定於專案的 `dotnet-tools.json`，之後不自動切換（發佈腳本只提醒新版）。
     1. 以 `curl -s https://api.nuget.org/v3-flatcontainer/cyclonedx/index.json` 取得版本清單，排除含 `-` 的預發佈版，由新到舊以 `curl -s https://api.nuget.org/v3/registration5-semver1/cyclonedx/<版本>.json` 讀取 `published`，取第一個早於「今天 - 14 天」的版本。
     2. 與範本的版本不同時，執行 `dotnet tool update CycloneDX --version <版本> --tool-manifest <專案目錄>\dotnet-tools.json --allow-downgrade`。
     3. 第 5 節發佈時會實際以此版本產生 SBOM；若該版本無法在本機 .NET SDK 執行，改用前一個符合條件的版本重試 1 次，仍失敗為紅燈。
     4. 無法連線 NuGet 時沿用範本的版本，於完成回報註明。完成回報列出選用的版本與其發佈日期；選用版本比範本新時，提醒使用者同步更新範本的 `dotnet-tools.json`。
8. **Migration**（第 8 項為是時）：`dotnet ef migrations add InitialCreate --project <backend 絕對路徑>\backend.csproj --startup-project <backend 絕對路徑>\backend.csproj --output-dir Data/Migrations`，再 `dotnet ef database update --project <backend 絕對路徑>\backend.csproj --startup-project <backend 絕對路徑>\backend.csproj`（須指定 `--startup-project`，否則目前目錄若為其他 .NET 專案會被當成啟動專案）；確認產生的 Migration 不含明文密碼。建表後以 `sqlcmd` 唯讀查詢 `sys.extended_properties`，確認每張資料表與每個欄位都有 `MS_Description`（`__EFMigrationsHistory` 除外）。
9. **git**：`git init <專案目錄>`（範本已含 `.gitignore`）；**不 commit**，於完成回報提醒使用者自行 commit。

## 4. 驗證

- 使用範本時：佔位符已全部替換（Grep `__[A-Z0-9_]+__` 為 0 筆）。
- `dotnet build`、`npm run build` 皆須成功；第 8 項為是時執行 Migration。失敗時自行修正，2 次仍失敗為紅燈，停下回報錯誤並詢問。使用範本時，範本本身的問題（非佔位符或業務功能造成）修正後，於回報中提醒使用者同步更新範本。
- 可啟動時實際啟動後端（背景執行）驗證。**驗證只做不留下資料的請求**，建完的資料庫只含種子資料。依序執行（腳本位於 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\scripts\`，用法見各腳本開頭）：
  1. **筆數基準**（`sqlcmd` 可用時）：以唯讀查詢記錄每張資料表的筆數（如 `SELECT t.name, SUM(p.rows) FROM sys.tables t JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1) GROUP BY t.name`）。
  2. **基本檢查**（驗證碼依設定啟用）：`dotnet run --project <backend 絕對路徑>` 背景啟動，執行 `node <scripts>\project-smoke.js --base http://localhost:<port>`，檢查回應標頭、`ApiResponse` 格式、401（無 Token、無效 Token）、`/api` 不存在路徑 404、錯誤 Content-Type 回 415、JSON 格式錯誤、缺少 Body、模型驗證、驗證碼圖片與驗證碼錯誤（不計入錯誤次數），最後連續送出登入請求直到 429。429 一律最後測：速率限制的計數存在記憶體，同一個後端程序之後的登入會被擋。完成後停止後端。
  3. **登入與功能檢查**：以命令列參數關閉驗證碼重新啟動（`dotnet run --project <backend 絕對路徑> -- --Security:Login:CaptchaEnabled=false`，`Program.cs` 須以 `WebApplication.CreateBuilder(args)` 讀取命令列設定；重新啟動也會重設速率限制計數），執行：
     - `node <scripts>\project-smoke.js --base <網址> --admin <管理員帳號>:<密碼> --guest <一般使用者帳號>:<密碼> --skip-basic --skip-rate-limit`：管理員登入直接回傳 JWT 與 `expiresAt`（`requirePasswordChange` 為 `false`）、`/api/auth/me` 回 200；一般使用者的 `basicPermissionNames` 只有 `*.read`、`GET /api/basicusers` 回 200、`POST /api/basicusers` 送空物件回 403（授權在模型驗證前攔截，不會寫入資料）。
     - 對 `basicusers`、`basicgroups` 與第 23 項的每個業務功能各執行 `node <scripts>\api-smoke.js --base <網址> --feature <功能> --admin ... --guest ...`（**不加 `--write`**）：分頁格式、404、**異動歷程端點 `GET /api/<功能>/{id}/basicsyslogs` 回 200**、模型驗證、訪客 403。
     - 腳本任一項失敗即依失敗訊息修正後重新執行；完成後停止後端。
  4. **筆數比對**：再以唯讀查詢讀取每張資料表的筆數，與第 1 步比對：
     - `BasicExceptionlog` 增加：代表驗證過程發生未處理例外（500）。依 Log 找出原因修正、重新執行失敗的檢查；這些紀錄是系統自動寫入的錯誤紀錄，**保留且不視為紅燈、不停下詢問**，於完成回報列出 Id、MethodName 與修正內容（超過保留天數後自動轉存）。
     - 其他資料表筆數有變動（含 `BasicSyslog`、`BasicLoginErrlog`、`BasicPwdlog`、`BasicChecklogintimeSendMailLog`、`BasicLogoutlog` 與業務資料表；新專案的密碼歷程為建立當日，不在通知區間，不會寄送到期通知）：視為破壞性動作的紅燈，停下詢問。
     - `sqlcmd` 無法使用時略過第 1、4 步，於完成回報註明「未比對資料筆數」。
  - 不測：完成逾期變更或重設密碼、帳密錯誤登入（會寫入 `BasicLoginErrlog`）、新增／編輯／刪除資料（`api-smoke.js --write`）、寄送郵件。這些流程只做程式檢視，於回報中列為「未實測」。
  - 不以 `sqlcmd` 或其他方式異動資料庫資料。
- 執行 `owasp-check` skill 檢查整個專案，將結果附在完成回報中（發現問題直接修正，不另外詢問；涉及第 2 節紅燈條件時才詢問）。修正後重新 `dotnet build` 確認成功。

## 5. 發佈（第 21 項為是時）

驗證與 `owasp-check` 完成後執行，讓發佈結果包含所有修正。`publish-project` 設有 `disable-model-invocation`，無法以 Skill 工具呼叫：先以 Read 讀取 `D:\Jovi\Localhost\_ClaudeCode\_Claude_Standards\skills\publish-project\SKILL.md`，依其流程執行，下列項目依本節調整：

1. **發佈前**（`publish-project` 第 1 節）：
   - 略過「工作目錄須已 commit」：新專案依第 3 節不 commit，本次發佈僅供驗證，於回報中註明「發佈結果未對應 commit，正式部署前請 commit 後重新發佈」。
   - `appsettings.json` 檢查只列出結果、不改設定值；`正式網址` 留白時 `App:FrontendUrl` 為 `localhost` 屬預期，列為待辦，不視為紅燈。
   - `VITE_APP_BASE` 已由佔位符設定，確認為 `/<專案名稱>/`；`owasp-check` 已於第 4 節執行，不重複。
2. **執行發佈**：先停止第 4 節啟動的所有背景後端（避免輸出目錄被鎖住），以 `powershell -NoProfile -File "<專案目錄>\publish.ps1" -SkipNpmInstall` 執行（第 3 節已 `npm ci`）。失敗時不修改腳本繞過，依 `publish-project` 列出的常見原因排查；排除後仍失敗為紅燈，停下回報錯誤輸出。
3. **測試發佈結果**：以 `dotnet <publish 絕對路徑>\backend.dll --environment Production --contentRoot <publish 絕對路徑> --urls http://localhost:<port> --SecretsFile=<專案目錄>\Secrets\secrets.json` 背景啟動（須指定 `--contentRoot`，否則找不到 `appsettings.json` 與 `wwwroot`；`appsettings.json` 的 `SecretsFile` 為正式機路徑，測試時以命令列改指開發機的機密檔），確認：
   - 子路徑首頁（`/` 與 SPA 路由，如 `/login`）回 200 且 `index.html` 為 `Cache-Control: no-cache`，內容的資源路徑使用 `/<專案名稱>/assets/`。
   - `/swagger` 與不存在的檔案路徑（如 `/missing.js`）回 404。
   - API 回應含安全標頭、無 `Server` 標頭。
   - 測試完畢即停止程式。測試指令勿 `cd` 進 `publish/`，否則該目錄被占用，下次發佈無法清除。
4. **回報**：依 `publish-project` 第 3 節列出輸出目錄、檔案數量、大小、部署子路徑與 IIS 部署提醒（第 19 項為 Kestrel 時改列 Kestrel 提醒）。

## 6. 完成回報

明確列出：已完成項目、未執行的步驟與原因、驗證腳本結果與資料筆數比對（驗證期間新增的 `BasicExceptionlog` 列出 Id、MethodName 與修正內容）、預設管理員與一般使用者帳號（提醒一般使用者正式上線前停用或變更密碼）、機密檔說明（`Secrets\secrets.json` 已以 DPAPI 產生且不進版控；正式機須將 `Secrets\` 搬到網站資料夾外（預設 `D:\Secrets\<專案名稱>\`）並以 `-AppPoolName` 重新產生，路徑不同時調整 `SecretsFile`）、`owasp-check` 結果、發佈結果與部署提醒，以及「尚未 commit，請確認後自行 commit；正式部署前 commit 後重新發佈」。

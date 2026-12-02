<#
.SYNOPSIS
    產生／驗證本專案的機密檔 secrets.json（連線字串、JWT 金鑰、SMTP 密碼）。

.DESCRIPTION
    以 Windows DPAPI（LocalMachine）加密，值存為 "DPAPI:<Base64>"；只能在產生它的主機解密，
    請在「執行網站的那台主機」上執行本腳本。換主機或新增主機時，在該主機重新執行，不可複製其他主機的 secrets.json。

    - 以 Read-Host -AsSecureString 輸入：畫面不顯示、不留在 PowerShell 歷程。
    - 直接按 Enter：保留 secrets.json 既有的值（Jwt:Key 沒有既有值時自動產生）。
    - 連線字串輸入明文，例如 "Server=...;Database=...;User Id=...;Password=...;TrustServerCertificate=True;"。
    - 刻意不提供「解密成明文」的功能。
    - $ProjectName（entropy）與設定鍵須與 backend\Extensions\SecretStore.cs 一致。
    - 本檔須存為 UTF-8 with BOM（Windows PowerShell 5.1 會把無 BOM 的檔案當成 ANSI）。

.PARAMETER OutFile
    secrets.json 的路徑，預設為本腳本所在資料夾的 secrets.json；須與 appsettings 的 SecretsFile 一致。

.PARAMETER Verify
    只檢查 OutFile 內每個值能否在本機解密（顯示 OK／FAIL 與長度，不顯示值）。

.PARAMETER NewJwtKey
    重新產生 JWT 金鑰（更換後所有使用者須重新登入）。

.PARAMETER AppPoolName
    正式機使用：將檔案權限限制為 "IIS APPPOOL\<名稱>" 唯讀，以及 Administrators、SYSTEM。
    開發機不要加：一般權限的帳號（含 dotnet run）會無法讀取。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Protect-Secrets.ps1
    powershell -ExecutionPolicy Bypass -File .\Protect-Secrets.ps1 -AppPoolName "集區名稱"
    powershell -ExecutionPolicy Bypass -File .\Protect-Secrets.ps1 -Verify
#>
param(
    [string]$OutFile = (Join-Path $PSScriptRoot 'secrets.json'),
    [switch]$Verify,
    [switch]$NewJwtKey,
    [string]$AppPoolName
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security

$ProjectName = '__PROJECT_NAME__'
$Prefix  = 'DPAPI:'
$Entropy = [Text.Encoding]::UTF8.GetBytes($ProjectName)
$Scope   = [System.Security.Cryptography.DataProtectionScope]::LocalMachine

# 設定鍵（"區段:鍵" 對應巢狀 JSON）；Required 為網站啟動必要值
$SecretKeys = @(
    @{ Key = 'ConnectionStrings:DefaultConnection'; Required = $true;  Hint = '資料庫連線字串' },
    @{ Key = 'Jwt:Key';                             Required = $true;  Hint = 'JWT 簽章金鑰（Base64，Enter 自動產生）' },
    @{ Key = 'Smtp:Password';                       Required = $false; Hint = 'SMTP 密碼（不寄信可留白）' }
)

function Get-NestedValue($Obj, [string]$Key) {
    $cur = $Obj
    foreach ($part in $Key.Split(':')) {
        if ($null -eq $cur) { return $null }
        $prop = $cur.PSObject.Properties[$part]
        if ($null -eq $prop) { return $null }
        $cur = $prop.Value
    }
    return $cur
}

function Set-NestedValue([System.Collections.Specialized.OrderedDictionary]$Root, [string]$Key, [string]$Value) {
    $parts = $Key.Split(':')
    $cur = $Root
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        if (-not $cur.Contains($parts[$i])) { $cur[$parts[$i]] = [ordered]@{} }
        $cur = $cur[$parts[$i]]
    }
    $cur[$parts[-1]] = $Value
}

function Protect-Value([string]$Plain) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($Plain)
    $enc = [System.Security.Cryptography.ProtectedData]::Protect($bytes, $Entropy, $Scope)
    return $Prefix + [Convert]::ToBase64String($enc)
}

# 回傳解密後的明文；無法在本機解密時回傳 $null
function Unprotect-Value([string]$Stored) {
    try {
        $raw = [Convert]::FromBase64String($Stored.Substring($Prefix.Length))
        return [Text.Encoding]::UTF8.GetString([System.Security.Cryptography.ProtectedData]::Unprotect($raw, $Entropy, $Scope))
    } catch {
        return $null
    }
}

function Read-Secret([string]$Prompt) {
    $secure = Read-Host -Prompt $Prompt -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

function New-JwtKey {
    $bytes = New-Object byte[] 64
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return [Convert]::ToBase64String($bytes)
}

# 回傳錯誤訊息；格式正確時回傳 $null。
# 傳統主控台（conhost）在 Read-Host -AsSecureString 按 Ctrl+V 不是貼上，而是存入控制字元 0x16，請改用滑鼠右鍵貼上。
function Test-Input([string]$Key, [string]$Plain) {
    if ($Plain -match '[\x00-\x1F\x7F]') {
        return '含控制字元（Ctrl+V 在此無法貼上，請用滑鼠右鍵貼上）。'
    }
    if ($Key -eq 'ConnectionStrings:DefaultConnection' -and -not ($Plain.Contains(';') -and $Plain.Contains('='))) {
        return '不是連線字串（應為 "Server=...;Database=...;..."）。'
    }
    if ($Key -eq 'Jwt:Key') {
        try { $len = [Convert]::FromBase64String($Plain).Length } catch { return '不是 Base64 字串。' }
        if ($len -lt 32) { return '金鑰長度不足（Base64 解碼後須至少 32 位元組）。' }
    }
    return $null
}

$Existing = $null
if (Test-Path -LiteralPath $OutFile) {
    $Existing = [IO.File]::ReadAllText($OutFile) | ConvertFrom-Json
}

# ---------- 驗證 ----------
if ($Verify) {
    if ($null -eq $Existing) { Write-Host "找不到檔案：$OutFile" -ForegroundColor Red; exit 1 }
    $fail = 0
    foreach ($item in $SecretKeys) {
        $key = $item.Key
        $v = Get-NestedValue $Existing $key
        if ([string]::IsNullOrEmpty($v)) {
            if ($item.Required) {
                Write-Host ("{0,-40} 未設定（必要）" -f $key) -ForegroundColor Red
                $fail++
            } else {
                Write-Host ("{0,-40} 未設定" -f $key) -ForegroundColor DarkGray
            }
        } elseif (-not $v.StartsWith($Prefix)) {
            Write-Host ("{0,-40} 未加密" -f $key) -ForegroundColor Yellow
            $fail++
        } else {
            $plain = Unprotect-Value $v
            if ($null -eq $plain) {
                Write-Host ("{0,-40} FAIL（無法解密，可能在其他主機產生）" -f $key) -ForegroundColor Red
                $fail++
            } else {
                $err = Test-Input $key $plain
                if ($null -eq $err) {
                    Write-Host ("{0,-40} OK（長度 {1}）" -f $key, $plain.Length) -ForegroundColor Green
                } else {
                    Write-Host ("{0,-40} 內容錯誤：{1}" -f $key, $err) -ForegroundColor Red
                    $fail++
                }
            }
            $plain = $null
        }
    }
    if ($fail -gt 0) { exit 1 } else { exit 0 }
}

# ---------- 產生／更新 ----------
Write-Host "輸出：$OutFile"
Write-Host '直接按 Enter 保留既有的值。輸入時畫面不顯示任何字元。'
Write-Host '貼上請用滑鼠右鍵（此輸入框按 Ctrl+V 不會貼上）。' -ForegroundColor Yellow
Write-Host ''

$Result = [ordered]@{}
foreach ($item in $SecretKeys) {
    $key = $item.Key
    $old = if ($null -ne $Existing) { Get-NestedValue $Existing $key } else { $null }
    $plain = $null

    if ($key -eq 'Jwt:Key' -and ($NewJwtKey -or [string]::IsNullOrEmpty($old))) {
        $plain = New-JwtKey
        Write-Host ("{0}：已自動產生" -f $key) -ForegroundColor DarkGray
    } else {
        $hint = if ([string]::IsNullOrEmpty($old)) { '' } else { ' [Enter = 保留]' }
        while ($true) {
            $plain = Read-Secret ("{0}（{1}）{2}" -f $key, $item.Hint, $hint)
            if ([string]::IsNullOrEmpty($plain)) {
                if ($item.Required -and [string]::IsNullOrEmpty($old)) {
                    Write-Host '  必要項目，請輸入。' -ForegroundColor Red
                    continue
                }
                break
            }
            $err = Test-Input $key $plain
            if ($null -eq $err) {
                Write-Host ("  長度 {0}" -f $plain.Length) -ForegroundColor DarkGray
                break
            }
            Write-Host ("  {0}請重新輸入。" -f $err) -ForegroundColor Red
            $plain = $null
        }
    }

    if (-not [string]::IsNullOrEmpty($plain)) {
        Set-NestedValue $Result $key (Protect-Value $plain)
    } elseif (-not [string]::IsNullOrEmpty($old)) {
        Set-NestedValue $Result $key $old
    }
    $plain = $null
}
[GC]::Collect()

$dir = Split-Path -Parent $OutFile
if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$json = $Result | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($OutFile, $json, (New-Object Text.UTF8Encoding $false))
Write-Host ''
Write-Host "已寫入：$OutFile" -ForegroundColor Green

if ($AppPoolName) {
    & icacls $OutFile /inheritance:r /grant:r ("IIS APPPOOL\" + $AppPoolName + ":(R)") "*S-1-5-32-544:(F)" "*S-1-5-18:(F)" | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host 'icacls 失敗（請以系統管理員身分執行）' -ForegroundColor Red; exit 1 }
    Write-Host "已設定權限：IIS APPPOOL\$AppPoolName（唯讀）、Administrators、SYSTEM" -ForegroundColor Green
}

Write-Host ''
Write-Host '下一步：以 -Verify 確認，再重新啟動網站（網站只在啟動時讀取機密檔）。'

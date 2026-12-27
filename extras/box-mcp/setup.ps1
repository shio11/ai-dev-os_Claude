<#
.SYNOPSIS
  Claude Code に Box 公式の MCP サーバーを登録する。

.DESCRIPTION
  引数なしで登録、-Check で診断（設定は変えない）、-Uninstall で取り外し。Client Secret はこのスクリプトでは受け取らない（Claude Code の伏せ字の入力欄に入れる）。

.PARAMETER ClaudeHome
  Claude Code の設定フォルダ（既定: 環境変数 CLAUDE_CONFIG_DIR、なければ %USERPROFILE%\.claude）

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\setup.ps1
  powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Check
#>
[CmdletBinding(DefaultParameterSetName = 'Install')]
param(
    [Parameter(ParameterSetName = 'Check')][switch]$Check,
    [Parameter(ParameterSetName = 'Uninstall')][switch]$Uninstall,
    [string]$ClaudeHome
)

$ErrorActionPreference = 'Stop'

$ServerName = 'box'
$ServerUrl = 'https://mcp.box.com'
$CallbackPort = 8768                 # 管理者への依頼文の Redirect URI と同じ番号
$MinVersion = [version]'2.1.231'     # 2.1.229 はログインの戻り先が合わず、Box に断られる
$TimeoutMs = 10000
$SignInHosts = 'mcp.box.com', 'account.box.com', 'api.box.com'
$FileHosts = 'upload.box.com', 'dl.boxcloud.com'
$RuleKinds = 'allow', 'ask', 'deny'
$PolicyDir = Join-Path $env:ProgramFiles 'ClaudeCode'
$PolicyKeys = 'HKLM:\SOFTWARE\Policies\ClaudeCode', 'HKCU:\SOFTWARE\Policies\ClaudeCode'

# --- ファイル ---
function Write-Utf8NoBom([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding $false))
}

function Read-JsonFile([string]$Path) {
    $text = if (Test-Path -LiteralPath $Path) { [System.IO.File]::ReadAllText($Path) } else { '' }
    if (-not $text.Trim()) { return [pscustomobject]@{} }
    try { return $text | ConvertFrom-Json }
    catch { throw "$Path を読めません（JSON の形が正しくありません）。直してから、もう一度実行してください。" }
}

function Save-JsonFile([string]$Path, $Data) {
    Write-Utf8NoBom $Path (($Data | ConvertTo-Json -Depth 100) + "`n")
}

function Resolve-ClaudeHome([string]$Given) {
    if ($Given) { return [System.IO.Path]::GetFullPath($Given) }
    if ($env:CLAUDE_CONFIG_DIR) { return $env:CLAUDE_CONFIG_DIR }
    return Join-Path $env:USERPROFILE '.claude'
}

# --- 権限 ---
function Get-BoxRules {
    return [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'permissions.json')).Replace('{{USER_NAME}}', (Split-Path $env:USERPROFILE -Leaf)) | ConvertFrom-Json
}

function Get-RuleList($Permissions, [string]$Kind) {
    return @($Permissions.$Kind | Where-Object { $_ })
}

function Set-RuleList($Target, [string]$Kind, $Rules) {
    if ($Target.PSObject.Properties[$Kind]) { $Target.$Kind = [object[]]@($Rules); return }   # 項目の並びを保つ
    $Target | Add-Member -Force -NotePropertyName $Kind -NotePropertyValue ([object[]]@($Rules))
}

# 足りない規則だけを足し、足した規則を返す
function Add-BoxRules($Settings, $Rules) {
    if ($null -eq $Settings.permissions) {
        $Settings | Add-Member -Force -NotePropertyName 'permissions' -NotePropertyValue ([pscustomobject]@{})
    }
    $added = [pscustomobject]@{}
    foreach ($kind in $RuleKinds) {
        $current = @(Get-RuleList $Settings.permissions $kind)
        $new = @(Get-RuleList $Rules $kind | Where-Object { $current -cnotcontains $_ })
        if ($new.Count -gt 0) { Set-RuleList $Settings.permissions $kind ($current + $new) }
        Set-RuleList $added $kind $new
    }
    return $added
}

function Remove-BoxRules($Settings, $Record) {
    if ($null -eq $Settings.permissions) { return }
    foreach ($kind in $RuleKinds) {
        $current = @(Get-RuleList $Settings.permissions $kind)
        $ours = @(Get-RuleList $Record $kind)
        $rest = @($current | Where-Object { $ours -cnotcontains $_ })
        if ($rest.Count -eq $current.Count) { continue }
        if ($rest.Count -gt 0) { Set-RuleList $Settings.permissions $kind $rest }
        else { $Settings.permissions.PSObject.Properties.Remove($kind) }
    }
    if (@($Settings.permissions.PSObject.Properties).Count -eq 0) { $Settings.PSObject.Properties.Remove('permissions') }
}

function Backup-Settings([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        Copy-Item -LiteralPath $Path "$Path.bak-box-mcp-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }
}

function Install-Permissions([string]$Root) {
    $path = Join-Path $Root 'settings.json'
    $recordPath = Join-Path $Root 'box-mcp-installed.json'
    $settings = Read-JsonFile $path
    $record = Read-JsonFile $recordPath
    $added = Add-BoxRules $settings (Get-BoxRules)
    foreach ($kind in $RuleKinds) {
        Set-RuleList $record $kind (@(Get-RuleList $record $kind) + @(Get-RuleList $added $kind))
    }
    New-Item -ItemType Directory -Force $Root | Out-Null
    Backup-Settings $path
    Save-JsonFile $recordPath $record
    Save-JsonFile $path $settings
}

function Uninstall-Permissions([string]$Root) {
    $path = Join-Path $Root 'settings.json'
    $recordPath = Join-Path $Root 'box-mcp-installed.json'
    if (-not (Test-Path -LiteralPath $recordPath)) { return }
    $settings = Read-JsonFile $path
    Remove-BoxRules $settings (Read-JsonFile $recordPath)
    Backup-Settings $path
    Save-JsonFile $path $settings
    Remove-Item -LiteralPath $recordPath
}

# --- スキル ---
function Get-SkillDir([string]$Root) { return Join-Path $Root 'skills\box-files' }
function Install-Skill([string]$Root) {
    $dir = Get-SkillDir $Root
    New-Item -ItemType Directory -Force $dir | Out-Null
    Copy-Item -Force (Join-Path $PSScriptRoot 'skill\SKILL.md') $dir
}

function Uninstall-Skill([string]$Root) {
    $file = Join-Path (Get-SkillDir $Root) 'SKILL.md'
    if (-not (Test-Path -LiteralPath $file)) { return }
    Remove-Item -LiteralPath $file
    if (-not (Get-ChildItem -Force (Get-SkillDir $Root))) { Remove-Item (Get-SkillDir $Root) }
}
# --- Claude Code（Invoke-Claude は出力の文字と、成功したかを返す。画面には出さない） ---
function Invoke-Claude([string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    $text = (& claude @Arguments 2>&1 | Out-String)
    return [pscustomobject]@{ Text = $text; Ok = ($LASTEXITCODE -eq 0) }
}

function ConvertTo-ClaudeVersion([string]$Text) {
    if ($Text -match '(\d+\.\d+\.\d+)') { return [version]$Matches[1] }
}

# 問題があれば文を返す。なければ空
function Get-ClaudeProblem {
    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
        return 'claude が見つかりません。Claude Code を入れたあと、新しいターミナルで実行してください。'
    }
    $version = ConvertTo-ClaudeVersion (Invoke-Claude '--version').Text
    if ($null -eq $version) { return 'Claude Code の版を読めませんでした。「claude --version」の結果を確かめてください。' }
    if ($version -lt $MinVersion) { return "Claude Code $version は古く、Box にログインできません。$MinVersion 以上に更新してください。" }
    return ''
}

function Test-ServerAdded { return (Invoke-Claude 'mcp', 'get', $ServerName).Ok }

# --- 会社の設定 ---
function Get-PolicyTexts([string]$Dir, [string[]]$Keys) {
    Get-ChildItem (Join-Path $Dir 'managed-settings.json'), (Join-Path $Dir 'managed-settings.d\*.json') -ErrorAction SilentlyContinue |
        ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }
    foreach ($key in $Keys) {
        (Get-ItemProperty -Path $key -ErrorAction SilentlyContinue).Settings | Where-Object { $_ } | ForEach-Object { [string]$_ }
    }
}

# Level は None（制限なし）・Warn（止められるかもしれない）・Block（使えない）
function Get-McpPolicy([string]$Dir, [string[]]$Keys) {
    $fixed = Join-Path $Dir 'managed-mcp.json'
    if (Test-Path -LiteralPath $fixed) {
        if ([System.IO.File]::ReadAllText($fixed).Contains('mcp.box.com')) {
            return [pscustomobject]@{ Level = 'Block'; Text = '会社の設定（managed-mcp.json）に、Box がすでに入っています。登録はせず、Claude Code の /mcp からログインしてください。' }
        }
        return [pscustomobject]@{ Level = 'Block'; Text = '会社の設定（managed-mcp.json）で、決められた MCP しか使えません。Claude Code の管理者に mcp.box.com の追加を頼んでください。' }
    }
    $names = 'allowedMcpServers', 'deniedMcpServers', 'allowManagedMcpServersOnly', 'managedMcpServers'
    $texts = @(Get-PolicyTexts $Dir $Keys)
    $found = @($names | Where-Object { $name = $_; @($texts | Where-Object { $_.Contains($name) }).Count -gt 0 })
    if ($found.Count -gt 0) {
        return [pscustomobject]@{ Level = 'Warn'; Text = "会社の設定に MCP の項目があります（$($found -join '、')）。登録を断られたら、Claude Code の管理者に mcp.box.com の許可を頼んでください。" }
    }
    return [pscustomobject]@{ Level = 'None'; Text = 'MCP の制限は見つかりません' }
}

# --- 診断 ---
function Write-Result([string]$Mark, [string]$Text) { Write-Output "[$Mark] $Text" }

# 応答の番号を返す。届かなければ理由の名前
function Get-HostStatus([string]$HostName) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $request = [Net.WebRequest]::Create("https://$HostName/")
    $request.Timeout = $TimeoutMs
    $request.AllowAutoRedirect = $false
    if ($request.Proxy) { $request.Proxy.Credentials = [Net.CredentialCache]::DefaultCredentials }
    try {
        $response = $request.GetResponse()
    } catch {
        $problem = $_.Exception
        while ($problem -and $problem -isnot [Net.WebException]) { $problem = $problem.InnerException }
        if (-not $problem) { return $_.Exception.GetType().Name }
        if (-not $problem.Response) { return [string]$problem.Status }
        $response = $problem.Response
    }
    $code = [int]$response.StatusCode   # 閉じたあとは読めない
    $response.Close()
    return $code
}

function Show-Network {
    foreach ($name in $SignInHosts + $FileHosts) {
        $status = Get-HostStatus $name
        if ($status -is [int] -and $status -ne 407) { Write-Result 'OK' "通信：$name に届きました（$status）" }
        elseif ($name -in $FileHosts) { Write-Result '注意' "通信：$name に届きません（$status）。Excel などの出し入れができません。ネットワークの管理者に許可を頼んでください。" }
        else { Write-Result 'NG' "通信：$name に届きません（$status）。ネットワークの管理者に許可を頼んでください。" }
    }
    $proxy = if ($env:HTTPS_PROXY) { 'あり' } else { 'なし' }
    Write-Result '注意' "環境変数 HTTPS_PROXY：$proxy（上の通信は Windows の設定で確かめています。Claude Code が使うのは環境変数のほうです）"
}

function Show-Environment([string]$Root) {
    $problem = Get-ClaudeProblem
    if ($problem) { Write-Result 'NG' $problem } else { Write-Result 'OK' "Claude Code の版：$(ConvertTo-ClaudeVersion (Invoke-Claude '--version').Text)" }
    $settings = Read-JsonFile (Join-Path $Root 'settings.json')
    $bedrock = if ($env:CLAUDE_CODE_USE_BEDROCK -or $settings.env.CLAUDE_CODE_USE_BEDROCK) { 'あり' } else { 'なし' }
    Write-Result 'OK' "Bedrock を使う設定：$bedrock"
    $policy = Get-McpPolicy $PolicyDir $PolicyKeys
    Write-Result @{ None = 'OK'; Warn = '注意'; Block = 'NG' }[$policy.Level] "会社の設定：$($policy.Text)"
}

function Show-Registration([string]$Root) {
    if (Get-Command claude -ErrorAction SilentlyContinue) {
        $server = Invoke-Claude 'mcp', 'get', $ServerName
        if (-not $server.Ok) { Write-Result 'NG' '登録：まだありません。引数なしで setup.ps1 を実行してください。' }
        elseif ($server.Text -match 'Connected') { Write-Result 'OK' '登録：Box につながっています' }
        elseif ($server.Text -match 'authentication') { Write-Result 'NG' "登録：ログインが要ります。「claude mcp login $ServerName」を実行してください。" }
        else { Write-Result 'NG' "登録：つながりません。「claude mcp get $ServerName」の結果を確かめてください。" }
    }
    $rules = Get-BoxRules
    $current = (Read-JsonFile (Join-Path $Root 'settings.json')).permissions
    $missing = @($RuleKinds | ForEach-Object { $kind = $_; $have = @(Get-RuleList $current $kind); Get-RuleList $rules $kind | Where-Object { $have -cnotcontains $_ } })
    if ($missing.Count -eq 0) { Write-Result 'OK' '権限：そろっています' } else { Write-Result 'NG' "権限：$($missing.Count) 件足りません。setup.ps1 をやり直してください。" }
    if (Test-Path (Join-Path (Get-SkillDir $Root) 'SKILL.md')) { Write-Result 'OK' 'スキル：あります' } else { Write-Result 'NG' 'スキル：ありません。setup.ps1 をやり直してください。' }
}

# --- 入口 ---
function Install-BoxMcp([string]$Root) {
    $problem = Get-ClaudeProblem
    if ($problem) { throw $problem }
    $policy = Get-McpPolicy $PolicyDir $PolicyKeys
    if ($policy.Level -eq 'Block') { throw $policy.Text }
    if ($policy.Level -eq 'Warn') { Write-Warning $policy.Text }
    if (Test-ServerAdded) { throw "「$ServerName」はもう登録されています。やり直すときは、先に -Uninstall を付けて実行してください。" }
    Read-JsonFile (Join-Path $Root 'settings.json') | Out-Null   # 読めない形なら、登録する前に止まる
    $clientId = (Read-Host 'Client ID（Box の管理画面で作った資格情報のもの）').Trim()
    if ($clientId -notmatch '^[A-Za-z0-9]+$') { throw 'Client ID は英数字だけです。Box の管理画面の値を確かめてください。' }
    Write-Host '次に、Client Secret を入れてください。貼り付けたあと Enter を1回押します（画面には何も出ません）。'
    & claude mcp add --transport http --scope user --client-id $clientId --client-secret --callback-port $CallbackPort $ServerName $ServerUrl
    if ($LASTEXITCODE -ne 0) { throw '登録できませんでした。上に出ている理由を確かめてください。権限とスキルは変えていません。' }
    Install-Permissions $Root
    Install-Skill $Root
    Write-Host 'ブラウザで Box にログインし、許可してください。'
    & claude mcp login $ServerName
    if ($LASTEXITCODE -ne 0) { throw "ログインが終わっていません。上に「client credentials are invalid」とあれば、Client Secret が違います。-Uninstall を付けて実行してから、登録をやり直してください。それ以外は「claude mcp login $ServerName」で、ログインだけをやり直せます。" }
    Write-Host '終わりました。Claude Code を起動し直して、/mcp に box が出ることを確かめてください。'
}

function Uninstall-BoxMcp([string]$Root) {
    if ((Get-Command claude -ErrorAction SilentlyContinue) -and (Test-ServerAdded)) {
        & claude mcp remove --scope user $ServerName
        if ($LASTEXITCODE -ne 0) { throw '登録を消せませんでした。上に出ている理由を確かめてください。権限とスキルは変えていません。' }
    }
    Uninstall-Permissions $Root
    Uninstall-Skill $Root
    Write-Host '取り外しました。Box の側の許可は、Box の「アカウント設定」の、連携しているアプリの一覧から取り消せます。'
}

function Invoke-Main {
    $root = Resolve-ClaudeHome $ClaudeHome
    if ($ClaudeHome) { $env:CLAUDE_CONFIG_DIR = $root }
    if ($Check) { Show-Environment $root; Show-Network; Show-Registration $root }
    elseif ($Uninstall) { Uninstall-BoxMcp $root }
    else { Install-BoxMcp $root }
}

if ($MyInvocation.InvocationName -ne '.') {
    try { Invoke-Main } catch { Write-Host "[NG] $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
}

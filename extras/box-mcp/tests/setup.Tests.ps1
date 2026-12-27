# 実行：Invoke-Pester .\tests（Windows PowerShell 5.1 と Pester 3.4）。claude と Box は呼ばない
$tool = Split-Path $PSScriptRoot
. (Join-Path $tool 'setup.ps1')

$Original = @'
{
  "env": { "CLAUDE_CODE_USE_BEDROCK": "1", "AWS_PROFILE": "work" },
  "permissions": { "allow": ["mcp__box__who_am_i", "Bash(git status)"], "defaultMode": "acceptEdits" },
  "hooks": { "Stop": [{ "hooks": [{ "type": "command", "command": "echo 終わり > a && b" }] }] },
  "language": "japanese"
}
'@

function New-Root([string]$Name, [string]$Settings) {
    $root = "$TestDrive\$Name"
    New-Item -ItemType Directory -Force $root | Out-Null
    if ($Settings) { Write-Utf8NoBom "$root\settings.json" $Settings }
    return $root
}
function ConvertTo-Flat($Data) { return $Data | ConvertTo-Json -Depth 100 -Compress }
function Read-Settings([string]$Root) { return Read-JsonFile "$Root\settings.json" }

Describe '権限を足す' {
    $root = New-Root 'add' $Original
    Install-Permissions $root
    $after = Read-Settings $root
    $before = $Original | ConvertFrom-Json

    It 'Bedrock の設定やフックなど、ほかの項目を変えない' {
        foreach ($name in 'env', 'hooks', 'language') { ConvertTo-Flat $after.$name | Should BeExactly (ConvertTo-Flat $before.$name) }
        $after.permissions.defaultMode | Should BeExactly 'acceptEdits'
    }
    It 'もとの規則を残し、同じ規則を重ねない' {
        $after.permissions.allow[1] | Should BeExactly 'Bash(git status)'
        @($after.permissions.allow | Where-Object { $_ -eq 'mcp__box__who_am_i' }).Count | Should Be 1
    }
    It '読む操作は許可、書く操作は確認、Box Drive は拒否になる' {
        $after.permissions.allow -contains 'mcp__box__get_file_content' | Should Be $true
        $after.permissions.ask -contains 'mcp__box__upload_*' | Should Be $true
        $after.permissions.deny -contains 'Read(~/Box/**)' | Should Be $true
    }
    It '利用者の名前の目印を置き換える' {
        (ConvertTo-Flat $after).Contains('{{') | Should Be $false
        $after.permissions.deny -contains "Bash(*Users/$(Split-Path $env:USERPROFILE -Leaf)/Box*)" | Should Be $true
    }
    It '控えを取る' {
        [IO.File]::ReadAllText((Get-ChildItem "$root\settings.json.bak-box-mcp-*")[0].FullName) | Should BeExactly $Original
    }
    It '2回動かしても増えない' {
        $first = [IO.File]::ReadAllText("$root\settings.json")
        Install-Permissions $root
        [IO.File]::ReadAllText("$root\settings.json") | Should BeExactly $first
    }
    It '外すと、足した分だけが消える（もとからあった box の規則は残る）' {
        Uninstall-Permissions $root
        ConvertTo-Flat (Read-Settings $root) | Should BeExactly (ConvertTo-Flat $before)
        Test-Path "$root\box-mcp-installed.json" | Should Be $false
    }
}

Describe '設定ファイルの状態' {
    It '設定ファイルがなければ作り、外すと空に戻る' {
        $root = New-Root 'none' ''
        Install-Permissions $root
        (Read-Settings $root).permissions.ask.Count | Should BeGreaterThan 0
        Uninstall-Permissions $root
        @((Read-Settings $root).PSObject.Properties).Count | Should Be 0
    }
    It '読めない形なら、書き換えずに止まる' {
        $root = New-Root 'broken' '{ "a": '
        { Install-Permissions $root } | Should Throw 'JSON の形'
        [IO.File]::ReadAllText("$root\settings.json") | Should BeExactly '{ "a": '
    }
    It '記録がなければ、外すときに何も変えない' {
        $root = New-Root 'norecord' $Original
        Uninstall-Permissions $root
        [IO.File]::ReadAllText("$root\settings.json") | Should BeExactly $Original
    }
}

Describe '権限の一覧' {
    $rules = Get-BoxRules
    It '変える操作を、自動の許可に入れない' {
        $writes = $rules.allow | Where-Object { $_ -match '__(add|copy|create|delete|move|set|update|upload)_|_url$' }
        @($writes).Count | Should Be 0
    }
    It 'MCP の規則は、登録する名前と合っている' {
        @($rules.allow + $rules.ask | Where-Object { -not $_.StartsWith("mcp__${ServerName}__") }).Count | Should Be 0
    }
}

Describe 'スキル' {
    It '置いて、外せる' {
        $root = New-Root 'skill' ''
        Install-Skill $root
        Test-Path "$root\skills\box-files\SKILL.md" | Should Be $true
        Uninstall-Skill $root
        Test-Path "$root\skills\box-files" | Should Be $false
    }
}

Describe 'Claude Code と会社の設定' {
    It '版を読み取り、古さを比べられる' {
        ConvertTo-ClaudeVersion '2.1.353 (Claude Code)' | Should Be ([version]'2.1.353')
        (ConvertTo-ClaudeVersion '2.1.99 (Claude Code)') -lt $MinVersion | Should Be $true
        ConvertTo-ClaudeVersion 'error' | Should Be $null
    }
    It '制限がなければ None' {
        (Get-McpPolicy (New-Root 'free' '') @()).Level | Should Be 'None'
    }
    It '決められた MCP だけの設定なら Block' {
        $dir = New-Root 'fixed' ''
        Write-Utf8NoBom "$dir\managed-mcp.json" '{ "mcpServers": {} }'
        (Get-McpPolicy $dir @()).Level | Should Be 'Block'
    }
    It '許可の一覧があれば Warn' {
        $dir = New-Root 'list' ''
        Write-Utf8NoBom "$dir\managed-settings.json" '{ "allowedMcpServers": [] }'
        $policy = Get-McpPolicy $dir @()
        $policy.Level | Should Be 'Warn'
        $policy.Text.Contains('allowedMcpServers') | Should Be $true
    }
    It '設定フォルダは、指定したものを優先する' {
        Resolve-ClaudeHome "$TestDrive\x" | Should Be ([IO.Path]::GetFullPath("$TestDrive\x"))
    }
}

# コードのファイルを書く・直す直前に、CLAUDE.md のガイドラインに沿うよう Claude に案内する hook（PreToolUse: Write|Edit）。
# 保存は UTF-8（BOM 付き）。Windows PowerShell 5.1 で日本語を正しく読むため。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

try {
    $raw = [Console]::In.ReadToEnd()
    $hookInput = $raw | ConvertFrom-Json
    $file = [string]$hookInput.tool_input.file_path
} catch {
    exit 0  # 入力が読めないときは何もしない（作業を止めない）
}
if (-not $file) { exit 0 }

# 生成物・依存のフォルダは対象外（区切りは \ と / の両方）
$skipDirs = '(^|[\\/])(node_modules|dist|build|\.next|__pycache__|\.venv|vendor|\.git)[\\/]'
if ($file -match $skipDirs) { exit 0 }

# 対象はコードのファイルだけ
if ($file -notmatch '\.(py|js|jsx|ts|tsx|go)$') { exit 0 }

$output = @{
    hookSpecificOutput = @{
        hookEventName     = 'PreToolUse'
        additionalContext = 'このファイルの変更は、CLAUDE.md が指定するガイドライン（AI DEV OS）に沿っている必要がある。この作業でまだ該当するガイドラインを読んでいなければ、読んでから書く。'
    }
}
$output | ConvertTo-Json -Depth 4 -Compress
exit 0

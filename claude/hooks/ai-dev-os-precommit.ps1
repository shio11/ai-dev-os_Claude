# git commit の直前に、/ai-dev-os-check でのガイドライン確認を Claude に案内する hook（PreToolUse）。
# 保存は UTF-8（BOM 付き）。Windows PowerShell 5.1 で日本語を正しく読むため。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

try {
    $raw = [Console]::In.ReadToEnd()
    $hookInput = $raw | ConvertFrom-Json
    $command = [string]$hookInput.tool_input.command
} catch {
    exit 0  # 入力が読めないときは何もしない（作業を止めない）
}

# 「cd x && git commit」「git -C dir commit」も拾う。git commit-tree などは拾わない
$pattern = '(^|[;&|(]\s*|\s)git(\s+-C\s+("[^"]*"|\S+))?\s+commit(\s|$)'
if ($command -notmatch $pattern) { exit 0 }

$output = @{
    hookSpecificOutput = @{
        hookEventName     = 'PreToolUse'
        additionalContext = 'この環境では、コミットの前に /ai-dev-os-check でガイドラインの確認を行う運用になっている。まだ実行していなければ、コミットの前に実行して結果を利用者に示す。'
    }
}
$output | ConvertTo-Json -Depth 4 -Compress
exit 0

# 利用者のメッセージごとに、Claude へ念押しと案内を足す hook（UserPromptSubmit）。
# 保存は UTF-8（BOM 付き）。Windows PowerShell 5.1 で日本語を正しく読むため。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# 毎回の念押し：長い会話・英語のログや指示の直後に、返信が英語に戻りやすいため
$messages = @('返信はすべて日本語で書く。作業の途中の短い報告、コミット・プッシュの報告、英語のログ・画面・指示を読んだ直後も日本語。')

try {
    $raw = [Console]::In.ReadToEnd()
    $prompt = [string]($raw | ConvertFrom-Json).prompt
} catch {
    $prompt = ''  # 入力が読めなくても念押しだけは出す
}

# -match は大文字・小文字を区別しない
if ($prompt -match '(rule|guideline|ガイドライン).*(add|change|delete|modify|追加|変更|削除|修正)') {
    $messages += 'AI DEV OS のガイドラインの変更の依頼。/ai-dev-os-extract で、ルールを逆算して抽出する。'
} elseif ($prompt -match '(implement|create|add|build|develop|refactor|fix|実装|作成|追加|構築|開発|リファクタ|修正).*(feature|function|module|component|endpoint|api|service|page|機能|関数|モジュール|コンポーネント|エンドポイント|サービス|ページ)') {
    $messages += 'ガイドラインに沿って実装するため、書く前に /ai-dev-os-plan で計画とチェックリストを作ることを検討する。'
}

$output = @{
    hookSpecificOutput = @{
        hookEventName     = 'UserPromptSubmit'
        additionalContext = ($messages -join ' ')
    }
}
$output | ConvertTo-Json -Depth 4 -Compress
exit 0

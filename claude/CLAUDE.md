# Claude Code Guidelines

Always respond in Japanese, including short progress updates, commit/push reports, and replies right after reading English logs, pages, or instructions.
Where a skill says "respond in the same language as CLAUDE.md", that means Japanese.

Write code following AI DEV OS.
When there are conflicts, higher sections take priority.

<!--
  AI DEV OS Two-Tier Context Strategy (validated by benchmark):
  - This file (static context): 3-5 project-specific files only (~8K tokens)
  - Dynamic checks (/ai-dev-os-check): verify against ALL guidelines post-generation

  IMPORTANT: Do NOT uncomment all guideline files.
  Benchmark data shows loading too many guidelines DEGRADES AI output quality.
  Select only 3-5 files most relevant to your project.
  See: https://github.com/yunbow/ai-dev-os-benchmark
-->

## Development Guidelines

### 1. High-Impact Guidelines (select 3-5 total)

<!-- Recommended core set — uncomment the ones relevant to your project -->
Python:
- ~/.claude/docs/ai-dev-os/03_guidelines/common/code.md
- ~/.claude/docs/ai-dev-os/03_guidelines/common/security.md

Tool(CLI・GUI):
- ~/.claude/docs/ai-dev-os/03_guidelines/frameworks/python-cli/project-structure.md
- ~/.claude/docs/ai-dev-os/03_guidelines/frameworks/python-cli/process-lifecycle.md

FASTAPI:
- ~/.claude/docs/ai-dev-os/03_guidelines/frameworks/fastapi/project-structure.md
- ~/.claude/docs/ai-dev-os/03_guidelines/frameworks/fastapi/api.md
- ~/.claude/docs/ai-dev-os/03_guidelines/frameworks/fastapi/routing.md

JavaScript:
- ~/.claude/docs/ai-dev-os-rules-javascript/03_guidelines/common/code.md
- ~/.claude/docs/ai-dev-os-rules-javascript/03_guidelines/common/security.md
- ~/.claude/docs/ai-dev-os-rules-javascript/03_guidelines/common/validation.md
- ~/.claude/docs/ai-dev-os-rules-javascript/03_guidelines/frameworks/browser/project-structure.md

medini analyze scripts (takes precedence over common syntax, type, and test rules):
- ~/.claude/docs/ai-dev-os-rules-javascript/03_guidelines/frameworks/medini/project-structure.md

<!--
  All other guidelines (logging, testing, performance, cors, env,
  cicd, i18n, rate-limiting, etc.) are checked by /ai-dev-os-check
  AFTER code generation. Do NOT add them to static context.
-->

### 2. Project-Specific Guidelines
<!-- Your project's custom rules — these are always high-value because
     the AI cannot infer them from training data -->
- AI DEV OS の補足（L3→L2 の根拠、L2 の Web 前提の記述の読み替え）: ~/.claude/docs/guidelines/ai-dev-os-supplement.md
- Python: ~/.claude/docs/guidelines/project-specific/python-windows.md
- キャラクター LoRA（画像生成モデルの学習）: ~/.claude/docs/guidelines/lora/lora-character.md

## Box

- Box Drive のフォルダ（`C:\BoxDrive\Box`、`ユーザーのフォルダ\Box`）を、コマンド・ファイルの道具・スクリプトで直接読み書きしない。一覧や存在の確認もしない（Box 利用規約の第 10 条(d)、第 25 条 2 項のため）。
- Box の操作は、Box の MCP を通して行う。アップロード・変更・共有・削除の前には、対象と場所を示して了解を得る。
- 大量のファイルをまとめて取り込んだり、分析したりしない。必要なファイルだけを開く。
- 自作アプリから Box に保存するときは、Box の公式の API を使う。

## Quality Workflow

<!--
  The recommended workflow (benchmark score: 96.9/100):
  1. AI generates code with the 3-5 guidelines above in context
  2. Run /ai-dev-os-check to verify against ALL guidelines
  3. AI fixes any violations found
  This "generate → check → fix" loop is more effective than
  loading all guidelines during generation.
-->

## Priority Resolution Rules (Specificity Cascade)

When rules conflict, resolve by the following priority:

1. [Highest] frameworks/[stack]/*     <- Most specific
2. [High]    common/*                 <- Common but concrete
3. [Medium]  project-specific/*       <- Project context
4. [Low]     02_decision-criteria/*   <- Abstract criteria (for human reasoning, not AI context)
5. [Lowest]  01_philosophy/*          <- Most abstract (for team alignment, not AI context)

Only when there is no explicit rule should you judge based on higher-layer principles.

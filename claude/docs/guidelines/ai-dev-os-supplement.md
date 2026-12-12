# AI DEV OS の補足（L3 と L2 のつながり・L2 の読み替え）

上流のルール集（`~/.claude/docs/ai-dev-os`＝yunbow/ai-dev-os-rules-python、`ai-dev-os-rules-javascript`）は直さず、足りない点をここに書く。上流と食い違うときは上流の L3 を優先し、ここは「なぜそのルールか」を辿るため・L2 をこの環境に当てはめるために使う。

L2 のファイルはすべて `~/.claude/docs/ai-dev-os/02_decision-criteria/` にある（JS 版には L2 がないので、これを共通で使う）。

## 1. L3 から辿る L2（ルールの根拠）

CLAUDE.md が挙げる L3 について、根拠になる L2 の節を示す。

### Python（`ai-dev-os/03_guidelines/`）

| L3 | 根拠になる L2 |
|---|---|
| common/code.md | abstraction.md（共通化の基準・やりすぎない）、error-strategy.md §6（独自の例外の階層） |
| common/security.md | security-vs-ux.md §1（譲れない対策と調整できる対策）・§5（暗号化・ログの個人情報） |
| frameworks/python-cli/project-structure.md | architecture.md §5（構成・置き場所・ファイルの分け方）、abstraction.md（モジュールを共通化するか） |
| frameworks/python-cli/process-lifecycle.md | error-strategy.md §1（エラーの分類と対応）・§3（利用者に見せるエラー）・§6（例外の階層）、architecture.md §1（同期か非同期か） |
| frameworks/fastapi/project-structure.md | architecture.md §3〜§5（データアクセス・依存の注入・構成） |
| frameworks/fastapi/api.md | architecture.md §2（API の形）・§6（検証を置く場所）、error-strategy.md §3・§6 |
| frameworks/fastapi/routing.md | architecture.md §2（URL とエンドポイント）・§4（依存の注入） |

### JavaScript（`ai-dev-os-rules-javascript/03_guidelines/`）

| L3 | 根拠になる L2 |
|---|---|
| common/code.md | abstraction.md、error-strategy.md §3（画面に出すエラー） |
| common/security.md | security-vs-ux.md §1・§4（検証のエラーの細かさ） |
| common/validation.md | architecture.md §6（検証を置く場所。Python 側が正、JS は簡易チェック）、security-vs-ux.md §4 |
| frameworks/browser/project-structure.md | architecture.md §5（構成・ファイルの分け方） |
| frameworks/medini/project-structure.md | abstraction.md（スクリプトを共通化するか）。medini の制約が L2 より優先 |

## 2. L2 のフレームワーク固有の記述の読み替え

L2 の `architecture.md` と `technology-selection.md` は Web サービス（FastAPI・データベース）を前提にした例が多い。表の固有名は「例」として読み、原則だけを取る。この環境で多いアプリの形ごとの読み替え：

| L2 の記述 | 原則 | デスクトップ（pywebview）・CLI での読み替え |
|---|---|---|
| architecture §1「Web アプリは async が既定（FastAPI）」 | 待ちの多い I/O だけ非同期、CPU の重い計算は別プロセス | 同期が既定。重い計算・長い読み込みは別プロセス（spawn）とタイムアウト、画面はジョブの進捗を見る |
| architecture §1「pytest-asyncio」 | テストは既存の道具に揃える | 非同期がなければ pytest だけ |
| architecture §2「REST・GraphQL・gRPC、URL の設計」 | 呼び出し口は少なく・名前で役割が分かる | pywebview の Bridge のメソッドが API にあたる。`{ok, data/error}` の形に揃え、仕様書の呼び出し口の表と一致させる |
| architecture §3「Repository・SQLAlchemy のセッション」 | データの読み書きを 1 か所に寄せる | データベースがなければ、ファイル（JSON・TOML・キャッシュ）の load_/save_ を service か専用のモジュールに寄せる |
| architecture §4「依存の注入（FastAPI の Depends）」 | 外から差し替えられるようにする | 設定・作業フォルダ・進捗の通知を引数で渡す（テストで差し替えられる） |
| architecture §6「Pydantic と SQLAlchemy の分担」 | 検証は境界で 1 回 | 画面・ファイルから入る値は Pydantic で検証してから使う。JS 側は簡易チェックだけ |
| architecture §7「テスト用データベース」 | テストは本物に近く、速く | 業務の実データは使わず、テスト用に作ったデータ（例：cadquery で作る ASSY）で確かめる |
| technology-selection「Web フレームワーク・データベース・ORM・認証」 | 定番で型に強いものを選ぶ・作るより使う | 該当しないことが多い。選ぶときは「Library Evaluation Criteria」「Build vs Use」の節だけを使う |

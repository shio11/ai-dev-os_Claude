---
name: box-files
description: Box のファイルやフォルダを読む・探す・書き込むときの手順（Box の MCP サーバー「box」を使う）。Box の URL（app.box.com/file/… や /folder/…）が出てきたとき、「Box の資料を読んで」「Box に保存して」「Box の Excel を直して」と頼まれたとき、Box Drive のフォルダにあるファイルを扱うように頼まれたときに使う。
---

# Box のファイルの読み書き

Box とのやり取りは、MCP サーバー `box` のツール（`mcp__box__…`）だけで行う。

## 守ること
- **Box Drive のフォルダ（`BoxDrive`、利用者のフォルダの `Box`）に、コマンドやファイルの道具で触らない。** 一覧や、あるかどうかの確認もしない。Box の利用規約のため。Box Drive のファイルを頼まれたら、同じファイルを MCP で開く。
- 必要なファイルだけを開く。フォルダの中身をまとめて取り込まない。
- 書く前に、**対象のファイル名・置き場所のフォルダ・何をするか**を示して、了解を得る。
- 共有リンクの作成や招待は、頼まれたときだけ、相手と範囲を示して了解を得てから行う。
- ツールがない・断られたときは、別の方法で回り込まず、理由と頼む相手（Box の管理者など）を伝える。

## ファイルを見つける
| 手がかり | 方法 |
| --- | --- |
| `https://app.box.com/file/123`（会社名が付く形も同じ） | `123` がファイルの ID |
| `https://app.box.com/folder/123` | `123` がフォルダの ID。`list_folder_content_by_folder_id` で一覧 |
| 名前だけ | `search_files_keyword`・`search_folders_by_name`。候補が複数なら、場所と更新日を示して選んでもらう |
| Box Drive のパス | パスは開かず、フォルダ名を上から順に一覧でたどる。いちばん上のフォルダの ID は `0` |

## 読む
- 文字のファイル、PDF、Office の中身を読むだけなら `get_file_content`。
- **HTML は、`get_file_content` だとタグの消えた文字だけが返る。** 元の文字が要るとき（直すときなど）は「元の形のまま出し入れする」で受け取る。
- 図やグラフの見た目が要るときは `get_file_preview`・`get_preview_page`。

## 書く
| やること | ツール |
| --- | --- |
| 文字のファイルを新しく置く | `upload_file` |
| 文字のファイル（HTML を除く）を更新する | `upload_file_version`（全文を渡す。先に今の中身を読む） |
| Excel・Word・PowerPoint・PDF・画像を置く、HTML を更新する | 次の「元の形のまま出し入れする」 |

更新する前に `get_file_details` で更新日を見る。読んだあとにほかの人が変えていたら、上書きせずに伝える。

## 元の形のまま出し入れする
Excel・Word・PowerPoint・PDF・画像・zip は、文字として書き込むと壊れる。必ずこの手順で行う。

作業フォルダは、今の作業場所の下か一時フォルダに作る。Box Drive の中には置かない。

### 受け取る
1. `get_download_url` で受け取り用の URL を出す。60 秒で切れるので、作業フォルダを用意してから出し、すぐに受け取る。
2. 受け取る。手元の名前は `work.xlsx` のような英数字にする（日本語や記号が、コマンドで崩れないように）。
   ```
   curl.exe -sS -L -f -o work.xlsx "<URL>"
   ```
3. `get_file_details` の `size` と `sha1` が、手元のファイルと同じかを確かめる。

### 直して送る
1. もとのファイルは残し、写しを直す。マクロ・図形・グラフのあるブックは、使う道具によっては失われる。直したあとに残っているかを確かめ、失われるなら送らずに伝える。
2. ファイル名・置き場所・新しい版か新規か・何を直したかを示して、了解を得る。更新のときは、`get_file_details` の `sha1` が受け取ったときと同じかも確かめる。違えば、ほかの人が変えているので、送らずに伝える。
3. `get_upload_url` で送り先を出す。**今あるファイルを新しい版にするときは `file_id`**、新しく置くときは `file_name` と `parent_folder_id` を渡す。
4. 属性を `attributes.json` に書く。コマンドに直接書くと、Windows PowerShell で引用符が崩れるため。
   ```json
   {"name": "Box での名前.xlsx", "parent": {"id": "フォルダの ID"}}
   ```
5. 送る。
   ```
   curl.exe -sS -X POST "<upload_url>" -H "Authorization: Bearer <upload_token>" -F "attributes=<attributes.json" -F "file=@work.xlsx"
   ```
6. 送ったあと `get_file_details` で、名前・大きさ・`sha1` を手元と比べ、結果を伝える。

- コマンドは1つずつ、単純な形で実行する。つなげると、許可の確認が増える。
- URL と `upload_token` は、短い時間だけ使える秘密の値（受け取りは 60 秒、送るほうは 10 分）。画面の説明やファイルに書き残さない。失敗したら新しく出し直す。
- 作業が終わったら、作業フォルダの写しを消してよいかを聞く。

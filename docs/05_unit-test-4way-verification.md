# 第5章（シナリオ2）：解析レポート起点のファイル指名＋「すべてを疑う単体テスト4点突合」ワークフロー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [← 前章：第4章（シナリオ1）](04_reverse-design-verification.md) ｜ [次章：第6章（シナリオ3） →](06_targeted-bug-investigation.md)
>
> **関連リファレンス**：[第1章：設計思想とPM合意](01_concept-and-pm-alignment.md) ｜ [第2章：コンテキスト圧縮・前処理](02_context-optimization.md) ｜ [第3章：MVC / WPF / Spring Boot 重点検証観点](03_architecture-playbook.md) ｜ [12: MVC実践](../examples/12_mvc_scenario2_unit_test_4way.md) ｜ [22: WPF実践](../examples/22_wpf_scenario2_unit_test_4way.md) ｜ [32: Spring Boot実践](../examples/32_springboot_scenario2_unit_test_4way.md)

---

## 本章の位置づけとゴール

本章は、本プレイブックの3大実践シナリオの1つである**シナリオ2：単体テスト結果およびテスト仕様書の「すべてを疑う4点突合」ワークフロー**の完全実行ガイドです。

Web版 Microsoft 365 Copilot Chat（職場アカウント / **Think Deeper**モード）と Windows 標準の PowerShell 5.1 だけを使い、**「テストNG報告を受け取ってから、原因の切り分け・テスト担当者／PMへの返答文案作成・実不具合の最小差分修正まで」**を迷わず再現できる状態を目指します。

---

## 1. なぜ「2点比較」ではなく「すべてを疑う4点突合」なのか

エンタープライズ・SI開発の単体テスト工程では、**「テスト結果がNGだからソースコードを調べて直してほしい」**という依頼が開発者へ大量に寄せられます。ところが現場の実態を見ると、NG報告の原因はソースのバグだけではありません。

- **AI生成テストケースの過剰品質・前提誤り**：上流でAI生成されたテスト仕様書に、画面上ドロップダウン固定や `maxlength` 制御済みの項目に対する「文字数超過エラー」や、社内イントラ前提を無視した過剰ケースが混入している。
- **テスト実施者側のミス・環境不備**：共有テストDBのマスタデータ未登録、古いビルド資材（IISキャッシュ／旧EXE）での打鍵、別ケースのスクリーンショット誤貼付、DB更新証跡の欠落。
- **設計書とQ&A合意の矛盾**：Q&A管理表で合意済みの仕様変更が本体画面設計書へ未転記のまま、旧設計書ベースでテストケースが作られている。
- **ソースコード側の実不具合**：画面JSとサーバー側 `ModelState` の二重バリデーション乖離、エラー再描画時の `ViewBag` 再詰め漏れ、WPFの `UpdateSourceTrigger=LostFocus` 未反映など。

従来の「**ソースコード vs テスト結果（2点比較）**」では、「設計書とテスト仕様書は常に正しい」という誤った暗黙前提に引っ張られ、開発者が存在しないバグを深夜まで追い続ける**空振りデバッグ**や、過剰品質ケースに合わせた**不要なコード改変（デグレ誘発）**が多発します。

そこで本プレイブックでは、**「設計書」「単体テスト仕様書」「エビデンス（直貼り画像＋DB結果）」「指名ソースコード」の4点すべてに誤りの可能性があると疑うゼロベース検証**を行い、AIに根拠付きの **5区分判定（①〜⑤）** と **そのまま送れるフィードバック文案** を出力させます。開発者は「根拠を読んでYes/Noを判断する」ことだけに集中できます。

```mermaid
flowchart TD
    S0["Step 0: 初回準備\nExtract-SourceIndex.ps1\n→ raw_index.txt → プロンプト0\n→ 00_ソース解析レポート.md"]
    S1["Step 1: 入力前処理 (100〜150KB以内)\n・NG/未確認 5〜15件をTSV(.txt)抜粋\n・設計書シート限定PDF / Q&A有効行.txt\n・DB/メッセージ定義(.resx).txt"]
    S2["Step 2: 指名読み (Targeted Read)\nプロンプト1実行 → 優先5〜8ファイルを指名\n→ Convert-SourceToUtf8Text.ps1 で\n行番号付きBOMなしUTF-8 .txt化"]
    S3["Step 3: すべてを疑う4点突合\n指名ソース.txt + Win+Shift+S直貼り画像(3〜5枚)\n+ DB SELECT結果TSV → プロンプト2実行"]

    C1["① 妥当 (問題なし)\n→ 確認完了としてクローズ"]
    C2["② テストケース・前提自体の誤り・過剰品質\n→ 修正/対象外化の根拠コメント返却"]
    C3["③ テスト実施ミス・エビデンス不備\n→ マスタ投入/再打鍵/証跡再取得を依頼"]
    C4["④ 設計書間の矛盾・仕様要確認\n→ PM/リーダーへ仕様確認質問を送付"]
    C5["⑤ ソースの不具合 (要修正)\n→ Step 4: プロンプト3で最小差分生成\n+ 呼び出し元横展開デグレ点検"]

    S0 --> S1 --> S2 --> S3
    S3 --> C1
    S3 --> C2
    S3 --> C3
    S3 --> C4
    S3 --> C5
```

---

## 2. 【必須ルール】投入データの前処理・トークン最適化テーブル

Web版 M365 Copilot Chat は、1回の投入テキスト総量が **100〜150KB** を超えると内部RAG（チャンク分割）へ切り替わり、中間データの読み飛ばし（**内部RAGチャンク落ち（Lost in the Middle）**）が発生します。また、Excelの文字色・取消線・貼付画像はテキスト抽出時に消失・無視されます。

プロンプト1・2を実行する前に、必ず以下の7項目の前処理ルールに従ってデータを加工してください（詳細な手順と落とし穴は [第2章：コンテキスト圧縮・前処理](02_context-optimization.md) を参照）。

| 元データ | Copilot投入時の加工・渡し方 | 加工の狙い |
| :--- | :--- | :--- |
| **画面設計書・機能設計書**（Excel） | ・1機能1ブックならそのまま添付<br>・複数機能ブックや画面図に番号吹き出しがある場合は**対象シートのみPDF出力**して添付 | 他機能ノイズの除外・画面図と項目表の対応維持 |
| **詳細設計書**（AI逆生成含む） | 単一機能ならそのまま添付（全機能合算なら対象パートのみ `.txt` 抜粋） | 不要トークンの削減 |
| **仕様確認シート・Q&A表・議事録** | 件数が少なければそのまま添付。他機能混在や**取消線**が多い場合は、対象機能かつ有効な行のみフィルタして `.txt` 抜粋 | 設計書未反映の仕様補完・取消線データの誤読防止 |
| **DB定義・メッセージ定義** | 対象機能が参照するテーブル定義やメッセージ定数（`.resx` / `messages.properties` 等）のみ `.txt` 抜粋 | 型・桁制約および画面表示文言の正確な突合 |
| **ソースコード**（MVC / WPF / Spring Boot） | ・初回のみ『00_ソース解析レポート.md』を作成<br>・各調査時は**AIが指名した実ファイル（5〜8個）のみ添付**（※Shift-JIS文字化け・添付制限時はUTF-8 `.txt` 化） | チャンク落ち防止・探索負荷の削減 |
| **単体テスト仕様書**（結果入） | `.xlsx` 丸ごとは避け、**検証したいNG・未確認行（5〜15件単位）のみフィルタ**し、ヘッダ行ごと `.txt`（TSV）にコピペ保存（※文字色等で区別された確認済・対象外行は除外） | OK済み数百行によるトークン浪費（90%以上）と文字色情報の消失回避 |
| **テストエビデンス**（画面証跡） | Excel添付は避け、検証対象ケースの画面キャプチャを **`Win + Shift + S` で切り取りチャット欄へ直接 `Ctrl + V` 貼付**（1回3〜5枚目安） | Excelシート上の貼付画像がテキスト抽出時に無視される仕様の回避 |

---

## 3. 【必須定義】「すべてを疑う4点突合」の5区分判定定義

4点突合の結果は、以下の **5区分（①〜⑤）** のいずれかへ明確に分類します。これにより、「コード修正が本当に必要なケース（⑤）」と「テスト側・設計書側へ差し戻すべきケース（②〜④）」を一目で仕分けられます。

- **① 妥当（問題なし）**：仕様・テストケース・エビデンス・ソースすべて整合 → 確認完了の旨を出力
- **② テストケース・前提自体の誤り・過剰品質**：テスト仕様書（AI生成含む）の前提ミス、期待値誤り、過剰品質ケース → ケース修正・対象外化の根拠とフィードバック文案を出力
- **③ テスト実施ミス・エビデンス不備**：実施者の操作違い、初期データ準備ミス、古い資材での実施、証跡不足 → 再テスト依頼の手順とフィードバック文案を出力
- **④ 設計書間の矛盾・仕様要確認**：画面設計・詳細設計・Q&A表の間で記述が食い違い正解が定まらない → PM/リーダーへの仕様確認質問文案を出力
- **⑤ ソースの不具合（要修正）**：要件・テストともに妥当で実装側のバグまたは考慮漏れ → 該当ファイル・行・原因とC#修正コード差分を出力

> [!TIP]
> 過剰品質ケース（②）やQ&A転記漏れ（④）の取り扱いについて事前にPM・リーダーと目線を合わせておくと、返答コメントの承認が格段にスムーズになります。合意メモの雛形は [第1章：設計思想とPM合意](01_concept-and-pm-alignment.md) を参照してください。

---

## 4. Step-by-Step 実行ガイド（Step 0〜Step 4）＆ コアプロンプト4点セット

以降のステップは、すべて **Web版 Microsoft 365 Copilot Chat（職場アカウント / Think Deeperモード）** の1つのスレッド（または機能単位の新しいスレッド）で実行します。

---

### Step 0（初回準備）：`00_ソース解析レポート.md` の生成

> このステップは**プロジェクト（または大規模機能群）の初回に1回だけ**実施します。生成した `00_ソース解析レポート.md` は、シナリオ1（設計書精査）・シナリオ2（単体テスト4点突合）・シナリオ3（不具合調査）のすべてで再利用します。

#### 0-1. PowerShell 5.1 でソース構造リスト（`raw_index.txt`）を抽出する

[`scripts/Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) を実行し、デスクトップに **BOMなしUTF-8** の `raw_index.txt` を出力します（読み取り専用・外部通信ゼロ・Shift-JIS自動判別対応）。

```powershell
# ソリューション／プロジェクトルートを指定してデスクトップに raw_index.txt（BOMなしUTF-8）を生成する
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"

# 120KB超過の巨大ソリューションで対象プロジェクトのみに絞り込む場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"
```

> **VDI制約環境（`.ps1` 保存・実行が制限されている場合）**
> PowerShellコンソールを開き、次のように `& { ... }` でスクリプト全文を直接貼り付けて実行できます（ファイル保存・ExecutionPolicy変更不要）。
> ```powershell
> Set-Location "C:\Work\OrderFlow"
> & {
>     # ←ここに scripts/Extract-SourceIndex.ps1 の中身をそのまま貼り付け
> } -SolutionRoot "C:\Work\OrderFlow"
> ```

#### 0-2. プロンプト0を実行して `00_ソース解析レポート.md` を保存する

生成された `raw_index.txt` を M365 Copilot（Think Deeper）に添付し、以下の **プロンプト0** を送信します。出力されたMarkdownをそのまま手元に **`00_ソース解析レポート.md`** として保存してください。

#### 【共通初回】プロンプト0：『00_ソース解析レポート.md』生成（プロジェクト初回のみ・`raw_index.txt` 添付）
~~~text
添付したソース構造リストを読み込み、今後の設計書精査・単体テスト検証・不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View / XAML+CodeBehind/ViewModel / Spring MVC+Thymeleaf]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.html/.cs/.java/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス・設定（ViewModel / Form / Service / Logic / DAO / Mapper / Repository / Entity / 共通クラス）
3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
~~~

---

### Step 1（テスト抜粋＆前処理）：100〜150KB以内にノイズを削ぎ落とす

新しいスレッドを開く前に、今回検証する機能（1回 **5〜15ケース** 目安）の投入資料を前処理します。

1. **単体テスト仕様書（NG・未確認行のみTSV抜粋）**：
   - Excelで「結果」列を `NG` / `未確認`（5〜15件）にフィルタし、**色フィルタで対象外（グレー等）を除外**します。
   - セルコメントに重要な口頭メモ（「リーダー確認でスキップ」等）がある場合は、隣接する「備考」列へテキスト転記しておきます（TSV抽出時にセルコメントは消えるため）。
   - テスト実施者が実際に行った操作文脈（遷移元画面、`F5` キー押下、フォーカス移動前など）が抜けていれば「手順補足」へ1〜2行追記します。
   - ヘッダ行を含めて可視セルを選択・コピー（`Alt + ;` → `Ctrl + C`）し、以下のワンライナーでデスクトップに **BOMなしUTF-8** の `ut_target_cases.txt` を作成します。
   ```powershell
   $outPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ut_target_cases.txt'
   [System.IO.File]::WriteAllText($outPath, (Get-Clipboard -Raw), (New-Object System.Text.UTF8Encoding($false)))
   Write-Host "保存完了: $outPath ($([math]::Round((Get-Item $outPath).Length / 1KB, 1)) KB)"
   ```
2. **画面設計書・機能設計書（対象シート限定PDF化）**：
   - 複数機能ブックや方眼紙＋吹き出し番号がある場合は、対象シートのみ選択して「すべての列を1ページに印刷」「行の高さ自動調整」を適用し、**「選択したシート」のみPDF出力**します（非表示シート・非表示行が自動除外され、吹き出し番号・赤字・取消線が保持されます）。
3. **Q&A表・仕様確認シート・チャット合意（`.txt` 抜粋）**：
   - 対象機能かつ有効な合意済み行（取消線・却下を除く）のみフィルタしてTSV `.txt` 化します。チャット上の口頭合意があれば `[日時 / 決定者 / 仕様結論]` を末尾に3行メモとして追記します。
   - 抜粋ファイル冒頭に `[正本ファイル名 / 版数 / 最終更新日]` を1行添えておくと、版違い検知の精度が上がります。
4. **DB定義・メッセージ定義（`.txt` 抜粋）**：
   - 対象画面が参照・更新するテーブル定義（列名・型・桁数・NULL可否）および `.resx` メッセージ定数（例：`MSG_E001`〜`MSG_I001`）を値貼り付けテキストで抜粋します。

---

### Step 2（ファイル指名＆UTF-8変換）：プロンプト1実行 → `Convert-SourceToUtf8Text.ps1`

M365 Copilot（Think Deeper）の新規スレッドに前処理済み資料と `00_ソース解析レポート.md` を添付し、**プロンプト1**を実行します。この段階ではソース実ファイルはまだ添付しません。

#### 【シナリオ2】プロンプト1：前提資料の読み込みと「調査対象ソース」の指名
（添付：`00_ソース解析レポート.md`、画面設計書、詳細設計書、仕様確認シート・Q&A・DB定義、単体テスト仕様書の `.txt` 抜粋 ※添付上限を超える場合は2回に分けて送信）
~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Form / Logic / Service / DAO / Mapper / Repository / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

#### 指名された5〜8ファイルをBOMなしUTF-8 `.txt` へ一括変換する

Copilotが返したファイルパス一覧を [`scripts/Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) に渡し、文字化けのない行番号（`L1:`〜）付き **BOMなしUTF-8** の `nominated_sources_utf8.txt` を生成します。

- Shift-JIS（CP932）と UTF-8 / UTF-16 を自動判別して文字化けを解消します。
- 既定で行番号（`L1:`）が付与されるため、プロンプト2の根拠欄やプロンプト3の修正差分で正確な行番号引用が可能になります。
- 合計サイズが **100KB / 150KB**（内部RAGチャンク落ち閾値）を超えると自動警告が出ます。数千行のFat Controller（例：`OrderController.cs`）が含まれる場合は `OrderFlow.Web/Controllers/OrderController.cs:120-280` のように行範囲スライス指定で切り出してください。

```powershell
# パターンA：Copilotがプロンプト1で指名したファイル一覧をヒアストリング（@' ～ '@）にそのまま貼り付けて1ファイルに結合変換
$nominated = @'
OrderFlow.Web/Controllers/ShipmentController.cs
OrderFlow.Web/Models/ShipmentEntryViewModel.cs
OrderFlow.Web/Views/Shipment/Entry.cshtml
OrderFlow.Web/Scripts/app/shipment-entry.js
OrderFlow.Web/Logics/ShipmentLogic.cs
OrderFlow.Web/Common/BaseController.cs
OrderFlow.Web/Resources/Messages.resx
'@
Set-Clipboard -Value $nominated
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard

# パターンB：個別ファイル（01_ShipmentController.cs.txt 等）としてデスクトップに出力したい場合（-SplitFiles）
Set-Clipboard -Value $nominated
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard -SplitFiles

# パターンC：Copilotの指名リストをコピー（Ctrl+C）した状態でクリップボードから直接変換する場合（-UseClipboard）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard
```

> **指名リストの漏れチェック**：ASP.NET MVC なら「`Controller` + `ViewModel` + `.cshtml` + 画面固有 `.js`」、WPF なら「`.xaml` + **`.xaml.cs`（省略禁止）** + `*ViewModel.cs` + `*Converter.cs`」、Spring Boot なら「`Controller` + `Form` + Thymeleaf `.html` + 画面固有 `.js` + `Service` + **`*Mapper.xml`（省略厳禁）**」が揃っているか確認し、抜けていれば手動で `$nominated` に加えてから変換します（詳細は [第3章](03_architecture-playbook.md) 参照）。

---

### Step 3（4点突合の実行）：プロンプト2 ＋ `Win + Shift + S` 直貼り ＋ DB証跡のコツ

変換した `nominated_sources_utf8.txt` を同一スレッドへ添付し、さらに**エビデンス画像をチャット欄へ直接貼り付けて**プロンプト2を実行します。

#### エビデンス添付の3つの実務コツ
1. **Excel証跡の丸投げは厳禁 → `Win + Shift + S` → `Ctrl + V` 直貼り（1回3〜5枚目安）**：
   - M365 CopilotはExcelシート上の貼付画像オブジェクトをテキスト抽出時に無視します。検証対象ケースの画面を **`Win + Shift + S`** でトリミングし、チャット入力欄へ直接 **`Ctrl + V`** で貼り付けてください。
   - **トリミングのコツ**：入力値・伝票ID・エラーメッセージ文言・実行日時（あれば）が潰れずに読める範囲に絞ると、誤貼付（別ケースの画像使い回し）や旧資材実行を正確に検知できます。
   - ケースが6〜15件ある場合は、画像を1回に詰め込みすぎず「前半3〜5件 → 後半3〜5件」の2ターンに分けてプロンプト2を送ると読み取り精度が安定します。
2. **DB更新・状態遷移系ケースは「SELECT結果TSV」を添える**：
   - 「登録完了メッセージ（`MSG_I001` 等）」の画面スクショだけでは、裏側の `catch` 握りつぶしや端数丸め誤り・更新カラム漏れ（`RowVersion` 等）を見抜けません。テスト前後の対象テーブルSELECT結果（SSMS等からコピーしたTSVテキスト）や例外ログ抜粋を `.txt` 添付またはチャット貼付してください。
3. **プロンプト2で追加ファイル指名が出たら推測させず追加添付する**：
   - ストアドプロシージャ（`.sql`）や `Dao` クラスなど追加確認が必要と返された場合は、該当ファイルだけを `Convert-SourceToUtf8Text.ps1` で変換して追加投入します。

#### 【シナリオ2】プロンプト2：指名ソース＋エビデンス投入と「すべてを疑う4点突合」
（添付：指名されたソース実ファイル一式［`Convert-SourceToUtf8Text.ps1` で変換したUTF-8 `.txt`］＋ 対象ケースのエビデンス画像を `Ctrl + V` でチャット欄へ直貼り）
~~~text
指名されたソースファイルとエビデンス画像を添付しました。
先ほどの設計書・補足資料・単体テスト仕様書（抜粋）と突き合わせて検証してください。

【重要前提】
単体テスト仕様書自体（AI生成ケース含む）、テスト実施者の手順・前提データ理解、設計書の記述、ソースコードの「すべてに誤りや過剰品質の可能性がある」と疑ってゼロベースで検証してください。

対象ケースについて、1件ずつ以下の項目で表にまとめてください。
・ケースNo
・判定区分（①問題なし / ②テストケース・前提自体の誤り・過剰 / ③テスト実施ミス・エビデンス不備 / ④設計書間の矛盾・仕様要確認 / ⑤ソースの不具合）
・突合した根拠（設計書の記述、ソースのファイル名・該当処理、エビデンスの状態を突き合わせた理由）
・テスト担当者（またはPM）へそのまま返せるフィードバックコメント案

※判定にあたり追加で確認が必要な別ファイルがあれば、推測で進めずファイルパスを追加指名してください。
~~~

#### 【オプション】曖昧期待値・過剰品質・環境ミスを厳格判定させる追加ルール

「期待値欄が『正しく表示されること』だらけ」「DB更新証跡が抜けがち」「すぐ⑤ソース不具合と誤爆しがち」な現場では、プロンプト2の末尾へ以下の補強ブロックをそのまま追記してください。

~~~text
【追加の判定基準（厳格適用）】
・期待値が「正しく表示されること」「エラーにならないこと」等と曖昧な場合は『①問題なし』にせず、『②テストケース・前提自体の誤り』として設計書・.resxに基づく具体的な期待値案を提示してください。
・画面UI上（ドロップダウンやMaxLength）で入力不可能な値や業務前提外のケースは過剰品質とみなし、『②過剰品質（対象外化候補）』として切り捨てる根拠を明記してください。
・C#ソース上は正常分岐する条件でNG画面（Ctrl+V画像）が出ている場合は、即『⑤ソースの不具合』と断定せず、先に『③テスト実施ミス・エビデンス不備』（前提マスタ不足・環境設定差異・旧資材・画像誤貼付）の可能性を検証してください。
・DB更新を伴う処理で画面キャプチャしかなくDB結果・ログが不足している場合は、『③エビデンス不備』として確認すべきテーブルと列を指摘してください。
~~~

---

### Step 4（修正コード差分＆デグレ点検）：プロンプト3実行（⑤のみ）

判定表のうち **⑤ ソースの不具合（要修正）** となったケースについてのみ、同一スレッドで **プロンプト3** を実行します（①〜④のケースは生成されたフィードバックコメント案を人間が確認してテスト担当者／PMへ返却するだけで完了です）。

#### 【シナリオ2】プロンプト3：修正コード差分の作成（⑤ソース不具合と判定されたケースのみ）
~~~text
判定で「⑤ソースの不具合」となったケースNo.[XXX]について、既存の実装方針（[技術スタック例：C# / .NET Framework 4.8 / ASP.NET MVC 5 または WPF、あるいは Java 17 / Spring Boot 3.x / Thymeleaf + MyBatis]）の作法を崩さずに修正する手順と、修正後のソースコード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

#### 修正適用前の「横展開デグレ点検」を忘れない
単体テストNGの1ケースだけを直してクローズすると、同じ `Logic` / `Dao` / `Converter` を共有する別画面でデグレが起きる事故が頻発します。プロンプト3の結果を適用する前に、以下の2点を確認してください。

1. `00_ソース解析レポート.md`（または `raw_index.txt`）で、修正対象メソッドの呼び出し元画面・バッチを一覧確認する。
2. 修正対象1ケースの再テストに加え、プロンプト3が出力した「デグレが起きやすい注意点」の周辺ケース（正常系・境界値・同一 `Logic` 利用画面）をセットで再検証する。

> より厳格な既存アーキテクチャ制約（EF Core/DI/最新C#構文の混入禁止、最小差分ルール）を適用したい場合は、[第6章（シナリオ3）：【シナリオ3】プロンプト3（S3-3）](06_targeted-bug-investigation.md) もあわせて活用できます。

---

## 5. 技術スタック別の応用ポイント＆5区分出力サンプル表

同じ4点突合ワークフローでも、**ASP.NET MVC**・**WPF**・**Spring Boot** では「見落としやすい罠」と「必ず指名に含めるべきファイルセット」が異なります。以下では本プレイブック統一の3つの架空システムを例に、実務上の応用ポイントと5区分出力イメージを示します。

### 5-1. ASP.NET MVC（`OrderFlow.Web`）での応用ポイント＆5区分サンプル

- **必須指名セット（5〜8ファイル枠）**：`Controllers/ShipmentController.cs` ＋ `Models/ShipmentEntryViewModel.cs` ＋ `Views/Shipment/Entry.cshtml` ＋ `Scripts/app/shipment-entry.js` の **4点セット** を核とし、`Logics/ShipmentLogic.cs` / `Dao/ShipmentDao.cs` / `Common/BaseController.cs` / `Resources/Messages.resx` を組み合わせる。
- **重点突合ポイント**：
  - **二重バリデーション乖離**：ViewModelのDataAnnotations（`[Required]` / `[RegularExpression]`）・`shipment-entry.js`・`ShipmentLogic.cs`・DB型（`DECIMAL(10,2)` 等）の4層一致を確認する。
  - **POSTエラー再描画とHidden保持**：`!ModelState.IsValid` で `return View(model)` する全パスで `ViewBag.WarehouseList` が再設定されているか、`<form>` 内に `@Html.HiddenFor(m => m.OrderId)` や `RowVersion` が欠落していないかを確認する。
  - **過剰品質（②）の切り捨て**：`Entry.cshtml` で `Html.DropDownListFor(m => m.ShipType, ...)` 固定の項目に対する文字数超過テスト等を確実に②へ仕分ける。

#### 出力サンプル表（`OrderFlow.Web`：出荷指示登録機能）

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **UT-010** | **① 妥当（問題なし）** | 設計書PDF項番3〜9、Q&A合意抜粋、`ShipmentController.cs` L45-88、`Entry.cshtml`、直貼り完了画面（`MSG_I001`）および `T_SHIPMENT` SELECT結果TSV（`SHIP_QTY=10.00`）がすべて整合。 | UT-010は画面表示・DB登録値ともに仕様・ソースと整合していることを確認しました。確認完了とします。 |
| **UT-012** | **② テストケース・前提自体の誤り・過剰** | 画面設計書PDF項番5「出荷区分（`ShipType`）」は `M_CODE` 固定のドロップダウン（`01:通常`, `02:急送`）であり、`Entry.cshtml` L42でも `Html.DropDownListFor` で制御済み。期待値の「3文字超過エラー」はUI上入力不能なAI生成過剰ケース。 | UT-012は画面上で手入力できないドロップダウン項目に対する桁数超過テストのため、事前合意基準に基づき「単体テスト対象外（改ざん検証が必要な場合は結合セキュリティ観点へ移管）」とする提案です。ご確認をお願いします。 |
| **UT-015** | **③ テスト実施ミス・エビデンス不備** | `ShipmentLogic.cs` L64-72および `ShipmentDao.cs` では `M_WAREHOUSE` に倉庫コード（`ACTIVE_FLG='1'`）が存在しない場合に `Messages.resx` の `MSG_E004`（「指定された倉庫コードはマスタに登録されていません」）を返す正常仕様。直貼り画像のエラー表示は前提マスタ未登録時の正当な挙動。 | UT-015のエラーはプログラム不具合ではなく、テストDBの `M_WAREHOUSE` に前提倉庫コード（`WH02`）が未登録であることが原因と見られます。マスタ投入後に再打鍵と画面証跡の再取得をお願いします。 |
| **UT-018** | **④ 設計書間の矛盾・仕様要確認** | 画面設計書PDF（第2版）項番12では「出荷確定後の数量変更不可」と記載されているが、Q&A合意抜粋（Q&A No.23）では「管理者ロールのみ当日変更可」と合意されており、`ShipmentController.cs` L112はQ&A No.23準拠で実装済み。 | UT-018はQ&A No.23の合意内容が本体画面設計書へ未反映のため、テストケースが旧仕様ベースとなっています。Q&A No.23を正として設計書・テストケースを更新してよいかPMご確認をお願いします。 |
| **UT-021** | **⑤ ソースの不具合（要修正）** | 設計書PDF項番9およびDB定義（`T_SHIPMENT.SHIP_QTY` は `DECIMAL(10,2)`）は小数2桁許可だが、`shipment-entry.js` L28の正規表現（`/^\d+$/`）と `ShipmentLogic.cs` L58の `int.TryParse` が整数前提となっており、直貼り画像でも `12.5` 入力時にエラーとなることを確認。 | UT-021はソース側の二重バリデーション不具合（整数前提パース）を確認しました。`shipment-entry.js` と `ShipmentLogic.cs` を小数2桁対応へ最小修正し、修正後に境界値および関連画面を再テストします。 |

> **完全版エンドツーエンド実例はこちら**：`raw_index.txt` → `00_ソース解析レポート.md` → プロンプト1〜3の全入出力と修正差分コードまでを収録した [12: ASP.NET MVC シナリオ2 実践ハンズオン（OrderFlow.Web）](../examples/12_mvc_scenario2_unit_test_4way.md) を参照してください。

---

### 5-2. WPF（`WarehouseClient.Wpf`）での応用ポイント＆5区分サンプル

- **必須指名セット（5〜8ファイル枠）**：`Views/StockAllocationWindow.xaml` ＋ **`Views/StockAllocationWindow.xaml.cs`（省略禁止！）** ＋ `ViewModels/StockAllocationViewModel.cs` ＋ `Converters/QuantityWarningBrushConverter.cs` を核とし、`Logics/StockAllocationLogic.cs` / `Dao/StockDao.cs` / `Common/BaseViewModel.cs` / `Common/DbExecutor.cs` / `Properties/Resources.resx` を組み合わせる。
- **重点突合ポイント**：
  - **ハイブリッドWPFの競合検知**：`.xaml.cs` の `AllocationGrid_SelectionChanged` や `BtnPrintSlip_Click` がViewModelのプロパティ・UI表示を上書きしていないか、必ずコードビハインド全文を突合する。
  - **WPF特有のサイレント罠**：`TextBox.Text` の既定 `UpdateSourceTrigger=LostFocus` 起因による `F5` ショートカット登録時の値未反映、`{Binding}` パス誤り、`DataGrid` 未選択時の `SelectedAllocation == null` 例外、および `DataRow` の `DBNull.Value` キャスト例外を重点確認する。
  - **MVVM純化強制（②）の切り捨て**：既存ハイブリッド画面での `MessageBox.Show()` 直呼びに対し、`IDialogService` 導入やモック化を求めるAI生成ケースは実害なし（②過剰品質）として切り捨てる。

#### 出力サンプル表（`WarehouseClient.Wpf`：在庫引当・出荷検品画面）

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **WPF-UT-004** | **① 妥当（問題なし）** | 設計書PDF、`StockAllocationWindow.xaml`、`StockAllocationViewModel.cs` L72-105、直貼り画面（`INFO_ALLOCATE_DONE`）および `T_ALLOCATION_RESULT` SELECT結果TSVがすべて完全整合。 | WPF-UT-004は画面挙動・DB更新結果ともに仕様・ソースと一致していることを確認しました。確認完了とします。 |
| **WPF-UT-009** | **② テストケース・前提自体の誤り・過剰** | テストケースが「確認ダイアログが `MessageBox.Show` 直呼びではなく `IDialogService` 経由でモック検証できること」を要求しているが、本画面は既存のハイブリッド構成（`StockAllocationWindow.xaml.cs`）を踏襲する方針であり、機能要件外の過剰リファクタ要求。 | WPF-UT-009は既存アーキテクチャ方針（コードビハインド＋MVVM混在維持）を超える構造変更要求のため、合意基準に基づき単体テスト対象外とする提案です。画面操作上の確認ダイアログ表示確認（`WARN_UNSAVED_CHANGES`）へ置き換えをご検討ください。 |
| **WPF-UT-014** | **③ テスト実施ミス・エビデンス不備** | `StockAllocationLogic.cs` L48-60では `T_STOCK_LOT.EXPIRY_DATE` が当日以前のロットを引当不可とする仕様。直貼り画面では有効期限切れロットのみが表示され `ERR_LOT_SHORTAGE` が出ているほか、`T_ALLOCATION_RESULT` のDB更新後SELECT証跡も未添付。 | WPF-UT-014は前提データ（`T_STOCK_LOT` に有効期限内の在庫ロットが存在すること）の準備不備が原因と見られます。有効ロット投入後に再打鍵し、画面証跡とあわせて `T_ALLOCATION_RESULT` のSELECT結果もご添付ください。 |
| **WPF-UT-019** | **④ 設計書間の矛盾・仕様要確認** | 画面設計書PDFの吹き出し注記では警告背景色の条件が「引当残数10未満で黄色」だが、Q&A合意抜粋では「引当率90%以上で黄色」と記載されており、`QuantityWarningBrushConverter.cs` L24は残数10未満で実装されている。 | WPF-UT-019の警告色閾値について、画面設計書（残数10未満）とQ&A（引当率90%以上）で記載が矛盾しています。どちらを正式仕様とすべきかPMご確認をお願いします。 |
| **WPF-UT-023** | **⑤ ソースの不具合（要修正）** | `StockAllocationWindow.xaml` L68の `<TextBox Text="{Binding InputAllocateQty}" />` に `UpdateSourceTrigger=PropertyChanged` が未指定（既定 `LostFocus`）のため、数量入力直後にフォーカス移動せず `F5` キーで `ExecuteAllocateCommand` を実行すると変更前の数量で引当処理が走る（直貼り画像でも入力値 `5` に対し前回値 `0` で `ERR_INVALID_QTY` が発生）。 | WPF-UT-023はXAMLバインディングの更新タイミング不具合を確認しました。`StockAllocationWindow.xaml` L68に `UpdateSourceTrigger=PropertyChanged` を追加する最小修正を行い、キーボード操作（F5）とボタン押下の両方で再テストします。 |

> **完全版エンドツーエンド実例はこちら**：ハイブリッドWPF特有の `raw_index.txt`、`00_ソース解析レポート.md`、プロンプト1〜3の全入出力および最小差分コードを収録した [22: WPF シナリオ2 実践ハンズオン（WarehouseClient.Wpf）](../examples/22_wpf_scenario2_unit_test_4way.md) を参照してください。

---

### 5-3. Spring Boot（`ProcureFlow.Boot`）での応用ポイント＆5区分サンプル

- **必須指名セット（5〜8ファイル枠）**：`controller/PurchaseOrderController.java` ＋ `form/PurchaseOrderForm.java` ＋ `templates/purchase/entry.html` ＋ `static/js/purchase-entry.js` の **4点セット** を核とし、`service/PurchaseOrderService.java` / `mapper/PurchaseOrderMapper.java` / **`mapper/PurchaseOrderMapper.xml`（省略厳禁！）** / `messages.properties` / `application.yml` を組み合わせる。
- **重点突合ポイント**：
  - **業務エラー再描画と hidden 欠落**：`BindingResult` や `BusinessException` 捕捉時の `return "purchase/entry";` で `populateSelectLists(model)` を呼び忘れていないか、`<input type="hidden" th:field="*{version}" />` が抜けていないかを確認する。
  - **二重検証と `BigDecimal.compareTo` 境界値**：画面固有JS・Form `@Pattern`・Service（`compareTo >= 0` vs `> 0`）・DB型の整合を確認する。
  - **Shift-JIS混在＆MyBatis XML**：`PurchaseOrderService.java` 等の文字コードを自動変換し、`<if test="orderType == '1'">` の OGNL `char` 評価罠がないか確認する。

#### 出力サンプル表（`ProcureFlow.Boot`：購買・発注登録機能）

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **SB-UT-001** | **① 妥当（問題なし）** | 設計書、Q&A合意、`PurchaseOrderService.java`、`messages.properties`（`MSG_PO_I001`）、直貼り完了画面、`T_PURCHASE_ORDER` SELECT結果TSVがすべて整合。 | SB-UT-001は画面表示・DB登録値ともに仕様・ソースと整合していることを確認しました。確認完了とします。 |
| **SB-UT-002** | **② テストケース・前提自体の誤り・過剰** | 設計書および `entry.html` の `<select th:field="*{orderType}">` により、発注区分はプルダウン2択固定であり、100文字手入力はUI上不可能（AI生成過剰ケース）。 | SB-UT-002はプルダウン固定項目に対する100文字入力テストのため、事前合意基準に基づき単体テスト対象外とする提案です。 |
| **SB-UT-003** | **③ テスト実施ミス・エビデンス不備** | `PurchaseOrderService.java` はマスタ未登録時に `MSG_PO_E004`（「指定された仕入先コードはマスタに登録されていません。」）を返す仕様。直貼り画面エラーはテストDB `M_SUPPLIER` への `SUP-99` 未登録が原因。 | SB-UT-003のエラーはプログラム不具合ではなく、`M_SUPPLIER` への前提データ `SUP-99` 未登録が原因です。データ投入後に再打鍵をお願いします。 |
| **SB-UT-004** | **④ 設計書間の矛盾・仕様要確認** | 画面設計書は「100万円超はすべて承認待ち」記載だが、`Q&A-15` では「`ROLE_APPROVER` ロールに限り100万円超も即時確定可」と合意済みで、ServiceはQ&A-15準拠で実装済み。 | SB-UT-004は `Q&A-15` の本体設計書未反映によりテスト期待値が旧仕様となっています。`Q&A-15` を正としてテスト・設計書を更新してよいかPMご確認をお願いします。 |
| **SB-UT-005** | **⑤ ソースの不具合（要修正）** | 設計書では「小計100,000円以上」で5%割引だが、`PurchaseOrderService.java` が `subtotal.compareTo(DISCOUNT_THRESHOLD) > 0` となっており `100,000円` ちょうどが割引されない。 | SB-UT-005はソース側の境界値判定バグ（`> 0` → `>= 0`）を確認しました。既存作法に沿って最小修正の上、境界値3点で再確認します。 |

> **完全版エンドツーエンド実例はこちら**：Spring Boot（`ProcureFlow.Boot`）の練習キット〜4点突合〜最小修正差分までを収録した [32: Spring Boot シナリオ2 実践ハンズオン（ProcureFlow.Boot）](../examples/32_springboot_scenario2_unit_test_4way.md) を参照してください。

---

## 6. 運用チェックリスト（実行前の最終確認）

- [ ] **初回のみ**：`00_ソース解析レポート.md` は作成済みか？（毎回の再生成は不要）
- [ ] **サイズ上限**：1回の投入ファイル総量は **100〜150KB以内** に収まっているか？（`Convert-SourceToUtf8Text.ps1` の警告が出ていないか）
- [ ] **テスト抜粋**：OK済みの数百行を含めず、**NG・未確認の5〜15件のみ** をTSV（`.txt`）化したか？
- [ ] **文字コード**：Shift-JISソースを直接添付せず、`Convert-SourceToUtf8Text.ps1` で **BOMなしUTF-8 `.txt`**（行番号付き）へ変換したか？
- [ ] **エビデンス**：Excel貼付画像ではなく、**`Win + Shift + S` → `Ctrl + V` 直貼り（3〜5枚）** と（DB更新系なら）**SELECT結果TSV** を添えたか？
- [ ] **指名セット**：MVCの4点セット、WPFの `.xaml.cs` 必須セット、Spring Bootの `*Mapper.xml` 必須セットに漏れはないか？

---

**次のステップ**：結合テスト・運用保守フェーズでの不具合原因調査と、AIの「お節介リファクタリング事故」を防ぐ最小差分修正プロトコルについては、[第6章（シナリオ3）：ファイル指名型の不具合原因調査と既存アーキテクチャを崩さない最小差分修正](06_targeted-bug-investigation.md) へ進んでください。

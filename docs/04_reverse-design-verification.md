# 第4章（シナリオ1）：逆引き詳細設計書・要確認チェックシートの一括精査ワークフロー

> **本章のゴール**
> 上流PMや別チームが高性能AIで生成して投下してきた **「既存ソースからの逆引き詳細設計書」** や **「数十件の設計書・ソース不整合チェックシート」** に対し、制約環境（Web版 Microsoft 365 Copilot Chat［職場アカウント / Think Deeperモード］のみ利用可）の開発者が1件ずつ目視裏取りで疲弊することなく、**3区分（区分A：実不整合 / 区分B：Q&A合意の設計書未反映 / 区分C：表記ブレ・過剰品質・AI逆引きハルシネーション疑い）へ根拠付きで一括仕分けし、PMへそのまま返却できる回答表を作成する実戦手順**を習得する。

---

## 1. 想定シーンと解決する課題

### 1-1. 「非対称AIによるAI疲れ」の典型パターン
昨今のエンタープライズ・SI開発現場では、次のような**「上流大量生成 × 下流目視地獄」**が頻発している。

- PMや上流リーダー、あるいは別チームが特権端末上の高性能AIを使い、既存C#ソースから**「逆引き詳細設計書」**や**「設計書 vs ソースの不整合チェックシート（50〜100件）」**を一気に生成して現場へ投下する。
- 一方、受け取る側の開発者は VDI 等の制約環境におり、Web版 M365 Copilot Chat しか使えないため、「全件ソースと過去Q&Aを目視で突き合わせて回答してください」と要求され、注意資源が枯渇する。

### 1-2. なぜAI生成の逆引き設計書・チェックシートをそのまま信用してはいけないのか
現場の実態（[`docs/01`](01_concept-and-pm-alignment.md) および [`docs/02`](02_context-optimization.md) で整理した構造課題）を踏まえると、上流から降ってくるチェックシートの**6〜8割は「コード修正不要なノイズ」または「AI自身の誤読」**で占められていることが多い。

1. **AI逆引き設計書の「もっともらしいハルシネーション」が正本扱いされる罠**：上流AIが読めなかった別ファイルやストアドの中身を推測補完し、実コードに存在しないメソッド名・架空の採番規則・誤読した条件分岐を流暢に書いてしまう。これを鵜呑みにすると、正しい現行コードを壊すデグレや「存在しない処理を探し続ける空振り調査」が起きる。
2. **Q&A表・議事録の合意済み仕様変更の見落とし**：上流AIが「古いExcel本体画面設計書」と「最新ソース」だけを機械突合したため、Q&A管理表で正式合意して実装済みの仕様変更がすべて「不整合」として大量出力される。
3. **取消線（廃止仕様）の誤読と実害ゼロの表記ブレ**：Excelの取消線・グレー塗潰しがテキスト抽出時に消えた結果、廃止済み項目を「実装漏れ」と誤爆したり、`受注No` vs `受注番号` のような実害ゼロの表記揺れがリストの過半数を埋め尽くし、**本当に直すべき重大バグ（区分A）が埋没する**。
4. **業務前提・既存作法を無視した過剰品質指摘**：社内イントラ専用画面やドロップダウン固定項目に対する極端な異常系指摘、あるいはレガシーWPFへの `IDialogService` 純MVVM化要求などが混在する。

本シナリオでは、**「原本資料＋有効Q&A抜粋＋`00_ソース解析レポート.md`＋指名した実ソース5〜8ファイル」**を事実ベース（Ground Truth）として Web版 M365 Copilot（Think Deeper）に突き合わせ、人間は**「ファイル名・行番号・Q&A番号の根拠が揃った仕分け表に Yes/No を出してPMへ返すだけ」**の状態を作る。

---

## 2. 全体フロー図と事前準備

### 2-1. シナリオ1 全体ワークフロー（2段階プロトコル）

```mermaid
flowchart TD
    S0["【Step 0：プロジェクト初回のみ】\nExtract-SourceIndex.ps1 → raw_index.txt\n＋ プロンプト0 → 00_ソース解析レポート.md 保存"]
    P1_PREP["【Step 1：4資料の前処理（合計100〜150KB以内）】\n① 00_ソース解析レポート.md\n② 原本画面設計書（対象シート限定PDF）\n③ 有効行のみQ&A合意抜粋 .txt\n④ 逆引き設計書／チェックシート抜粋 .txt（5〜15件単位）"]
    S1_1["【プロンプト1（S1-1）】\nドキュメント間一次トリアージ ＋ 裏取り対象ソース指名（5〜8ファイル）"]
    CONV["【Step 2：指名ソースのBOMなしUTF-8変換】\nConvert-SourceToUtf8Text.ps1（-Paths / -UseClipboard）\n→ nominated_sources_utf8.txt（行番号 Lxx 付与）"]
    S1_2["【プロンプト2（S1-2）】\n指名実コード突合による 3区分（A / B / C）一括仕分け＆PM回答案出力"]
    HUMAN["【人間の確認（Yes/No承認）】\n根拠のファイル名・行番号・Q&A番号を確認"]

    OUT_C["区分C（C-1〜C-3）\n一括却下／事実確認としてPMへ返却"]
    OUT_B["区分B（Q&A合意済・未反映）\nコード修正不要・設計書バックログ記録を返却"]
    OUT_A["区分A（実不整合・要対応）\n最小差分修正へ（第6章 シナリオ3 / 第5章 シナリオ2へ連携）"]

    S0 --> P1_PREP --> S1_1 --> CONV --> S1_2 --> HUMAN
    HUMAN --> OUT_C
    HUMAN --> OUT_B
    HUMAN --> OUT_A
```

### 2-2. 【Step 0】初回準備：『00_ソース解析レポート.md』の生成（全シナリオ共通）

まだプロジェクトの『`00_ソース解析レポート.md`』を作成していない場合は、最初に1回だけ [`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) で `raw_index.txt` を生成し、共通の **プロンプト0** を Web版 M365 Copilot Chat（Think Deeper モード）で実行して結果を Markdown 保存しておく（作成済みなら Step 1 へ進む）。

```powershell
# ソリューション／プロジェクトルートを指定してデスクトップに raw_index.txt（BOMなしUTF-8）を生成する
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"

# 120KB超過の巨大ソリューションで対象プロジェクトのみに絞り込む場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"
```

> [!TIP]
> **VDI制約環境（`.ps1` 保存・実行制限時）のコンソール直接貼り付け実行**
> ```powershell
> Set-Location "C:\Work\OrderFlow"
> & {
>     # ←ここに scripts/Extract-SourceIndex.ps1 の中身をそのまま貼り付け
> } -SolutionRoot "C:\Work\OrderFlow"
> ```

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

### 2-3. 【Step 1】投入する4資料の前処理ルール（合計 100〜150KB 以内厳守）

内部RAGチャンク落ち（Lost in the Middle）と取消線・版取り違え事故を防ぐため、プロンプト1（S1-1）で投入する4資料は必ず以下の加工を行ってから添付する（詳細なExcel加工手順は [第2章](02_context-optimization.md) を参照）。

| # | 投入資料 | 必須の前処理・加工ルール | この資料が防ぐ失敗 |
| :--- | :--- | :--- | :--- |
| **①** | **`00_ソース解析レポート.md`** | プロンプト0で生成・保存済みのプロジェクト全体構造地図をそのまま添付。 | 実コードに存在しない架空ファイル／架空メソッドの捏造（C-3）を初期段階で炙り出し、裏取りすべき5〜8ファイルを正確に指名できる。 |
| **②** | **原本の画面設計書（対象シート限定PDF）** | 複数機能ブックを丸ごと添付せず、**対象機能のシートのみ「選択したシートのみPDF出力」**して添付（全列1ページ印刷・行の高さ自動調整・非表示シート自動除外）。 | 画面イメージの吹き出し番号や**取消線・グレー塗潰し（廃止仕様）**の視覚情報を保持したまま、他機能ノイズを除去できる。 |
| **③** | **仕様確認シート・Q&A合意抜粋（`.txt`）** | Excelオートフィルタで「対象機能」かつ「有効な回答済／合意済（却下・取消線除く）」のみ抽出し、ヘッダ行ごと BOMなしUTF-8 `.txt`（TSV）保存。チャットや議事録の合意も「日時・決定者・仕様結論」を3行メモで末尾に追記。 | Q&A合意済みの仕様変更を「不整合」と誤爆する事故を防ぎ、**区分B（設計書未反映）**を即座に自動仕分けできる。 |
| **④** | **逆引き詳細設計書／不整合チェックシート抜粋（`.txt`）** | 数十〜百件を一度に投げず、**5〜15件単位**（逆引き設計書なら対象1機能パートのみ）に分割して BOMなしUTF-8 `.txt` 化。先頭に `[対象ファイル名 / 版数 / 受領日]` メタ行を記載し、①〜④合計を **100〜150KB以内** に抑える。 | 大容量丸投げによる途中行スキップ（内部RAG落ち）と、旧版設計書との取り違えを防止できる。 |

---

## 3. 確定ロック3区分定義（区分A / 区分B / 区分C［C-1〜C-3］）と判断フロー

本プレイブックでは、逆引き詳細設計書・不整合チェックシートの全指摘項目を以下の **3区分（区分CはさらにC-1〜C-3へ細分化）** に厳格仕分けする。事前にPM・リーダーとこの基準を共有しておくことで（合意テンプレートは [第1章](01_concept-and-pm-alignment.md) 参照）、差し戻しやクローズの合意形成が一瞬で完了する。

### 3-1. 仕分け3区分定義（確定ロック）

- **区分A：実不整合（要対応）**
  - 現行ソースの実装誤り・処理漏れ、または業務データ・画面動作に実害がある仕様不整合（該当C#ファイル・行番号と修正方針を提示）。
- **区分B：Q&A合意の設計書未反映（コード修正不要）**
  - 現行ソースはQ&A表・仕様確認シートの合意内容通りに実装されており、本体設計書への転記のみが漏れている箇所（反映先シート・項番案と設計書バックログ記録コメントを提示）。
- **区分C：表記ブレ・過剰品質・AI逆引きハルシネーション疑い（一括却下／確認返却）**
  - **`[C-1: 表記ブレ]`**：半角/全角・用語の軽微な揺れ（例：`受注No` vs `受注番号`）や取消線（廃止仕様）の誤読など実害ゼロの指摘。
  - **`[C-2: 過剰品質]`**：社内イントラ前提・UI入力制御（ドロップダウン固定・`maxlength` 等）・既存基盤作法（ハイブリッドWPFの `MessageBox.Show` 直呼び等）を無視した過剰指摘。
  - **`[C-3: AI逆引きハルシネーション疑い]`**：逆引き設計書・チェックシート側が推測補完した存在しないメソッド名・架空ルール・根拠不明な記述（PMへの事実確認コメントを提示）。

### 3-2. 仕様優先順位と判断ツリー

突合時の仕様優先順位は必ず **「有効なQ&A合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し除外） ＞ 逆引き詳細設計書」** とする。

```mermaid
flowchart TD
    Q1{"実コード・原本設計書・Q&Aの\nどこにも根拠が存在しない\n（架空メソッド名・推測ルール等）？"}
    Q2{"表記の軽微な揺れや\n廃止取消線の誤読で実害ゼロ？"}
    Q3{"社内イントラ前提・UI制御済・\n既存作法を超える過剰要求？"}
    Q4{"現行ソースは有効なQ&A合意と\n一致している（本体設計書のみ古い）？"}

    C3["区分C [C-3: AI逆引きハルシネーション疑い]\n→ PMへ事実確認返却"]
    C1["区分C [C-1: 表記ブレ]\n→ 一括却下（クローズ提案）"]
    C2["区分C [C-2: 過剰品質]\n→ 事前合意基準で対象外化"]
    B["区分B（Q&A合意の設計書未反映）\n→ コード修正不要・設計書バックログへ"]
    A["区分A（実不整合・要対応）\n→ ファイル・行番号特定 → 最小差分修正へ"]

    Q1 -- Yes --> C3
    Q1 -- No --> Q2
    Q2 -- Yes --> C1
    Q2 -- No --> Q3
    Q3 -- Yes --> C2
    Q3 -- No --> Q4
    Q4 -- Yes --> B
    Q4 -- No --> A
```

### 3-3. PM・レビュー担当者向け そのまま使える返答テンプレート
プロンプト2（S1-2）の回答案列は、以下のトーンで出力・微調整してチェックシートへ貼り付けると角が立たず合意が早い。

- **区分C（C-1 表記ブレ / C-2 過剰品質）の却下**：
  > 指摘No.[XX]について現行ソース（`[ファイル名]` L[XX]）および画面制御と照合しました。本件は「[社内イントラ前提 / ドロップダウン・maxlength制御済み / 表記揺れのみで処理影響なし / 既存共通基盤の標準作法]」に該当するため、事前合意基準に基づき **対応対象外（過剰品質・実害なし）** としてクローズ提案いたします。
- **区分B（Q&A合意済・本体設計書未反映）の返答**：
  > 指摘No.[XX]について確認しました。現行ソース（`[ファイル名]` L[XX]）の実装は **Q&A管理表 No.[XX] の合意内容と完全一致** しており、本体設計書側への転記漏れが原因です。プログラム修正は不要のため、設計書改訂バックログへの記録のみお願いいたします。
- **区分C（C-3 AI逆引きハルシネーション疑い）の確認返却**：
  > 逆引き詳細設計書の「[該当記述・メソッド名]」について現行ソース全体および原本設計書・Q&Aを照合しましたが、該当する仕様・シンボルが存在しません（AI逆生成時の推測補完の可能性があります）。現行コード（`[ファイル名]` L[XX]）の挙動を正としてよいかご確認をお願いします。

---

## 4. コピペ用コアプロンプト完全収録（Think Deeper モード前提）

ここからは、Web版 Microsoft 365 Copilot Chat の **Think Deeper モード** をオンにした新規スレッドで順番に貼り付けて実行する。

### Step 1：【シナリオ1】プロンプト1（S1-1）：ドキュメント間トリアージと「裏取り対象ソース」の指名
（添付：`00_ソース解析レポート.md`、対象機能の画面設計書PDF、有効行のみ抜粋した仕様確認シート・Q&A表 `.txt`、精査したい逆引き詳細設計書または不整合チェックシート抜粋 `.txt`［1回5〜15件目安・合計100〜150KB以内］）

~~~text
上流（または別AI）で作成された「逆引き詳細設計書／不整合チェックシート」の妥当性を精査します。
添付した『00_ソース解析レポート.md』、原本の画面設計書、仕様確認シート・Q&A合意抜粋、および精査対象ドキュメント（抜粋）を読み込み、以下の2点を出力してください。

【前提ルール】
・仕様の優先順位は「有効なQ&A合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し等の廃止記述は除外） ＞ 逆引き詳細設計書」とします。
・逆引き詳細設計書やチェックシート自体にも、AIの推測補完（ハルシネーション）、Q&A見落とし、実害のない表記ブレが含まれている前提で扱ってください。

1. ドキュメント間の照合だけで一次判定できる項目の一覧（Q&A合意の本体未反映候補、明らかな表記ブレ・取消線誤読候補）
2. 実質的な仕様不整合の有無や、逆引き記述の真偽を裏取りするために全文を読み込むべきソースコードのファイルパス一覧（画面層だけでなく呼び出し先のViewModel / Form / Logic / Service / DAO / Mapper / 共通基盤 / .resx・messages.properties も含め、優先度順で最大5〜8ファイル程度）

※この時点では推測でコード不具合と断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

---

### Step 2：指名ソースのBOMなしUTF-8変換（`Convert-SourceToUtf8Text.ps1`）

プロンプト1（S1-1）が返したファイルパス一覧を確認し、ASP.NET MVC なら **「Controller ＋ ViewModel ＋ `.cshtml` ＋ 画面固有 `.js`」**、WPF なら **「`.xaml` ＋ `.xaml.cs`（省略厳禁）＋ `ViewModel` ＋ 関連 `Converter`」**、Spring Boot なら **「Controller ＋ Form ＋ Thymeleaf `.html` ＋ 画面固有 `.js` ＋ Service ＋ `*Mapper.xml`（省略厳禁）」** が揃っているかを5秒チェック（詳細は [第3章](03_architecture-playbook.md)）したうえで、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を実行して行番号付きの **BOMなしUTF-8**（`nominated_sources_utf8.txt`）へ変換する。

```powershell
# パターンA：Copilotがプロンプト1（S1-1）で指名したファイル一覧をそのまま貼り付けて1ファイルに結合変換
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

# パターンB：Copilotの指名リストをコピー（Ctrl+C）した状態でクリップボードから直接変換する場合（-UseClipboard）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard
```

> [!NOTE]
> - 100KB超の Fat Controller が含まれる場合は `OrderFlow.Web/Controllers/OrderController.cs:1-60` や `OrderFlow.Web/Controllers/OrderController.cs:420-610` のように `:開始行-終了行` でスライス指定すると、内部RAGチャンク落ち（100〜150KB超過警告）を回避できる。
> - VDIで `.ps1` ファイル実行が制限される場合は、`& { <scripts/Convert-SourceToUtf8Text.ps1 の全文を貼付> } -SolutionRoot "C:\Work\OrderFlow" -UseClipboard` でコンソール直接実行できる。

---

### Step 3：【シナリオ1】プロンプト2（S1-2）：指名ソース投入による3区分（A / B / C）一括仕分け
（添付：指名されたソース実ファイル一式［`Convert-SourceToUtf8Text.ps1` で行番号付きUTF-8 `.txt` に変換した `nominated_sources_utf8.txt`］）

~~~text
指名されたソースファイルを添付しました。
先ほどの画面設計書・Q&A合意抜粋・精査対象ドキュメント（逆引き詳細設計書／不整合チェックシート）と実コードを突き合わせ、全項目を以下の3区分に仕分けて表形式で出力してください。

【仕分け区分】
・区分A：実不整合（要対応）
  実コードのバグ・考慮漏れ、または業務上放置できない設計矛盾
・区分B：Q&A合意の設計書未反映（コード修正不要）
  実コードとQ&A合意は一致しており、本体設計書側の更新のみが漏れている状態
・区分C：表記ブレ・過剰品質・AI逆引きハルシネーション疑い（一括却下／確認返却）
  [C-1: 表記ブレ] 半角/全角や名称の軽微な揺れ・廃止取消線の誤読など実害なし
  [C-2: 過剰品質] 社内イントラ前提・UI入力制限・既存共通基盤の作法を超える過剰指摘
  [C-3: AI逆引きハルシネーション疑い] 実コードにも原本設計書にも根拠が存在しないAIの推測補完記述

【出力テーブルの列】
・項番 / 対象箇所
・仕分け区分（区分A / 区分B / 区分C［C-1〜C-3］）
・突合した根拠（Q&A番号、設計書シート・項番、ソースのファイル名・行番号・実装内容）
・PM／レビュー担当者へそのまま返せる回答案（却下根拠・設計書反映先メモ・仕様確認質問）

※ストアド（.sql）や別ファイルの追加確認が必要な箇所は、推測で断定せず追加指名してください。
~~~

---

## 5. 実践シミュレーション出力例（`OrderFlow.Web` & `WarehouseClient.Wpf`）

ここからは、上流PMから「高性能AIで現行ソースと設計書を突合した不整合チェックシート（抜粋8件：`CHK-01`〜`CHK-08`）」が送られてきた想定で、**ASP.NET MVC（`OrderFlow.Web`：出荷指示登録）** と **WPF（`WarehouseClient.Wpf`：在庫引当・出荷検品）** を題材に、投入データから最終のPM返却用回答表までの一連の流れを再現する。

### 5-1. 投入した精査対象チェックシート抜粋（`reverse_check_batch01.txt`：8件）

```text
[対象ファイル名: AI逆引き_不整合チェックシート_v1.2.xlsx / 抜粋: CHK-01〜CHK-08 / 受領日: 2026-06-10]
項番	対象システム・画面	上流AIからの指摘内容（原文）
CHK-01	OrderFlow.Web / 出荷指示登録	画面設計書の項目名は「受注No」だが、ViewModelのDisplay属性コメントおよびソース内コメントでは「受注番号」と表記されており不一致。
CHK-02	OrderFlow.Web / 出荷指示登録	画面設計書（項目表 No.14）に「旧配送ルートコード」の記載があるが、Entry.cshtml および T_SHIPMENT 登録処理に実装が見当たらない。
CHK-03	OrderFlow.Web / 出荷指示登録	出荷区分（ShipType）に対して、3文字超過文字列やSQL記号をPOSTされた場合の多段バリデーション・サニタイズ処理が欠如している。
CHK-04	OrderFlow.Web / 出荷指示登録	逆引き詳細設計書 §3.2 にある自動採番メソッド「GenerateAutoShipmentSeq()」による「YYYYMM＋連番5桁」採番処理が ShipmentLogic.cs に実装されていない。
CHK-05	OrderFlow.Web / 出荷指示登録	画面設計書（第2版 §4.3）では「出荷確定後は一切変更不可」とあるが、現行実装では管理者ロールに限り当日変更が許可されており設計書と不整合。
CHK-06	OrderFlow.Web / 出荷指示登録	T_SHIPMENT.SHIP_QTY は DECIMAL(10,2) で小数入力可の仕様だが、画面側JSとロジックが整数のみ許可しており「12.5」等の小数登録ができない。
CHK-07	WarehouseClient.Wpf / 在庫引当・出荷検品	StockAllocationWindow.xaml.cs で MessageBox.Show() および ShowDialog() を直接呼び出しておりMVVM違反。IDialogService を新設して疎結合化すべき。
CHK-08	WarehouseClient.Wpf / 在庫引当・出荷検品	引当数量（InputAllocateQty）を入力後、フォーカスを移動せず F5 キーで引当確定すると変更前の旧数量で登録される実装漏れがある。
```

（※同時添付した `qa_agreed_excerpt.txt` には、`Q&A No.23（合意日: 2026-05-18 / 決定者: 業務PM）: 出荷確定後の変更は原則不可だが、管理者ロール（Role == "ADMIN"）に限り出荷当日のみ変更可とする` が含まれており、原本画面設計書PDFの項目表 No.14「旧配送ルートコード」には**赤字の取消線**が引かれている。）

### 5-2. プロンプト1（S1-1）の Copilot 出力例（一次判定＋指名ファイル）

> **1. ドキュメント間照合だけで一次判定できる候補**
> - **CHK-01**：原本設計書・ソース用語の軽微な揺れ（`受注No` vs `受注番号`）であり、`C-1: 表記ブレ` 候補。
> - **CHK-02**：原本画面設計書PDFの項目表 No.14「旧配送ルートコード」に**赤字取消線（廃止済み）**を確認。上流AIのテキスト抽出による取消線誤読（`C-1`）候補。
> - **CHK-05**：有効な `Q&A No.23` に「管理者ロールのみ当日変更可」の合意あり。実コードがQ&A準拠であれば `区分B（設計書未反映）` 候補。
> - **CHK-04**：`00_ソース解析レポート.md` の全ファイル一覧に `GenerateAutoShipmentSeq` に該当するメソッド記載なし。実コード確認のうえ `C-3: AI逆引きハルシネーション疑い` として裏取りが必要。
>
> **2. 裏取りのため全文を読み込むべきソースファイル（優先度順・8ファイル）**
> 1. `OrderFlow.Web/Controllers/ShipmentController.cs`（ロール判定・Q&A No.23準拠実装・採番有無の確認）
> 2. `OrderFlow.Web/Models/ShipmentEntryViewModel.cs`（`OrderNo`・`ShipType`・`ShipQty` 定義の確認）
> 3. `OrderFlow.Web/Views/Shipment/Entry.cshtml`（`DropDownListFor` 制御・`HiddenFor` 確認）
> 4. `OrderFlow.Web/Scripts/app/shipment-entry.js`（`ShipQty` 小数チェック正規表現の確認）
> 5. `OrderFlow.Web/Logics/ShipmentLogic.cs`（採番メソッド有無・`ShipQty` パース処理の確認）
> 6. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml`（`InputAllocateQty` の `UpdateSourceTrigger`・`KeyBinding F5` 確認）
> 7. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs`（`MessageBox.Show`/`ShowDialog` の `Owner` 指定・実害有無の確認）
> 8. `WarehouseClient.Wpf/ViewModels/StockAllocationViewModel.cs`（`InputAllocateQty` と `ExecuteAllocateCommand` の確認）

この8ファイルを `Convert-SourceToUtf8Text.ps1` で行番号付きの `nominated_sources_utf8.txt` に変換して添付し、プロンプト2（S1-2）を実行する。

### 5-3. プロンプト2（S1-2）の Copilot 出力例（そのままPMへ返せる8件一括仕分け回答表）

| 項番 / 対象箇所 | 仕分け区分 | 突合した根拠（Q&A / 設計書 / ソース・行番号） | PM／レビュー担当者へそのまま返せる回答案 |
| :--- | :--- | :--- | :--- |
| **CHK-01**<br>`OrderFlow.Web` 出荷指示登録（受注No表記） | **区分C**<br>`[C-1: 表記ブレ]` | ・`Models/ShipmentEntryViewModel.cs` L18 `[Display(Name = "受注番号")]` / プロパティ名 `OrderNo`<br>・DB列 `T_ORDER.ORDER_NO` および画面表示上の機能・データ影響なし | 指摘CHK-01について現行ソース（`ShipmentEntryViewModel.cs` L18）と照合しました。`受注No` と `受注番号` の軽微な表記揺れのみで処理・DBデータへの影響はないため、事前合意基準に基づき **対応対象外（表記ブレ・実害なし）** としてクローズ提案いたします。 |
| **CHK-02**<br>`OrderFlow.Web` 出荷指示登録（旧配送ルートコード） | **区分C**<br>`[C-1: 表記ブレ]` | ・原本画面設計書PDF 項目表 No.14「旧配送ルートコード」に**赤字取消線（廃止仕様）**あり<br>・`Views/Shipment/Entry.cshtml` / `T_SHIPMENT` ともに廃止済みで正常 | 指摘CHK-02について原本画面設計書PDF（項目表 No.14）を確認したところ、該当項目は**取消線による廃止済み仕様**でした（テキスト抽出時の取消線消失による誤検出と推測されます）。現行実装が正のため **対応対象外** としてクローズいたします。 |
| **CHK-03**<br>`OrderFlow.Web` 出荷指示登録（ShipType過剰検証） | **区分C**<br>`[C-2: 過剰品質]` | ・`Views/Shipment/Entry.cshtml` L54 にて `Html.DropDownListFor(m => m.ShipType, ...)` でマスタ区分（`01`/`02`）固定選択<br>・`Dao/ShipmentDao.cs` はパラメータ化クエリ使用でSQLインジェクション対策済み、かつ社内イントラ認証済み専用画面 | 指摘CHK-03について現行ソース（`Entry.cshtml` L54）を確認しました。本システムは社内イントラ認証済み前提であり、UI上ドロップダウン固定・DB層もパラメータ化クエリで防御済みのため、事前合意基準に基づき **対応対象外（過剰品質）** としてクローズ提案いたします。 |
| **CHK-04**<br>`OrderFlow.Web` 出荷指示登録（架空採番メソッド） | **区分C**<br>`[C-3: AI逆引きハルシネーション疑い]` | ・`00_ソース解析レポート.md` 全ファイルおよび `Logics/ShipmentLogic.cs`（L1〜L210）・`Controllers/ShipmentController.cs` に `GenerateAutoShipmentSeq()` は一切存在しない<br>・原本設計書・Q&Aにも「YYYYMM＋連番5桁」の仕様記載はなく、`T_SHIPMENT.SHIPMENT_ID` はDB側の `IDENTITY` 採番 | 逆引き詳細設計書 §3.2 の「`GenerateAutoShipmentSeq()` による YYYYMM＋連番5桁採番」について現行ソース全体・原本設計書・Q&Aを照合しましたが、該当するメソッドおよび仕様が存在しません（AI逆生成時の推測補完の可能性があります）。現行のDB採番（`T_SHIPMENT.SHIPMENT_ID`）を正としてよいかご確認をお願いします。 |
| **CHK-05**<br>`OrderFlow.Web` 出荷指示登録（出荷確定後の変更可否） | **区分B**<br>（Q&A合意の設計書未反映） | ・有効Q&A抜粋 **Q&A No.23**（2026-05-18合意）：「管理者ロールに限り出荷当日のみ変更可」<br>・`Controllers/ShipmentController.cs` L88〜L96 に `CurrentUser.Role == "ADMIN" && model.ShipmentDate.Date == DateTime.Today` の判定が合意通り実装済み<br>・原本画面設計書（第2版 §4.3）のみ旧記述のまま | 指摘CHK-05について確認しました。現行ソース（`ShipmentController.cs` L88〜L96）の実装は **Q&A管理表 No.23 の合意内容と完全一致** しており、原本画面設計書（第2版 §4.3）側への転記漏れが原因です。プログラム修正は不要のため、設計書改訂バックログへの記録のみお願いいたします。 |
| **CHK-06**<br>`OrderFlow.Web` 出荷指示登録（出荷数量の小数入力不可） | **区分A**<br>（実不整合・要対応） | ・DB定義 `T_SHIPMENT.SHIP_QTY DECIMAL(10,2)`、原本設計書および `Models/ShipmentEntryViewModel.cs` L42 `decimal ShipQty` は小数2桁許可<br>・しかし `Scripts/app/shipment-entry.js` L24 が `/^\d+$/` で整数限定チェックしており、さらに `Logics/ShipmentLogic.cs` L65 で `int.TryParse` しているため `12.5` が登録不可 | 指摘CHK-06は **実コードの実装不整合（要対応）** であることを確認しました（`shipment-entry.js` L24 の正規表現および `ShipmentLogic.cs` L65 の `int.TryParse` が小数非対応）。既存作法に沿って小数2桁対応の最小差分修正を実施します。 |
| **CHK-07**<br>`WarehouseClient.Wpf` 在庫引当（IDialogService導入要求） | **区分C**<br>`[C-2: 過剰品質]` | ・`Views/StockAllocationWindow.xaml.cs` L72〜L85 にて `MessageBox.Show()` / `dialog.ShowDialog()` を直呼びしているが、`dialog.Owner = this;` も設定済みで動作上の実害なし<br>・本アプリはコードビハインド＋MVVMハイブリッド構成が既存標準作法 | 指摘CHK-07について現行ソース（`StockAllocationWindow.xaml.cs` L72〜L85）を確認しました。`Owner` 指定も含め実害となる不具合はなく、既存ハイブリッド構成への `IDialogService` 新設・純MVVM化はリファクタリング強制にあたるため、事前合意基準に基づき **対応対象外（過剰品質）** としてクローズ提案いたします。 |
| **CHK-08**<br>`WarehouseClient.Wpf` 在庫引当（F5押下時の数量未反映） | **区分A**<br>（実不整合・要対応） | ・`Views/StockAllocationWindow.xaml` L22 で `KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}"` を定義<br>・同 L68 `<TextBox Text="{Binding InputAllocateQty}" />` に `UpdateSourceTrigger=PropertyChanged` が未指定（既定 `LostFocus`）のため、入力直後のF5押下で `StockAllocationViewModel.cs` L112 に旧値が渡る | 指摘CHK-08は **実コードの不具合（要対応）** であることを確認しました（`StockAllocationWindow.xaml` L68 の `UpdateSourceTrigger` 既定値 `LostFocus` 起因）。XAMLバインディングに `UpdateSourceTrigger=PropertyChanged` を追加する最小差分修正で対応します。 |

### 5-4. 精査結果の集計と次ステップへの引き継ぎ
上記8件の精査により、開発者が本当に手を入れるべき項目は **わずか2件（`CHK-06` と `CHK-08` の区分A）** に絞り込まれ、残り **6件（75%）は根拠（行番号・Q&A番号・PDF取消線）付きで即時にPMへ返却・クローズ提案** できる状態になった。

- **区分C（5件）・区分B（1件）**：上記テーブルの「PM／レビュー担当者へそのまま返せる回答案」を人間がざっと目視確認（Yes/No承認）し、チェックシートへ貼り付けて返却完了。
- **区分A（2件：`CHK-06`, `CHK-08`）**：そのまま同一スレッド、または [第6章（シナリオ3）：ファイル指名型の原因調査と既存作法厳守の最小差分修正](06_targeted-bug-investigation.md) の **プロンプト3（S3-3）** へ引き継ぎ、既存フレームワーク・`BaseController`/`BaseViewModel`・`DbManager`/`DbExecutor` の作法を壊さない最小差分パッチとデグレチェックリストを作成する。

> [!TIP]
> **50件〜100件の巨大チェックシートが来た場合の回し方**
> 1回のチャットに50件全部を入れず、**機能ごと・5〜15件単位のバッチ（`batch01.txt`, `batch02.txt`, ...）**に分割して、バッチごとに新しい Copilot スレッドで S1-1 → S1-2 を回すこと。1バッチあたり5〜10分で仕分けが完了するため、100件でも半日以内に全件の根拠付き回答を返せる。

---

### 関連ドキュメント・次ステップへの導線
- **前章**：[第3章：アーキテクチャ別プレイブック（ASP.NET MVC / WPF / Spring Boot / 共通DB基盤）](03_architecture-playbook.md)
- **次章（シナリオ2）**：[第5章：解析レポート起点のファイル指名＋単体テスト4点突合](05_unit-test-4way-verification.md)
- **シナリオ3（区分Aの最小差分修正へ）**：[第6章：ファイル指名型の原因調査と既存作法厳守の最小差分修正](06_targeted-bug-investigation.md)
- **PMとの事前合意基準**：[第1章：制約環境下のAI駆動開発の思想とPM完了基準合意ガイド](01_concept-and-pm-alignment.md)
- **Excel・Q&A前処理の詳細**：[第2章：トークン制約と投入データ前処理ルール](02_context-optimization.md)
- **シナリオ1 実践ハンズオンサンプル（3スタック別）**：
  - [11: ASP.NET MVC（OrderFlow.Web）](../examples/11_mvc_scenario1_reverse_design.md)
  - [21: WPF（WarehouseClient.Wpf）](../examples/21_wpf_scenario1_reverse_design.md)
  - [31: Spring Boot（ProcureFlow.Boot）](../examples/31_springboot_scenario1_reverse_design.md)
- **実作業用チートシート**：[`CHEATSHEET.md`](../CHEATSHEET.md) / [トップへ戻る（`README.md`）](../README.md)

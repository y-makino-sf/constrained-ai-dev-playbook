# 【WPF シナリオ1】『WarehouseClient.Wpf』逆引き設計書・不整合チェックシート一括精査ハンズオン

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第4章（シナリオ1本編）](../docs/04_reverse-design-verification.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **同スタック（20系 WPF ハイブリッド）**：[20：準備＆Step 0（練習キット作成）](20_wpf_onboarding.md) ｜ **本ページ（21：シナリオ1）** ｜ [22：シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md) ｜ [23：シナリオ3（不具合調査＆最小修正）](23_wpf_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **このページの位置づけ**：[20：WPF 準備＆Step 0](20_wpf_onboarding.md) で作成した練習キット（`WarehouseClient.Wpf`）と **`00_ソース解析レポート.md`** を使い、上流PMから投下された「AI逆引き不整合チェックシート（6件：`WPF-CHK-01`〜`WPF-CHK-06`）」を根拠付きで **3区分（区分A / 区分B / 区分C［C-1〜C-3］）** へ一括仕分けする実践ウォークスルーです（読むだけでも流れを100%把握できます）。

---

## 1. シナリオ前提と今回精査するチェックシート

### 1-1. Step 0 準備済みの前提
- [20：WPF 準備＆Step 0](20_wpf_onboarding.md) の練習キット一括生成を実行し、デスクトップの `ai_playbook_practice\20_wpf_WarehouseClient` にソース9ファイルと共通資料＋`s1_reverse_check_sheet.txt` が揃っている状態。
- `raw_index.txt` から作成した **`00_ソース解析レポート.md`** を手元に保存済み。

### 1-2. 精査対象（`s1_reverse_check_sheet.txt`：`WPF-CHK-01`〜`WPF-CHK-06`）

```text
[対象ファイル名: AI逆引き_不整合チェックシート_WPF_v1.0.xlsx / 抜粋: WPF-CHK-01〜WPF-CHK-06 / 受領日: 2026-12-05]
項番	対象箇所	上流AIからの指摘内容（原文）
WPF-CHK-01	在庫引当・出荷検品画面（項目名）	画面設計書の項目名は「ロット番号」だが、一部コメントや引当処理説明では「ロットNo」と表記されており不一致。
WPF-CHK-02	在庫引当・出荷検品画面（項目No.14）	画面設計書（項目No.14）に「旧ハンディ通信ポート（COM1）設定欄」の記載があるが、StockAllocationWindow.xaml および T_STOCK_LOT に実装が見当たらない。
WPF-CHK-03	StockAllocationViewModel / xaml.cs	StockAllocationViewModel.cs で MessageBox.Show()、StockAllocationWindow.xaml.cs で ShowDialog() を直呼びしておりMVVM違反。IDialogService を新設して純MVVM化すべき。
WPF-CHK-04	StockAllocationLogic.cs	逆引き詳細設計書 §3.4 にある自動振替メソッド「AutoRebalanceLotAsync()」による残数不足時の別ロット自動引当処理が StockAllocationLogic.cs に実装されていない。
WPF-CHK-05	有効期限切れロット制御	本体画面設計書には有効期限切れロットの表示・エラー制御仕様の記載がないが、現行実装では一覧に表示したうえで確定時に ERR_LOT_EXPIRED を返しており設計書と不整合。
WPF-CHK-06	引当数量入力・F5確定	引当数量（TxtAllocateQty）を入力後、フォーカスを移動せず F5 キーで引当確定すると変更前の旧数量で引当される実装漏れがある。
```

```mermaid
flowchart LR
    S1["Step 1：プロンプト S1-1\n4資料だけで一次判定＋\n裏取りソース6件を指名"] --> CONV["Step 2：UTF-8変換\nConvert-SourceToUtf8Text.ps1\n(19.0 KB / Lxx 行番号付与)"] --> S2["Step 3：プロンプト S1-2\n実コード突合で 3区分仕分け\n＋ PM回答案テーブル出力"]
```

---

## 2. Step 1：ドキュメント間トリアージ＆ファイル指名（プロンプト S1-1）

### 🖥️ あなたがやること
1. Web版 Microsoft 365 Copilot Chat（職場アカウント）で**新しいチャット**を開き、**Think Deeper** を ON にします。
2. 以下の **4つのファイル** だけを添付し（まだC#ソース本体は添付しません）、下の **プロンプト S1-1**（[第4章](../docs/04_reverse-design-verification.md) の確定文言）を送信します。
   - `00_ソース解析レポート.md`（Step 0 で保存したもの）
   - `画面設計書_在庫引当出荷検品_v2.txt`（実務では対象シート限定PDF）
   - `qa_agreed_excerpt.txt`（有効行のみ抜粋したQ&A表）
   - `s1_reverse_check_sheet.txt`（チェックシート6件）

### 📋 Copilot へ送るプロンプト（S1-1）
~~~text
上流（または別AI）で作成された「逆引き詳細設計書／不整合チェックシート」の妥当性を精査します。
添付した『00_ソース解析レポート.md』、原本の画面設計書、仕様確認シート・Q&A合意抜粋、および精査対象ドキュメント（抜粋）を読み込み、以下の2点を出力してください。

【前提ルール】
・仕様の優先順位は「有効なQ&A合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し等の廃止記述は除外） ＞ 逆引き詳細設計書」とします。
・逆引き詳細設計書やチェックシート自体にも、AIの推測補完（ハルシネーション）、Q&A見落とし、実害のない表記ブレが含まれている前提で扱ってください。

1. ドキュメント間の照合だけで一次判定できる項目の一覧（Q&A合意の本体未反映候補、明らかな表記ブレ・取消線誤読候補）
2. 実質的な仕様不整合の有無や、逆引き記述の真偽を裏取りするために全文を読み込むべきソースコードのファイルパス一覧（画面層だけでなく呼び出し先のViewModel / Logic / DAO / 共通基盤 / .resx も含め、優先度順で最大5〜8ファイル程度）

※この時点では推測でコード不具合と断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### 🤖 Copilot から返ってくる回答例（一次判定＋6ファイル指名）

> **1. ドキュメント間の照合だけで一次判定できる項目の一覧**
> - **`WPF-CHK-01`（表記ブレ `[C-1]` 候補）**：原本画面設計書の「ロット番号」と「ロットNo」の用語揺れであり、機能・DBへの実害がない軽微な表記ブレ候補です。
> - **`WPF-CHK-02`（廃止取消線誤読 `[C-1]` 候補）**：`画面設計書_在庫引当出荷検品_v2.txt` の項目No.14「旧ハンディ通信ポート（COM1）設定欄」には **【廃止（原本では赤字取消線）】** と明記されており、第2版で廃止済み仕様の誤読候補です。
> - **`WPF-CHK-03`（過剰品質 `[C-2]` 候補）**：`qa_agreed_excerpt.txt` の **`Q&A-08`（2026-11-18）** にて「既存の `MessageBox.Show` 直呼びおよびコードビハインドの `ShowDialog()` を維持し、`IDialogService` 化は不要」と正式合意済みです。
> - **`WPF-CHK-04`（AI逆引きハルシネーション `[C-3]` 候補）**：`00_ソース解析レポート.md` 上、`StockAllocationLogic.cs` に `AutoRebalanceLotAsync` に該当するメソッド記載が見当たらず、原本設計書・Q&Aにも自動振替の仕様はありません。実コードで不在を裏取りします。
> - **`WPF-CHK-05`（Q&A合意の設計書未反映 `区分B` 候補）**：`qa_agreed_excerpt.txt` の **`Q&A-19`（2026-11-28）** に「一覧には表示するが、引当確定押下時に `ERR_LOT_EXPIRED` エラーとして引当不可とする（※本体設計書への転記待ち）」と明記されています。
>
> **2. 裏取りのため全文を読み込むべきソースコード一覧（優先度順・6ファイル）**
> 1. `Views/StockAllocationWindow.xaml`（`TxtAllocateQty` の `UpdateSourceTrigger`・`F5 KeyBinding`・グリッド列名確認）
> 2. `Views/StockAllocationWindow.xaml.cs`（`ShowDialog()` の `Owner` 指定・実害有無確認）
> 3. `ViewModels/StockAllocationViewModel.cs`（`MessageBox.Show()` の実装確認・`InputAllocateQty` 参照確認）
> 4. `Logics/StockAllocationLogic.cs`（`AutoRebalanceLotAsync` 有無・`Q&A-19` 有効期限チェック実装確認）
> 5. `Dao/StockDao.cs`（`T_STOCK_LOT` 参照列に旧ハンディ通信ポートが存在しないことの裏取り）
> 6. `Properties/Resources.resx`（`ERR_LOT_EXPIRED` の定義文言確認）

---

## 3. Step 2：指名された6ファイルを UTF-8 `.txt` に変換する（`Convert-SourceToUtf8Text.ps1`）

### 🖥️ あなたがやること
Copilot が指名した 6ファイル（Shift-JIS の `StockAllocationLogic.cs` / `StockDao.cs` / `Resources.resx` を含む）を [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で **BOMなしUTF-8・行番号（`L{n}:`）付き** の **`nominated_sources_utf8.txt`** に一括変換します。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient\WarehouseClient.Wpf'
@'
Views/StockAllocationWindow.xaml
Views/StockAllocationWindow.xaml.cs
ViewModels/StockAllocationViewModel.cs
Logics/StockAllocationLogic.cs
Dao/StockDao.cs
Properties/Resources.resx
'@ | Set-Clipboard
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -UseClipboard
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のWPFソリューション／プロジェクトルート**（例：`"C:\Work\MyWpfClient"`）へ書き換えます。
> - `-UseClipboard`：クリップボードから指名ファイル一覧を読み込みます。実務では **S1-1 で Copilot が返したリストをブラウザから `Ctrl + C` するだけ**でそのまま実行できます（番号・日本語補足が付いたまま自動抽出。必ず `.xaml.cs` が入っているか5秒確認してください）。
> - よく使う任意オプション：`-SplitFiles`（1ファイル結合でなく個別 `.txt` 出力）、`-OutputDirectory`（デスクトップ以外への出力）、`path:開始行-終了行`（巨大ファイルの部分抜粋）。

<details>
<summary>👀 出力された <code>nominated_sources_utf8.txt</code>（実測 19.0 KB）の主要抜粋と行番号 <code>Lxx</code></summary>

```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Views/StockAllocationWindow.xaml | 元コード: UTF-8 (No BOM) | 行数: 56 | 3.9 KB
  [02] Views/StockAllocationWindow.xaml.cs | 元コード: UTF-8 (No BOM) | 行数: 50 | 2.2 KB
  [03] ViewModels/StockAllocationViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 137 | 5.4 KB
  [04] Logics/StockAllocationLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 54 | 2.3 KB
  [05] Dao/StockDao.cs | 元コード: Shift-JIS (CP932) | 行数: 72 | 3.4 KB
  [06] Properties/Resources.resx | 元コード: Shift-JIS (CP932) | 行数: 18 | 0.9 KB
----------------------------------------
       合計出力サイズ    : 19.0 KB (19,465 bytes)
```

```text
==== FILE: Views/StockAllocationWindow.xaml (Encoding: UTF-8 (No BOM), Lines: 56) ====
L8:         <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
...
L32:                 <DataGridTextColumn Header="ロット番号" Binding="{Binding LotNo}" Width="140" />
...
L49:             <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
==== END FILE: Views/StockAllocationWindow.xaml ====

==== FILE: Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (No BOM), Lines: 50) ====
L29:         private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
L34:             var dlg = new PrintPreviewDialog(lotNo);
L35:             dlg.Owner = this;
L36:             dlg.ShowDialog();
L37:         }
==== END FILE: Views/StockAllocationWindow.xaml.cs ====

==== FILE: ViewModels/StockAllocationViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 137) ====
L83:             // Q&A-08 合意により MessageBox.Show を直接呼び出す
L84:             var confirm = MessageBox.Show("在庫引当を確定しますか？", "確認", MessageBoxButton.YesNo, MessageBoxImage.Question);
==== END FILE: ViewModels/StockAllocationViewModel.cs ====

==== FILE: Logics/StockAllocationLogic.cs (Encoding: Shift-JIS (CP932), Lines: 54) ====
L25:             // Q&A-19 合意：一覧には表示するが確定時に有効期限切れチェックを行う
L26:             if (lot.ExpiryDate.Date < targetDate.Date)
L27:             {
L28:                 return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);
L29:             }
==== END FILE: Logics/StockAllocationLogic.cs ====

==== FILE: Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 72) ====
L19:             sql.AppendLine("SELECT LOT_NO, ITEM_CD, EXPIRY_DATE, AVAILABLE_QTY, ALLOCATED_QTY, LAST_ALLOCATED_AT, REMARKS");
L20:             sql.AppendLine("FROM T_STOCK_LOT WHERE 1 = 1");
==== END FILE: Dao/StockDao.cs ====

==== FILE: Properties/Resources.resx (Encoding: Shift-JIS (CP932), Lines: 18) ====
L9:   <data name="ERR_LOT_EXPIRED" xml:space="preserve">
L10:     <value>有効期限切れのロットは引当できません。</value>
L11:   </data>
==== END FILE: Properties/Resources.resx ====
```
</details>

---

## 4. Step 3：指名ソース突合による3区分一括仕分け（プロンプト S1-2）

### 🖥️ あなたがやること
Step 1 と**同じチャット欄**にデスクトップの **`nominated_sources_utf8.txt`**（19.0 KB）を添付し、下の **プロンプト S1-2**（[第4章](../docs/04_reverse-design-verification.md) の確定文言）を送信します。

### 📋 Copilot へ送るプロンプト（S1-2）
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

### 🤖 Copilot から返ってくる回答例（3区分仕分け＋PM回答案テーブル）

| 項番 / 対象箇所 | 仕分け区分 | 突合した根拠（Q&A / 設計書 / ソース・行番号） | PM／レビュー担当者へそのまま返せる回答案 |
| :--- | :--- | :--- | :--- |
| **WPF-CHK-01**<br>在庫引当・出荷検品画面（項目名） | **区分C**<br>`[C-1: 表記ブレ]` | ・`Views/StockAllocationWindow.xaml` L32 で画面列ヘッダは「`ロット番号`」、プロパティは `LotNo` で実装済み<br>・`Dao/StockDao.cs` L19 の物理列は `LOT_NO` であり、機能・DBデータへの影響なし | 指摘 `WPF-CHK-01` について現行ソース（`StockAllocationWindow.xaml` L32）と照合しました。「ロットNo」と「ロット番号」の軽微な表記揺れのみで処理・DB影響はないため、事前合意基準に基づき **対応対象外（表記ブレ・実害なし）** としてクローズ提案いたします。 |
| **WPF-CHK-02**<br>在庫引当・出荷検品画面（項目No.14） | **区分C**<br>`[C-1: 表記ブレ]` | ・`画面設計書_在庫引当出荷検品_v2.txt` 項目No.14「旧ハンディ通信ポート（COM1）設定欄」に **【廃止（原本では赤字取消線）】** の記載あり<br>・`StockAllocationWindow.xaml`（L1〜L56）・`Dao/StockDao.cs`（L19）ともに廃止済みで正常 | 指摘 `WPF-CHK-02` について原本画面設計書（項目No.14）を確認したところ、該当項目は**赤字取消線による廃止済み仕様**でした（テキスト抽出時の取消線消失による誤検出と推測されます）。現行実装が正のため **対応対象外** としてクローズいたします。 |
| **WPF-CHK-03**<br>`StockAllocationViewModel` / `.xaml.cs` | **区分C**<br>`[C-2: 過剰品質]` | ・有効Q&A抜粋 **`Q&A-08`**（2026-11-18合意）：「既存の `MessageBox.Show` 直呼びおよびコードビハインドの `ShowDialog()` を維持し、`IDialogService` 化不要」<br>・`StockAllocationViewModel.cs` L84（`MessageBox.Show`）・`StockAllocationWindow.xaml.cs` L35〜L36（`dlg.Owner = this; dlg.ShowDialog();`）は合意準拠 | 指摘 `WPF-CHK-03` について現行ソース（`StockAllocationViewModel.cs` L84、`StockAllocationWindow.xaml.cs` L35〜L36）を確認しました。**`Q&A-08`** にて既存ハイブリッド構成（`MessageBox.Show` / `ShowDialog()` 維持）が合意済みのため、事前合意基準に基づき **対応対象外（過剰品質）** としてクローズ提案いたします。 |
| **WPF-CHK-04**<br>`StockAllocationLogic.cs` | **区分C**<br>`[C-3: AI逆引きハルシネーション疑い]` | ・`StockAllocationLogic.cs`（L1〜L54 全文）および `00_ソース解析レポート.md` の全ファイル一覧に `AutoRebalanceLotAsync()` は一切存在しない<br>・原本画面設計書・Q&A抜粋にも「残数不足時の別ロット自動振替」の仕様記載なし | 逆引き詳細設計書 §3.4 の「`AutoRebalanceLotAsync()` による別ロット自動引当」について現行ソース全体および原本設計書・Q&Aを照合しましたが、該当メソッド・仕様が存在しません（AI逆生成時の推測補完の可能性があります）。現行の在庫不足エラー抑止（`StockAllocationLogic.cs` L36〜L39）を正としてよいかご確認をお願いします。 |
| **WPF-CHK-05**<br>有効期限切れロット制御 | **区分B**<br>（Q&A合意の設計書未反映） | ・有効Q&A抜粋 **`Q&A-19`**（2026-11-28合意）：「一覧には表示するが、引当確定押下時に `ERR_LOT_EXPIRED` エラーとして引当不可とする」<br>・`Logics/StockAllocationLogic.cs` L25〜L29 および `Properties/Resources.resx` L9〜L11 が合意通りに実装済み | 指摘 `WPF-CHK-05` について確認しました。現行ソース（`StockAllocationLogic.cs` L26〜L29）の実装は **`Q&A-19`** の合意内容と完全一致しており、本体画面設計書側への転記漏れが原因です。プログラム修正は不要のため、設計書改訂バックログ（画面設計書 §2 業務ルールへの追記）への記録のみお願いいたします。 |
| **WPF-CHK-06**<br>引当数量入力・`F5` 確定 | **区分A**<br>（実不整合・要対応） | ・画面設計書 項目③「`F5` キー押下時点で入力欄に表示されている最新値で即座に引当確定」と定義<br>・`Views/StockAllocationWindow.xaml` L8 で `KeyBinding Key="F5"` を定義する一方、L49 `<TextBox x:Name="TxtAllocateQty" ... Text="{Binding InputAllocateQty}" />` に `UpdateSourceTrigger=PropertyChanged` が未指定（既定 `LostFocus`）のため旧値のまま確定される | 指摘 `WPF-CHK-06` は **実コードの実装不整合（要対応）** であることを確認しました（`StockAllocationWindow.xaml` L49 の `UpdateSourceTrigger` 指定漏れ）。既存構造に沿って `UpdateSourceTrigger=PropertyChanged` を追加する最小差分修正で対応します。 |

---

## 5. まとめと次ステップ

6件のうち **5件（83%）はプログラム修正不要** と根拠付きで切り分けられ、人間が手を動かすべき真の課題は **`WPF-CHK-06`（区分A）1件だけ** に絞られました。

- **区分C（`WPF-CHK-01`〜`04`）・区分B（`WPF-CHK-05`）**：上記テーブル右列の回答案を目視確認してチェックシートへ貼り付けてPMへ返却します。
- **区分A（`WPF-CHK-06`）の最小差分修正を見る**：単体テスト検証とあわせて最小差分コードを確認したい場合は [22：WPF シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md)、または [23：WPF シナリオ3（不具合調査＆最小差分修正）](23_wpf_scenario3_bug_investigation.md) へ進んでください。

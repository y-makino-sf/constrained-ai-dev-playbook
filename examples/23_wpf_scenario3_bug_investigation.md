# 【WPF シナリオ3】『WarehouseClient.Wpf』ファイル指名型の不具合調査 ＆ 既存ハイブリッド厳守の最小差分修正ハンズオン

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第6章（シナリオ3本編）](../docs/06_targeted-bug-investigation.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **同スタック（20系 WPF ハイブリッド）**：[20：準備＆Step 0（練習キット作成）](20_wpf_onboarding.md) ｜ [21：シナリオ1（逆引き設計書・チェック表精査）](21_wpf_scenario1_reverse_design.md) ｜ [22：シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md) ｜ **本ページ（23：シナリオ3）**
>
> **他スタックのオンボーディング**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **このページの位置づけ**：[20：WPF 準備＆Step 0](20_wpf_onboarding.md) で作成した練習キット（`WarehouseClient.Wpf`）と **`00_ソース解析レポート.md`** を使い、結合テスト・運用保守で発生する3つの例外クラッシュ（`InvalidCastException` / `NullReferenceException`）を、**①仮説切り分け＋`.xaml.cs` 必須指名（S3-1） → ②行単位トレース＆同一ファイル内類似バグ検出（S3-2） → ③お節介リファクタ禁止の最小差分修正＆横展開チェック（S3-3）** の流れで解決する実践ウォークスルーです。

---

## 1. シナリオ前提と今回調査する不具合報告（`s3_bug_report.txt`）

### 1-1. Step 0 準備済みの前提
- [20：WPF 準備＆Step 0](20_wpf_onboarding.md) の練習キット一括生成を実行し、デスクトップの `ai_playbook_practice\20_wpf_WarehouseClient` にソース9ファイルと `s3_bug_report.txt` が揃っている状態。
- `raw_index.txt` から作成した **`00_ソース解析レポート.md`** を手元に保存済み。

### 1-2. 不具合報告の内容（`s3_bug_report.txt`）

```text
# 不具合報告・再現手順・例外抜粋（WarehouseClient.Wpf）

1. 発生している事象
   - 【事象1】倉庫端末で未検品ロット（T_STOCK_LOT.LAST_ALLOCATED_AT が NULL）を含む品目「ITEM-A01」を検索した瞬間、System.InvalidCastException（「DBNull から他の型への無効なキャストです。」）が発生して画面が落ちる。
   - 【事象2】既検品ロットを選択した状態で、存在しない品目コードで再検索しグリッド行がクリアされた瞬間、System.NullReferenceException が発生する（また行選択時も状態メモ欄の表示が ViewModel 側と競合する）。
   - 【事象3（関連報告）】一覧でどの行も選択していない状態で「検品票印刷」ボタンを押すと System.NullReferenceException で異常終了する。

2. 再現手順（操作文脈）
   1) 在庫引当・出荷検品画面を起動する。
   2) 品目コードに「ITEM-A01」を入力して「検索」ボタンを押す → 事象1発生。
   3) 既検品ロット（LOT-202612-01）をクリック選択後、品目コード「NONE-999」で再検索 → 事象2発生。
   4) 画面起動直後（行未選択状態）で「検品票印刷」ボタンをクリック → 事象3発生。

3. 前提DBデータ抜粋（T_STOCK_LOT）
   LOT_NO=LOT-202612-01 | ITEM_CD=ITEM-B01 | EXPIRY_DATE=2027-06-30 | AVAILABLE_QTY=100.00 | ALLOCATED_QTY=10.00 | LAST_ALLOCATED_AT=2026-12-01 09:30:00 | REMARKS=通常在庫
   LOT_NO=LOT-202612-02 | ITEM_CD=ITEM-A01 | EXPIRY_DATE=2027-08-31 | AVAILABLE_QTY=50.00  | ALLOCATED_QTY=0.00  | LAST_ALLOCATED_AT=NULL                | REMARKS=NULL
```

```mermaid
flowchart LR
    S1["Step 1：プロンプト S3-1\n仮説4区分 ＋ .xaml.cs 必須で\n6ファイルを指名"] --> CONV["Step 1.5：UTF-8変換\nConvert-SourceToUtf8Text.ps1\n(20.3 KB / Lxx 行番号付与)"] --> S2["Step 2：プロンプト S3-2\n行単位トレース ＋ 同一ファイル内\n類似 null バグ検出"] --> S3["Step 3：プロンプト S3-3\nお節介リファクタ禁止の最小差分\n＋ 横展開チェックリスト"]
```

---

## 2. Step 1：事象整理と調査対象ソースの指名（プロンプト S3-1 → UTF-8変換）

### 2-1. プロンプト S3-1 の実行

Web版 Microsoft 365 Copilot Chat（Think Deeper ON）で**新しいチャット**を開き、**`00_ソース解析レポート.md`** と **`s3_bug_report.txt`** を添付（実務ではエラー画面キャプチャも `Win + Shift + S` → `Ctrl + V` で直貼り）して、確定 **プロンプト S3-1**（[第6章](../docs/06_targeted-bug-investigation.md) の確定文言）を送信します。

**Copilot へ送るプロンプト（S3-1）**
~~~text
発生している不具合の原因調査を行います。
添付した『00_ソース解析レポート.md』、事象・再現手順メモ、エラー画面キャプチャを読み込み、以下の2点を出力してください。

1. 現時点で想定される原因仮説の切り分け（①画面UI・JS・XAMLバインディング層 / ②業務ロジック・状態引き継ぎ層 / ③共通基盤・DB・文字コード層 / ④マスタデータ・環境設定・古い資材などの非コード要因）
2. 原因を特定するために全文を読み込むべきソースコードのファイルパス一覧（対象画面一式に加え、継承元の BaseController / BaseViewModel、共通DB基盤 DbManager / DbExecutor、画面固有 .js / Converter / .resx も含め、優先度順で最大5〜8ファイル程度）

※ASP.NET MVCの場合は「Controller + ViewModel + .cshtml + 画面固有.js」、WPFの場合は「.xaml + .xaml.cs（省略禁止） + ViewModel + 関連Converter」をセットで候補に含めてください。
※この時点では推測で原因や修正コードを断定せず、指名ファイルごとの確認観点のみを出してください。
~~~

> **Copilot（Think Deeper）のプロンプト S3-1 回答例**
>
> **1. 現時点で想定される原因仮説の切り分け**
> - **① 画面UI・XAMLバインディング／コードビハインド層**：`AllocationGrid_SelectionChanged` での `SelectedItem == null` ガード漏れ・`TxtStatusMemo` 直接操作によるVM競合、および `BtnPrintSlip_Click` での未選択時 `null` ガード漏れ（事象2・事象3）。
> - **② 業務ロジック・状態引き継ぎ層**：再検索時に `AllocationItems.Clear()` された際、`SelectedAllocation` の状態遷移とイベント発火順が影響している可能性。
> - **③ 共通基盤・DB層**：`StockDao.SearchStockLots` の `DataRow` マッピング時、`LAST_ALLOCATED_AT IS NULL`（`DBNull.Value`）をガードせず `Convert.ToDateTime` している可能性（事象1）。
> - **④ 非コード要因**：DB実データ自体に `NULL` が許容されている仕様（`T_STOCK_LOT.LAST_ALLOCATED_AT NULL`）であり、マスタ設定ミスではなくプログラム側の `DBNull` 対応漏れである可能性が高い。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・6ファイル）**
> ※WPFハイブリッド構成のため、`.xaml` と **`.xaml.cs`（省略禁止）** をセットで指名します。
> 1. `Views/StockAllocationWindow.xaml`（`DataGrid SelectionChanged`、`SelectedItem`、`TxtStatusMemo`、`BtnPrintSlip` の配線確認）
> 2. `Views/StockAllocationWindow.xaml.cs`（`AllocationGrid_SelectionChanged` と `BtnPrintSlip_Click` の `null` ガード・UI直書き確認）
> 3. `ViewModels/StockAllocationViewModel.cs`（`ExecuteSearch` のクリア処理、`StatusMemo`、`SelectedAllocation` 更新確認）
> 4. `Dao/StockDao.cs`（`SearchStockLots` 内の `DataRow` → `StockLotRowViewModel` 変換処理の `DBNull` ガード確認）
> 5. `Logics/StockAllocationLogic.cs`（`FindLots` の中継処理・例外握りつぶし有無確認）
> 6. `Common/BaseViewModel.cs`（`SetProperty` による通知挙動の確認）

### 2-2. `Convert-SourceToUtf8Text.ps1` による6ファイル変換（実測 20.3 KB）

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient\WarehouseClient.Wpf'
@'
Views/StockAllocationWindow.xaml
Views/StockAllocationWindow.xaml.cs
ViewModels/StockAllocationViewModel.cs
Dao/StockDao.cs
Logics/StockAllocationLogic.cs
Common/BaseViewModel.cs
'@ | Set-Clipboard
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -UseClipboard
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のWPFソリューション／プロジェクトルート**（例：`"C:\Work\MyWpfClient"`）へ書き換えます。
> - `-UseClipboard`：実務では **S3-1 で Copilot が返した指名リストをブラウザから `Ctrl + C` してそのまま実行**できます（`App.config` を含めても既定 `-MaskSecrets $true` でパスワード等は自動マスクされます）。
> - よく使う任意オプション：`-SplitFiles`（個別 `.txt` 出力）、`-OutputDirectory`（出力先変更）、`path:開始行-終了行`（巨大コードビハインド／ViewModel の部分抜粋）。

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code>（実測 20.3 KB / 20,792 bytes）の主要抜粋と行番号 <code>Lxx</code></summary>

```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Views/StockAllocationWindow.xaml | 元コード: UTF-8 (No BOM) | 行数: 56 | 3.9 KB
  [02] Views/StockAllocationWindow.xaml.cs | 元コード: UTF-8 (No BOM) | 行数: 50 | 2.2 KB
  [03] ViewModels/StockAllocationViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 137 | 5.4 KB
  [04] Dao/StockDao.cs | 元コード: Shift-JIS (CP932) | 行数: 72 | 3.4 KB
  [05] Logics/StockAllocationLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 54 | 2.3 KB
  [06] Common/BaseViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 57 | 2.2 KB
----------------------------------------
       合計出力サイズ    : 20.3 KB (20,792 bytes)
```

```text
==== FILE: Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (No BOM), Lines: 50) ====
L21:         private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
L22:         {
L23:             var vm = this.DataContext as StockAllocationViewModel;
L24:             // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
L25:             var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
L26:             TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
L27:         }
L28: 
L29:         private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
L30:         {
L31:             var vm = this.DataContext as StockAllocationViewModel;
L32:             // 未選択時（SelectedAllocation == null）の null ガード漏れ
L33:             var lotNo = vm.SelectedAllocation.LotNo;
L34:             var dlg = new PrintPreviewDialog(lotNo);
L35:             dlg.Owner = this;
L36:             dlg.ShowDialog();
L37:         }
==== END FILE: Views/StockAllocationWindow.xaml.cs ====

==== FILE: ViewModels/StockAllocationViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 137) ====
L55:         private void ExecuteSearch()
L56:         {
L57:             AllocationItems.Clear();
L58:             foreach (var item in _logic.FindLots(ItemCodeFilter))
L59:             {
L60:                 AllocationItems.Add(item);
L61:             }
L62:         }
==== END FILE: ViewModels/StockAllocationViewModel.cs ====

==== FILE: Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 72) ====
L40:             foreach (DataRow row in dt.Rows)
L41:             {
L42:                 list.Add(new StockLotRowViewModel
L43:                 {
L44:                     LotNo = row["LOT_NO"].ToString(),
L45:                     ItemCode = row["ITEM_CD"].ToString(),
L46:                     ExpiryDate = Convert.ToDateTime(row["EXPIRY_DATE"]),
L47:                     AvailableQty = Convert.ToDecimal(row["AVAILABLE_QTY"]),
L48:                     AllocatedQty = Convert.ToDecimal(row["ALLOCATED_QTY"]),
L49:                     Remarks = row["REMARKS"].ToString(),
L50:                     // バグ：未検品ロットで LAST_ALLOCATED_AT が NULL（DBNull.Value）のとき InvalidCastException
L51:                     LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
L52:                 });
L53:             }
==== END FILE: Dao/StockDao.cs ====
```
</details>

---

## 3. Step 2：行単位トレースによる根本原因特定＆類似バグ検出（プロンプト S3-2）

### 3-1. プロンプト S3-2 の実行

Step 1 と**同じチャット欄**に `nominated_sources_utf8.txt`（20.3 KB）を添付し、確定 **プロンプト S3-2**（[第6章](../docs/06_targeted-bug-investigation.md) の確定文言）を送信します。

**Copilot へ送るプロンプト（S3-2）**
~~~text
指名されたソースファイルを添付しました。
再現手順・エラー画面の状態とソースコードの実行経路を行単位でトレースし、以下の3点を出力してください。

1. 根本原因の判定（①ソースコードの不具合 / ②前提マスタデータ・環境設定・資材差異 / ③設計仕様自体の未定義・矛盾）
2. 原因箇所の実行トレースと根拠（該当ファイル名、行番号 Lxx、変数の値・状態遷移、なぜ特定操作で不具合が起きるかのメカニズム）
3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無

※ストアドプロシージャ（.sql）や呼び出し元クラスなど追加で読むべきファイルがあれば、推測で補完せずファイルパスを追加指名してください。
~~~

### 3-2. Copilot の回答例（行単位トレース＋類似 `null` バグ検出）

> **1. 根本原因の判定**
> - 事象1〜3はいずれも **①ソースコードの不具合** と判定します（DB定義上 `T_STOCK_LOT.LAST_ALLOCATED_AT` / `REMARKS` の `NULL` および画面上の行未選択は正当な状態であり、非コード要因ではありません）。
>
> **2. 原因箇所の実行トレースと根拠**
> - **【事象1：未検品NULLロット検索時の `InvalidCastException`】**
>   1. `StockAllocationWindow.xaml` L23 の `SearchCommand` 押下で `StockAllocationViewModel.cs` L55 `ExecuteSearch()` → L58 `_logic.FindLots(ItemCodeFilter)` → `StockAllocationLogic.cs` L15 `_dao.SearchStockLots(itemCode)` を実行。
>   2. `Dao/StockDao.cs` L40〜L53 の `DataRow` マッピングにおいて、DB列 `LAST_ALLOCATED_AT` が `NULL` の場合、`row["LAST_ALLOCATED_AT"]` の値は `DBNull.Value` となる。
>   3. しかし L51 が `Convert.ToDateTime(row["LAST_ALLOCATED_AT"])` を **`row.IsNull(...)` ガードなし** で実行しているため、`StockLotRowViewModel.LastAllocatedAt` 自体は `DateTime?`（ViewModel L129）であるにもかかわらず `System.InvalidCastException` が送出される。
> - **【事象2：再検索行クリア時の `NullReferenceException` ＆ `StatusMemo` 競合】**
>   1. 既検品ロット（`LOT-202612-01`）を選択した状態で再検索すると、`StockAllocationViewModel.cs` L57 `AllocationItems.Clear()` が実行される。
>   2. これにより `AllocationGrid.SelectedItem` が `null` に変化し、`StockAllocationWindow.xaml` L29 の `SelectionChanged="AllocationGrid_SelectionChanged"` が発火する。
>   3. `Views/StockAllocationWindow.xaml.cs` L25 で `selected` が `null` になるが、`null` ガードがないため L26 `selected.LotNo` 参照時に `System.NullReferenceException` で落ちる。
>   4. また通常行選択時にも L26 が `TxtStatusMemo.Text = ...` でUIコントロールを直接上書きしており、`StockAllocationWindow.xaml` L51 の `Text="{Binding StatusMemo, Mode=TwoWay}"`（および ViewModel L99 `StatusMemo` 更新）と競合する。
>
> **3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無**
> - **同一ファイル内（`Views/StockAllocationWindow.xaml.cs` L29〜L37）**：`BtnPrintSlip_Click` 内の L33 `var lotNo = vm.SelectedAllocation.LotNo;` にも **`vm == null` および `vm.SelectedAllocation == null` のガードが欠落** しており、これが **事象3（未選択時の検品票印刷クラッシュ）の直接原因** です。
> - **同一ループ内（`Dao/StockDao.cs` L44〜L49）**：`row["REMARKS"].ToString()` 自体は `DBNull.Value.ToString()` が空文字を返すため例外にはなりませんが、L46 `EXPIRY_DATE`・L47 `AVAILABLE_QTY`・L48 `ALLOCATED_QTY` とあわせて `row.IsNull(...)` で統一ガードしておくのが安全です。

---

## 4. Step 3：お節介リファクタ禁止の最小差分修正（プロンプト S3-3）

### 4-1. ここで絶対に避ける「NG修正例（お節介リファクタリング事故）」

制約を付けずにAIへ「この3つのバグを直して」と頼むと、次のような**破壊的リファクタリング案**を出してきます。

```xml
<!-- ❌ NG修正例1：新規NuGet（Microsoft.Xaml.Behaviors.Wpf）の導入＆コードビハインド全廃 -->
<DataGrid ItemsSource="{Binding AllocationItems}" SelectedItem="{Binding SelectedAllocation}">
    <i:Interaction.Triggers>
        <i:EventTrigger EventName="SelectionChanged">
            <i:InvokeCommandAction Command="{Binding SelectionChangedCommand}" />
        </i:EventTrigger>
    </i:Interaction.Triggers>
</DataGrid>
```
```csharp
// ❌ NG修正例2：Dao を勝手に Dapper や EF Core へ全面書き換え（既存 DataTable/SqlDataAdapter 作法を破壊）
using (var conn = new SqlConnection(_connStr))
{
    return conn.Query<StockLotRowViewModel>("SELECT ...").ToList();
}
```
> **なぜ事故になるか**：VDI・閉域環境では新規 NuGet（`Microsoft.Xaml.Behaviors.Wpf` / `Dapper` 等）の追加自体が禁止されていることが多く、さらに `.xaml.cs` や `Dao` の構造を全面改修すると広範囲の回帰テストが必要になります。

### 4-2. プロンプト S3-3 の実行（既存ハイブリッド厳守）

同じチャット欄で、**【既存アーキテクチャ厳守ルール】** を明記した **プロンプト S3-3**（[第6章](../docs/06_targeted-bug-investigation.md) の確定プロンプト3）を送信します。

**Copilot へ送るプロンプト（S3-3）**
~~~text
特定されたソース不具合について、以下の【既存アーキテクチャ厳守ルール】に従って最小差分の修正案を作成してください。

【既存アーキテクチャ厳守ルール（絶対遵守）】
1. 現行ターゲットフレームワーク（C# 7.3 / .NET Framework 4.8 / WPF）でそのままコンパイル可能な構文のみを使用すること（勝手に最新C#構文や全面的な async/await 化を持ち込まない）。
2. 新規NuGetパッケージ（EF Core / Dapper / DIコンテナ / MVVMライブラリ等）の追加、クラス分割、デザインパターン変更などのリファクタリングは一切行わないこと。
3. 既存の実装作法（DI有無、BaseController / BaseViewModel の継承規約、DbManager / DbExecutor のトランザクション・例外処理、WPFのコードビハインド混在構造、StringBuilder パラメータ化SQL、DataTable / DataRow の DBNull ガード、.resx メッセージ参照）を100%踏襲し、変更行数を最小限に抑えること。

【出力項目】
1. 修正方針サマリ（既存構造を壊さず最小リスクで直すポイント）
2. ファイル別の修正コード差分（該当行番号の目安と「変更前」「変更後」が明確に比較できる形式）
3. デグレ防止・横展開影響チェックリスト
   ・ASP.NET MVCの場合：エラー再描画時の ViewBag/ViewData 再設定、HiddenFor 保持、disabled/[Bind] 影響、画面JSとModelStateの二重検証整合
   ・WPFの場合：Bindingパス一致、UpdateSourceTrigger の反映タイミング、.xaml.cs イベントハンドラとの二重発火・競合、DataGrid SelectedItem の未選択（null）ガード
   ・共通メソッド／DAOを変更した場合：呼び出し元の他画面・バッチへの影響と再テストすべき観点
~~~

### 4-3. ✅ OK最小差分修正例（S3-3 出力結果）

#### 1. `Dao/StockDao.cs`（L42〜L52：Shift-JIS 保存維持・`row.IsNull` ガード最小追加）
```csharp
// 【変更前】L42-L52
list.Add(new StockLotRowViewModel
{
    LotNo = row["LOT_NO"].ToString(),
    ItemCode = row["ITEM_CD"].ToString(),
    ExpiryDate = Convert.ToDateTime(row["EXPIRY_DATE"]),
    AvailableQty = Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row["REMARKS"].ToString(),
    // バグ：未検品ロットで LAST_ALLOCATED_AT が NULL（DBNull.Value）のとき InvalidCastException
    LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});

// 【変更後】L42-L52（既存 DataTable/DataRow 構造のまま DBNull ガード追加）
list.Add(new StockLotRowViewModel
{
    LotNo = row.IsNull("LOT_NO") ? string.Empty : row["LOT_NO"].ToString(),
    ItemCode = row.IsNull("ITEM_CD") ? string.Empty : row["ITEM_CD"].ToString(),
    ExpiryDate = Convert.ToDateTime(row["EXPIRY_DATE"]),
    AvailableQty = row.IsNull("AVAILABLE_QTY") ? 0m : Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = row.IsNull("ALLOCATED_QTY") ? 0m : Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row.IsNull("REMARKS") ? string.Empty : row["REMARKS"].ToString(),
    LastAllocatedAt = row.IsNull("LAST_ALLOCATED_AT") ? (DateTime?)null : Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});
```

#### 2. `Views/StockAllocationWindow.xaml.cs`（L21〜L37：既存イベントハンドラ構造維持＋`null` ガード＆VM統一）
```csharp
// 【変更前】L21-L37
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
    var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
    TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
}

private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    // 未選択時（SelectedAllocation == null）の null ガード漏れ
    var lotNo = vm.SelectedAllocation.LotNo;
    var dlg = new PrintPreviewDialog(lotNo);
    dlg.Owner = this;
    dlg.ShowDialog();
}

// 【変更後】L21-L52（既存イベントハンドラを維持し、null ガード＋vm.StatusMemo 統一のみ実施）
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    if (vm == null)
    {
        return;
    }

    var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
    if (selected == null)
    {
        vm.StatusMemo = string.Empty;
        return;
    }

    vm.StatusMemo = string.Format("{0} / {1}", selected.LotNo, selected.Remarks ?? string.Empty);
}

private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    if (vm == null || vm.SelectedAllocation == null)
    {
        MessageBox.Show("印刷対象のロットを選択してください。", "確認", MessageBoxButton.OK, MessageBoxImage.Information);
        return;
    }

    var lotNo = vm.SelectedAllocation.LotNo;
    var dlg = new PrintPreviewDialog(lotNo);
    dlg.Owner = this;
    dlg.ShowDialog();
}
```

### 4-4. 横展開・デグレ防止チェックリスト

| 確認対象 | チェック観点 | 再テスト・横展開方法 |
| :--- | :--- | :--- |
| **`Dao/StockDao.SearchStockLots` の呼び出し元** | `LastAllocatedAt` が `null` の行を受け取る他画面・帳票がないか | `00_ソース解析レポート.md` または PowerShell の `Select-String -Pattern "SearchStockLots|FindLots"` で全参照元を抽出し、`LastAllocatedAt.Value` を無条件参照していないか確認。 |
| **同 `.xaml` 内のバインディング整合** | `LastAllocatedAt` が `null` のときの `StringFormat=yyyy/MM/dd HH:mm` 表示 | `StockAllocationWindow.xaml` L42 が空欄表示になり、例外や `"0001/01/01"` 表示にならないこと。 |
| **`TxtStatusMemo` の二重更新有無** | 選択変更後と引当確定後（ViewModel L99）の文字列整合 | 行選択直後に `LOT-XXXX / 備考`、引当確定直後に `LOT-XXXX / 引当済:xx.xx` が表示され、再検索クリア時に空文字に戻ること。 |
| **他画面の `.xaml.cs` `SelectedItem` 参照** | 同じ WPF ソリューション内の他画面の `SelectionChanged` / `Click` | `raw_index.txt` で `SelectionChanged=` や `Click=` を持つ `.xaml.cs` を一覧化し、未選択（`null`）ガード漏れを横展開点検する。 |

---

## 5. お片付けと次のアクション

これで `20`〜`23` の WPF ハイブリッド全シナリオ（Step 0 → シナリオ1 → シナリオ2 → シナリオ3）の体験が完了です！練習フォルダを消す場合は、以下の1行を実行してください。

```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient') -Recurse -Force
```

- **実務でそのまま使う**：[1ページ実作業チートシート（CHEATSHEET.md）](../CHEATSHEET.md)
- **他スタックのハンズオンを見る**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

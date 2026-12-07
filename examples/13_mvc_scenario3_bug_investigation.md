# 【ASP.NET MVC シナリオ3】`OrderFlow.Web` 不具合原因調査 ＆ 既存作法厳守の最小差分修正ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [10：MVC オンボーディング（練習キット生成）](10_mvc_onboarding.md) ｜ [第6章（シナリオ3本編）](../docs/06_targeted-bug-investigation.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md)
>
> **同スタックの他シナリオ**：[11：シナリオ1（逆引き設計書精査）](11_mvc_scenario1_reverse_design.md) ｜ [12：シナリオ2（単体テスト4点突合）](12_mvc_scenario2_unit_test_4way.md)

---

## 0. 前提サマリ（Step 0 完了済みからスタート）

本ページは、[10：MVC オンボーディング](10_mvc_onboarding.md) で作成した **`OrderFlow.Web` 練習キット** と **`00_ソース解析レポート.md`** を使い、結合テスト・運用保守で飛び込んでくる不具合報告（`s3_bug_report.txt`）を **[第6章（シナリオ3）](../docs/06_targeted-bug-investigation.md) の S3-1 → UTF-8変換 → S3-2 → S3-3** で解決する実践ウォークスルーです（読むだけでも完結します）。

### 今回調査する不具合報告（`s3_bug_report.txt` の2事象）
1. **事象①：出荷指示登録・更新画面（`/Shipment/Entry`）の500クラッシュ＆再送信失敗**
   - 再現手順1：既存指示（`ShipmentId=501`）で引当超過の数量 `9999` を送信 → 業務エラー `MSG_E012` が出るはずが、`ViewData` 欠落の `InvalidOperationException`（500エラー）でクラッシュする。
   - 再現手順2：入力エラー再描画後に正しい数量 `10` で再送信すると、「他端末で更新されたため保存できません。」になり更新できない（`RowVersion` 消失疑い）。
2. **事象②：出荷指示一覧検索（`/Shipment/Search`）で倉庫指定時のみ SQL構文エラー**
   - 条件空なら正常だが、倉庫コード=`WH01` を指定した時だけ `SqlException: 'AND' 付近に不適切な構文があります。` で落ちる。

---

## 1. Step 1：事象整理・仮説4区分とソース指名（プロンプト S3-1）

### あなたがやること
1. Web版 Microsoft 365 Copilot Chat（**Think Deeper** ON）で**新しいチャット**を開きます。
2. 練習キット内の **`00_ソース解析レポート.md`**、**`s3_bug_report.txt`**、**`db_and_messages_excerpt.txt`** を添付し（実務ではエラー画面の `Win + Shift + S` → `Ctrl + V` 直貼りも追加）、下の **プロンプト S3-1**（[第6章](../docs/06_targeted-bug-investigation.md) と一言一句同一）を送信します。

### コピペするプロンプト（プロンプト S3-1）
~~~text
発生している不具合の原因調査を行います。
添付した『00_ソース解析レポート.md』、事象・再現手順メモ、エラー画面キャプチャを読み込み、以下の2点を出力してください。

1. 現時点で想定される原因仮説の切り分け（①画面UI・JS・XAMLバインディング層 / ②業務ロジック・状態引き継ぎ層 / ③共通基盤・DB・文字コード層 / ④マスタデータ・環境設定・古い資材などの非コード要因）
2. 原因を特定するために全文を読み込むべきソースコードのファイルパス一覧（対象画面一式に加え、継承元の BaseController / BaseViewModel、共通DB基盤 DbManager / DbExecutor、画面固有 .js / Converter / .resx も含め、優先度順で最大5〜8ファイル程度）

※ASP.NET MVCの場合は「Controller + ViewModel + .cshtml + 画面固有.js」、WPFの場合は「.xaml + .xaml.cs（省略禁止） + ViewModel + 関連Converter」をセットで候補に含めてください。
※この時点では推測で原因や修正コードを断定せず、指名ファイルごとの確認観点のみを出してください。
~~~

### Copilot（Think Deeper）からの回答例

> **1. 現時点で想定される原因仮説の切り分け（4区分）**
> - **① 画面UI・JS層**：`Views/Shipment/Entry.cshtml` のフォーム内に `RowVersion` の `HiddenFor` が欠落しており、POST再描画・再送信時に `null` になっている可能性。
> - **② 業務ロジック・状態引き継ぎ層**：`Controllers/ShipmentController.cs` の `[HttpPost] Entry` で業務エラー時の `return View(model)` パスだけ `ViewBag.WarehouseList` / `ShipTypeList` を再設定し忘れている可能性。
> - **③ 共通基盤・DB・文字コード層**：`Dao/ShipmentDao.cs` の `SearchShipments` 内で `StringBuilder` による動的SQL連結（`WHERE 1=1`＋`AND ...`）のスペース欠落バグがある可能性。また `BaseController` の認証・`DbManager` 挙動も要確認。
> - **④ マスタデータ・環境設定・古い資材などの非コード要因**：`Web.config` の接続先DB環境差異や、排他失敗に見える実態が実際に他端末更新（テストデータ競合）である可能性を念のため切り分ける。
>
> **2. 原因特定のため全文を読み込むべきソースコード一覧（優先度順・7ファイル）**
> 1. `Controllers/ShipmentController.cs`（`[HttpPost] Entry` のエラー再描画パス、`Search` アクション）
> 2. `Views/Shipment/Entry.cshtml`（`ViewBag.WarehouseList` 参照、`HiddenFor(m => m.RowVersion)` の有無）
> 3. `Models/ShipmentEntryViewModel.cs`（`RowVersion` プロパティ定義）
> 4. `Logics/ShipmentLogic.cs`（`ValidateAndRegister` の戻り値失敗分岐、`UpdateShipment` 呼び出し）
> 5. `Dao/ShipmentDao.cs`（`SearchShipments` の `StringBuilder` SQL組み立て、`UpdateShipment` の `RowVersion` 条件）
> 6. `Common/BaseController.cs`（`DbManager`・`CurrentUser`・共通処理確認）
> 7. `Web.config`（接続先・`<appSettings>` 環境設定差異の確認）

---

## 2. Step 1.5：指名7ファイルの UTF-8 変換と Fat Controller スライス解説

Copilot が指名した7ファイルを [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で行番号付き・BOMなしUTF-8 の `nominated_sources_utf8.txt` に変換します。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web'
$nominated = @'
Controllers/ShipmentController.cs
Models/ShipmentEntryViewModel.cs
Views/Shipment/Entry.cshtml
Logics/ShipmentLogic.cs
Dao/ShipmentDao.cs
Common/BaseController.cs
Web.config
'@
.\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のPJのソリューション／プロジェクトルート**（例：`"C:\Work\MyOrderSystem"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **S3-1 で Copilot が返した指名リストを `Ctrl + C` でそのままコピー**して `-UseClipboard` で渡すのが最速です（`Web.config` のパスワード等は既定 `-MaskSecrets $true` で自動マスクされます）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**：`$nominated | Set-Clipboard` 後に `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\MyOrderSystem" -UseClipboard` を実行してください。

**実際の実行ログ（実測結果）：**
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Controllers/ShipmentController.cs | 元コード: Shift-JIS (CP932) | 行数: 74 | 3.2 KB
  [02] Models/ShipmentEntryViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 25 | 1.0 KB
  [03] Views/Shipment/Entry.cshtml | 元コード: UTF-8 (No BOM) | 行数: 29 | 1.6 KB
  [04] Logics/ShipmentLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 98 | 4.4 KB
  [05] Dao/ShipmentDao.cs | 元コード: Shift-JIS (CP932) | 行数: 86 | 4.4 KB
  [06] Common/BaseController.cs | 元コード: UTF-8 (No BOM) | 行数: 49 | 2.1 KB
  [07] Web.config | 元コード: UTF-8 (No BOM) | 行数: 10 | 0.6 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 18.2 KB (18,670 bytes)
```

> [!TIP]
> **実戦での Fat Controller 対策（`:start-end` 行範囲スライス）**
> 今回の練習キットの `ShipmentController.cs` は 74行ですが、実務のレガシー案件には 2,000〜3,000行を超える Fat Controller がよくあります。100KB超で内部RAGチャンク落ちが起きそうなときは、パス末尾に `:開始行-終了行` を付けて必要なアクション周辺だけを安全に切り出せます。
> ```powershell
> # 例：ShipmentController.cs の 31〜52行目（[HttpPost] Entry）だけを切り出す場合（実測 1.5 KB / 1,577 bytes）
> .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -Paths 'Controllers/ShipmentController.cs:31-52'
> ```
> （出力ヘッダは `==== FILE: Controllers/ShipmentController.cs [L31-L52] (Encoding: Shift-JIS (CP932), Lines: 22/74) ====` となり、元の行番号 `L31:`〜`L52:` がそのまま維持されます！）

<details>
<summary>👀 <code>Web.config</code> 自動マスク＆バグ箇所の <code>nominated_sources_utf8.txt</code> 実測抜粋</summary>

`Web.config` に含まれていたダミーパスワードとシークレットが自動で `***MASKED***` に変換され、安全に Copilot へ添付できる状態になっています。

```text
==== FILE: Controllers/ShipmentController.cs (Encoding: Shift-JIS (CP932), Lines: 74) ====
L47:             if (!result.IsSuccess)
L48:             {
L49:                 ModelState.AddModelError(string.Empty, result.ErrorMessage);
L50:                 // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
L51:                 return View(model);
L52:             }

==== FILE: Views/Shipment/Entry.cshtml (Encoding: UTF-8 (No BOM), Lines: 29) ====
L8:     @Html.HiddenFor(m => m.OrderId)
L9:     @Html.HiddenFor(m => m.ShipmentId)
L10:     @* 【バグ箇所】m.RowVersion の HiddenFor が欠落しており POST 再送信時に null になる *@

==== FILE: Dao/ShipmentDao.cs (Encoding: Shift-JIS (CP932), Lines: 86) ====
L45:             sql.Append("SELECT SHIPMENT_ID, ORDER_ID, WAREHOUSE_CD, SHIP_TYPE, SHIP_QTY, SHIP_STATUS, SHIP_DATE FROM T_SHIPMENT WHERE 1=1");
L46:             if (!string.IsNullOrEmpty(warehouseCode))
L47:             {
L48:                 // 【バグ箇所】AND の前のスペースが欠落しており "1=1AND" でSQL構文エラーになる
L49:                 sql.Append("AND WAREHOUSE_CD = @WarehouseCd");
L50:                 parameters.Add(_db.CreateParameter("@WarehouseCd", warehouseCode));
L51:             }
L74:             if (rowVersion == null || rowVersion.Length == 0)
L75:             {
L76:                 return 0;
L77:             }

==== FILE: Web.config (Encoding: UTF-8 (No BOM), Lines: 10, Secrets: Masked) ====
L4:     <add name="OrderFlowDb" connectionString="Data Source=db-stg01;Initial Catalog=OrderFlowDB;User Id=orderflow_stg;Password=***MASKED***;" providerName="System.Data.SqlClient" />
L7:     <add key="DailyCutoffHour" value="15" />
L8:     <add key="ExternalApiSecret" value="***MASKED***" />
```

</details>

---

## 3. Step 2：行単位実行トレースで根本原因を特定（プロンプト S3-2）

Step 1 と**同じチャット**に `nominated_sources_utf8.txt`（18.2 KB）を添付し、下の **プロンプト S3-2**（[第6章](../docs/06_targeted-bug-investigation.md) と一言一句同一）を送信します。

### コピペするプロンプト（プロンプト S3-2）
~~~text
指名されたソースファイルを添付しました。
再現手順・エラー画面の状態とソースコードの実行経路を行単位でトレースし、以下の3点を出力してください。

1. 根本原因の判定（①ソースコードの不具合 / ②前提マスタデータ・環境設定・資材差異 / ③設計仕様自体の未定義・矛盾）
2. 原因箇所の実行トレースと根拠（該当ファイル名、行番号 Lxx、変数の値・状態遷移、なぜ特定操作で不具合が起きるかのメカニズム）
3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無

※ストアドプロシージャ（.sql）や呼び出し元クラスなど追加で読むべきファイルがあれば、推測で補完せずファイルパスを追加指名してください。
~~~

### Copilot（Think Deeper）からの行単位トレース結果

> **1. 根本原因の判定**
> - 事象①・事象②ともに **① ソースコードの不具合**（`Web.config` の環境設定差異など非コード要因ではない）。
>
> **2. 原因箇所の実行トレースと根拠**
> - **事象①-1（業務エラー再描画時の500クラッシュ）**：
>   1. 入力値 `9999` は `ShipmentEntryViewModel.cs` **L20**（`^\d+$`）の形式チェックを通過し、`ShipmentController.cs` **L37**（`!ModelState.IsValid`）は `false` となる。
>   2. **L46** で `logic.ValidateAndRegister(...)` が引当超過（`ShipmentLogic.cs` **L79-L82**）により `IsSuccess = false`（`MSG_E012`）を返す。
>   3. `ShipmentController.cs` **L47-L52** の `!result.IsSuccess` 分岐で `ModelState.AddModelError` 後に **L51** `return View(model);` を直接実行しているが、**L39-L41** にある `ViewBag.WarehouseList` / `ViewBag.ShipTypeList` の再設定が抜けている。
>   4. 結果として `Views/Shipment/Entry.cshtml` **L17** の `@Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, ...)` 描画時に `ViewBag.WarehouseList` が `null` となり `InvalidOperationException` が発生する。
> - **事象①-2（再送信時の `RowVersion` 消失）**：
>   1. `[HttpGet] Entry`（`ShipmentController.cs` **L26-L29**）では `model.RowVersion` に値が入るが、`Views/Shipment/Entry.cshtml` **L8-L9** には `OrderId` と `ShipmentId` の `HiddenFor` しかなく **`@Html.HiddenFor(m => m.RowVersion)` が欠落** している。
>   2. そのため POST 時（修正後の再送信時含む）に `model.RowVersion` が `null` となり、`ShipmentLogic.cs` **L86** → `ShipmentDao.cs` **L74-L77**（`if (rowVersion == null || rowVersion.Length == 0) return 0;`）で `0` 行返却となり、`ShipmentLogic.cs` **L89**「他端末で更新されたため保存できません。」が必ず発火する。
> - **事象②（倉庫指定時のみ SQL構文エラー）**：
>   1. `ShipmentController.cs` **L59-L63** → `ShipmentLogic.cs` **L49-L52** → `ShipmentDao.cs` **L41-L58**（`SearchShipments`）を実行。
>   2. **L45** の末尾が `... WHERE 1=1`（末尾スペースなし）で終わっており、条件空ならそのまま有効なSQLになる。
>   3. 倉庫コード指定時のみ **L46-L51** に入り、**L49** が `sql.Append("AND WAREHOUSE_CD = @WarehouseCd");`（先頭スペース欠落）を連結するため、生成SQLが **`... WHERE 1=1AND WAREHOUSE_CD = @WarehouseCd`** となり `SqlException` が発生する。
>
> **3. 同一ファイル内・共通部品における類似バグ・波及箇所**
> - `ShipmentDao.cs` **L54**（`shipStatus` 指定時）は `" AND SHIP_STATUS = @ShipStatus"` と先頭スペースが入っており正常。ただし先頭スペース漏れを防ぐため `AppendLine` または常に先頭スペースを統一する方が安全。
> - `ShipmentController.cs` 内で `return View(model)` を返している全分岐（ModelState異常・業務エラー）を共通ヘルパー化すべき。

---

## 4. Step 3：既存作法厳守の最小差分修正（プロンプト S3-3）

原因箇所を手元のIDEで10秒だけ目視確認したら、**同じチャット**で下の **プロンプト S3-3**（[第6章](../docs/06_targeted-bug-investigation.md) 準拠）を送信します。この制約プロンプトがないと、AIが現場で使えないお節介リファクタリング案を出してしまうため、**【既存アーキテクチャ厳守ルール】は省略せずそのまま貼り付けます**。

### コピペするプロンプト（プロンプト S3-3）
~~~text
特定されたソース不具合について、以下の【既存アーキテクチャ厳守ルール】に従って最小差分の修正案を作成してください。

【既存アーキテクチャ厳守ルール（絶対遵守）】
1. 現行ターゲットフレームワーク（C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5）でそのままコンパイル可能な構文のみを使用すること（勝手に最新C#構文や全面的な async/await 化を持ち込まない）。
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

### なぜルールが必要か？（❌ NG お節介リファクタリング vs ✅ OK 最小差分）

#### ❌ 制約なしで頼んだ場合に起きる「お節介リファクタリング事故」
```csharp
// ❌ DIコンテナも EF Core もない OrderFlow.Web に勝手に導入してコンパイル不能になる例
public class ShipmentController : BaseController
{
    private readonly IShipmentService _shipmentService; // ← 存在しないIF＋DI強制
    public ShipmentController(IShipmentService shipmentService) { ... }

    [HttpPost]
    public async Task<ActionResult> Entry(ShipmentEntryViewModel model) // ← 勝手にasync化
    {
        // BaseControllerの同期 DbManager と不整合を起こし、レビュー即差し戻し！
    }
}
```

#### ✅ S3-3 適用後の「既存作法厳守・最小差分修正」出力例

**1. 修正方針サマリ**
- `BaseController` + `DbManager` の同期呼び出し・`new ShipmentLogic(Db)` 作法を100%維持し、変更を最小限の3ファイル・数行に限定する。

**2. ファイル別修正コード差分**

**① `Controllers/ShipmentController.cs`（L14-L52 付近）**
```csharp
// 【変更前】L47-L52
if (!result.IsSuccess)
{
    ModelState.AddModelError(string.Empty, result.ErrorMessage);
    // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
    return View(model);
}

// 【変更後】private ヘルパー SetDropdownViewBags(ShipmentLogic logic) を追加し、GET / ModelStateエラー / 業務エラーの3箇所で共通呼び出し
if (!result.IsSuccess)
{
    ModelState.AddModelError(string.Empty, result.ErrorMessage);
    SetDropdownViewBags(logic);
    return View(model);
}

// クラス末尾に追加
private void SetDropdownViewBags(ShipmentLogic logic)
{
    ViewBag.WarehouseList = logic.GetActiveWarehouseSelectList();
    ViewBag.ShipTypeList = logic.GetShipTypeSelectList();
}
```

**② `Views/Shipment/Entry.cshtml`（L8-L10 付近）**
```html
<!-- 【変更前】 -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)

<!-- 【変更後】1行追加のみ -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)
@Html.HiddenFor(m => m.RowVersion)
```

**③ `Dao/ShipmentDao.cs`（L45-L51 付近）**
```csharp
// 【変更前】L49
if (!string.IsNullOrEmpty(warehouseCode))
{
    // 【バグ箇所】AND の前のスペースが欠落しており "1=1AND" でSQL構文エラーになる
    sql.Append("AND WAREHOUSE_CD = @WarehouseCd");
    parameters.Add(_db.CreateParameter("@WarehouseCd", warehouseCode));
}

// 【変更後】先頭スペースを付与（最小1文字修正）
if (!string.IsNullOrEmpty(warehouseCode))
{
    sql.Append(" AND WAREHOUSE_CD = @WarehouseCd");
    parameters.Add(_db.CreateParameter("@WarehouseCd", warehouseCode));
}
```

**3. デグレ防止・横展開影響チェックリスト**
- **ASP.NET MVC 再描画・Hidden 保持**：
  - `ShipmentController` の `[HttpGet] Entry`・`!ModelState.IsValid`・`!result.IsSuccess` の全ルートで `ViewBag.WarehouseList` と `ViewBag.ShipTypeList` が設定されているか確認する。
  - 新規登録時（`ShipmentId == null`）に `RowVersion` が `null` でも `InsertShipment` ルートを通ること、既存更新時（`ShipmentId != null`）にエラー再描画を挟んでから正常値で再送信して `UpdateShipment` が成功することをセットで確認する。
- **DAO 共通メソッド修正の横展開点検**：
  - `00_ソース解析レポート.md` または PowerShell の `Select-String` で `SearchShipments` の呼び出し元画面・バッチが他にないか確認する。
  - 検索条件の組み合わせ4パターン（条件なし／倉庫のみ／ステータスのみ／倉庫＋ステータス併用）をすべて再テストし、他の `Dao/*.cs` にも `sql.Append("AND ..."` の先頭スペース欠落が潜んでいないか横展開検索する。

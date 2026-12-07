# 実践サンプル（ASP.NET MVC）：`OrderFlow.Web` におけるソース解析＆単体テスト4点突合

本ドキュメントは、制約環境（VDI・拡張機能不可・Web版 Microsoft 365 Copilot Chat［Think Deeper モード］＋ Windows PowerShell 5.1 のみ利用可）において、架空の社内基幹システム **`OrderFlow.Web`（受発注・出荷指示管理システム：ASP.NET MVC 5 / .NET Framework 4.8）** を題材に、[第5章（シナリオ2）：単体テスト4点突合ワークフロー](../docs/05_unit-test-4way-verification.md) を最初から最後まで実行した実践サンプルである。

> [!TIP]
> ### 🔰 AI駆動開発がはじめての方へ（このサンプルの位置づけ）
> 本ファイルは、実際のSI現場で遭遇する複数の罠（Shift-JIS混在・二重バリデーション・`ViewBag` 再設定漏れ・独自DB基盤など）を詰め込んだ **「実戦フルスペック版（中上級編）」** です。
>
> **「まずは全体の流れをやさしく掴みたい・いきなりこのボリュームは少し身構えてしまう…」** という方は、先に以下の2つから読むのがおすすめです（合計15分ほどで全体像がスッキリ掴めます）。
> - 📖 **[第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md)**（専門用語なしで仕組みと安全性をやさしく解説）
> - 🧪 **[【超入門ハンズオン】たった3ファイル・3ケースで体験するはじめてのAI突合](00_onboarding_hands_on_sample.md)**（手元で安全に試せる10分お試し練習キット付き）
>
> **この実戦サンプルの気楽な読み方（3つのコツ）**
> 1. **コード全文を暗記・精読しなくてOK**：これは「人間が全部のコードを読むため」ではなく、**「AIが指差した行番号だけ裏取りすればいい」** ことを体感するための見本です。
> 2. **6ケース全部を一度に理解しなくてOK**：ご自身の現場で今困っている状況に近い判定区分（①〜⑤）の行だけ拾い読みしてください。
> 3. **使うプロンプト自体は超入門編とまったく同じ4つだけ**：画面が複雑になっても、人間がコピペする手順は **プロンプト0〜3** の4つから増えません。

**関連ドキュメント・ツール**
- 全体コンセプトと目次：[README（プレイブック概要）](../README.md)
- 超入門ガイド・練習キット：[第0章：超入門ガイド](../docs/00_onboarding-for-beginners.md) / [超入門ハンズオン（3ファイル・3ケース）](00_onboarding_hands_on_sample.md)
- 前処理と100〜150KB制限のルール：[第2章：投入データの前処理とトークン最適化](../docs/02_context-optimization.md)
- ASP.NET MVC 固有の罠と指名定石：[第3章：C# アーキテクチャ別プレイブック](../docs/03_csharp-architecture-playbook.md)
- 4点突合の必須ベースラインと全プロンプト：[第5章：単体テスト4点突合](../docs/05_unit-test-4way-verification.md) / [コピペ用チートシート](../CHEATSHEET.md)
- 既存作法を壊さない修正差分生成：[第6章：ファイル指名型の原因調査と最小修正](../docs/06_targeted-bug-investigation.md)
- WPF ハイブリッド構成の実践サンプル（実戦フルスペック版）：[実践サンプル（WPF）：`WarehouseClient.Wpf`](sample_wpf_analysis_and_4way.md)

---

## 1. シナリオ前提と登場ファイル構成

### 1-1. 現場の環境設定（SIer レガシーC#現場の典型プロファイル）
- **対象システム**：社内基幹「受発注・出荷指示管理システム」（ソリューション `OrderFlow.sln` / Webプロジェクト `OrderFlow.Web`）
- **技術スタック**：C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5 + jQuery 3.x + SQL Server
- **現場固有の作法・制約**：
  - DIコンテナは未導入。Controller から `new ShipmentLogic(Db)` で生成し、DB接続は全画面共通の `BaseController` が管理する社内独自 ADO.NET ラッパー `DbManager` を利用する。
  - 画面入力チェックが **ViewModel（DataAnnotations）** と **画面固有 JavaScript（`shipment-entry.js`）** に二重実装されている。
  - 初期構築時のソース（`Controllers/`, `Logics/`, `Dao/`）は **Shift-JIS（CP932）** で保存されており、後から追加した画面ファイルやリソースの一部が UTF-8（BOMあり/なし）で混在している。
  - 社内イントラネット専用で、認証・ロール認可（`Session["LoginUser"]`）は `BaseController` 側で強制済み。
- **検証対象機能**：**出荷指示登録画面（`ShipmentController`）** に関する単体テスト仕様書（全980行のうち、NG・未確認だった **6ケース**）

### 1-2. 検証に登場する主要ファイル（`OrderFlow.Web/` 配下）

| ファイルパス | 役割 | 今回の検証で重要になるポイント |
| :--- | :--- | :--- |
| `Common/BaseController.cs` | 共通基底Controller | `Session["LoginUser"]` 認可、`DbManager` 生成、例外ログ、ロール判定ヘルパー |
| `Common/DbManager.cs` | 社内独自DBラッパー | `BeginTransaction` / `Commit` / `Rollback` / `ExecuteDataTable` |
| `Controllers/OrderController.cs` | 受注系 Fat Controller（参考） | 共通 `ShipmentLogic` / `DbManager` の影響確認対象 |
| `Controllers/ShipmentController.cs` | 出荷指示登録Controller | `[HttpGet] Entry` / `[HttpPost] Entry` / `!ModelState.IsValid` 再描画処理 |
| `Models/ShipmentEntryViewModel.cs` | 画面入力ViewModel | DataAnnotations 属性（`[Required]`, `[RegularExpression]` 等）、`RowVersion` |
| `Views/Shipment/Entry.cshtml` | Razor 画面ビュー | `Html.BeginForm`、`Html.DropDownListFor`、`Html.HiddenFor`、JS参照 |
| `Scripts/app/shipment-entry.js` | 画面固有JavaScript | クライアント側入力検証関数、`$.ajax` 在庫照会（`/Shipment/GetStockSummary`） |
| `Logics/ShipmentLogic.cs` | 出荷引当・登録ロジック | 倉庫マスタ存在確認（`MSG_E004`）、引当残数チェック（`MSG_E012`）、数量パース |
| `Dao/ShipmentDao.cs` | DBアクセス層 | `StringBuilder` パラメータ化SQL、`usp_GetAvailableStock` 呼び出し |
| `Resources/Messages.resx` | メッセージ定義リソース | `MSG_E001`, `MSG_E004`, `MSG_E012`, `MSG_W003`, `MSG_I001` |

---

## 2. Step 0 実例：`raw_index.txt` 抽出と『`00_ソース解析レポート.md`』生成

> 💡 **このステップでやっていること（ひとこと要約）**：プロジェクト初回に1回だけ、PowerShellで「どのファイルに何の画面・処理があるか」の軽量な目次（`raw_index.txt`）を作り、AIに案内地図（`00_ソース解析レポート.md`）へまとめてもらいます。
> これを作っておくことで、以降の調査でソース全文を丸投げせずに済みます。

プロジェクト初回に 1回だけ、ローカルのソリューションフォルダに対して [`Extract-CSharpSourceIndex.ps1`](../scripts/Extract-CSharpSourceIndex.ps1) を実行し、全体の構造地図（Repo Map の素）を作成する。

### 2-1. PowerShell 5.1 実行コマンドと実行ログ
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-CSharpSourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"
```
```text
=== C# ソース構造インデックス抽出完了 ===
  走査ルート       : C:\Work\OrderFlow
  対象ファイル数   : 48 件（除外ファイル: 312 件）
  拡張子別内訳     : .config: 1, .cs: 28, .cshtml: 10, .js: 6, .resx: 2, .sql: 1
  文字コード内訳   : Shift-JIS (CP932): 19, UTF-8 (BOM): 21, UTF-8 (No BOM): 8
  出力ファイル     : C:\Users\dev01\Desktop\raw_index.txt (UTF-8 BOMなし)
  出力サイズ       : 42.6 KB (43,622 bytes)
```
> ※ 120KB 未満（42.6 KB）のため分割不要でそのまま Web版 M365 Copilot Chat（Think Deeper）へ添付できる。また `jquery*.min.js` や `*.Designer.cs`、`bin/`、`obj/` などのノイズ 312 件は自動除外されている。

### 2-2. 生成された `raw_index.txt` の抜粋
```text
# C# Solution Source Structure Index (raw_index.txt)
# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md
# Scan Date       : 2026-12-07 10:15:22
# Solution Root   : C:\Work\OrderFlow
# Scanned Files   : 48 files (Excluded auto-gen/library files: 312)
# By Extension    : .config: 1, .cs: 28, .cshtml: 10, .js: 6, .resx: 2, .sql: 1
# By Encoding     : Shift-JIS (CP932): 19, UTF-8 (BOM): 21, UTF-8 (No BOM): 8
# Total Size      : 42.6 KB (43,622 bytes, UTF-8 without BOM)

## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)
- OrderFlow.Web/Common/BaseController.cs
- OrderFlow.Web/Common/DbManager.cs
- OrderFlow.Web/Resources/Messages.resx
- OrderFlow.Web/Web.config

## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)

### [CS] OrderFlow.Web/Common/BaseController.cs (Encoding: Shift-JIS (CP932), Lines: 95)
L1: // 社内共通基盤：基底コントローラ（認証・DBトランザクション管理）
L10: namespace OrderFlow.Web.Common
L12: public abstract class BaseController : Controller
L14: protected DbManager Db { get; private set; }
L16: protected LoginUserInfo CurrentUser => Session["LoginUser"] as LoginUserInfo;
L25: protected override void OnActionExecuting(ActionExecutingContext filterContext)
L48: protected bool IsAdminUser()

### [CS] OrderFlow.Web/Controllers/OrderController.cs (Encoding: Shift-JIS (CP932), Lines: 2450)
L1: // 受注検索・受注登録コントローラ（レガシーFat Controller）
L12: namespace OrderFlow.Web.Controllers
L14: [Authorize]
L15: public class OrderController : BaseController
L24: [HttpGet]
L25: public ActionResult Search(OrderSearchCondition cond)
L180: [HttpPost]
L181: [ValidateAntiForgeryToken]
L182: public ActionResult Edit(OrderEditViewModel model)
L215: var logic = new OrderLogic(Db);
... (他 112 件の抽出行を省略 - MaxMatchesPerFile=120)

### [CS] OrderFlow.Web/Controllers/ShipmentController.cs (Encoding: Shift-JIS (CP932), Lines: 138)
L1: // 出荷指示登録・照会コントローラ
L10: namespace OrderFlow.Web.Controllers
L12: [Authorize]
L13: public class ShipmentController : BaseController
L19: [HttpGet]
L20: public ActionResult Entry(long orderId, long? shipmentId = null)
L31: ViewBag.WarehouseList = logic.GetActiveWarehouseSelectList();
L55: [HttpPost]
L56: [ValidateAntiForgeryToken]
L57: public ActionResult Entry(ShipmentEntryViewModel model)
L63: var logic = new ShipmentLogic(Db);
L124: [HttpPost]
L125: public JsonResult GetStockSummary(string warehouseCode, long orderId)

### [CS] OrderFlow.Web/Models/ShipmentEntryViewModel.cs (Encoding: UTF-8 (BOM), Lines: 52)
L8: namespace OrderFlow.Web.Models
L10: public class ShipmentEntryViewModel
L12: public long OrderId { get; set; }
L14: public long? ShipmentId { get; set; }
L17: [Display(Name = "受注番号")]
L18: public string OrderNo { get; set; }
L21: [Required(ErrorMessage = "出荷倉庫を選択してください。")]
L22: public string WarehouseCode { get; set; }
L25: [Required]
L26: public string ShipType { get; set; }
L35: [Required(ErrorMessage = "出荷数量は必須です。")]
L36: [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
L37: public string ShipQtyInput { get; set; }
L48: public byte[] RowVersion { get; set; }

### [CSHTML] OrderFlow.Web/Views/Shipment/Entry.cshtml (Encoding: UTF-8 (BOM), Lines: 96)
L1: @model OrderFlow.Web.Models.ShipmentEntryViewModel
L2: @{ ViewBag.Title = "出荷指示登録"; }
L18: @using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
L21: @Html.HiddenFor(m => m.OrderId)
L22: @Html.HiddenFor(m => m.ShipmentId)
L30: @Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, "-- 選択 --", new { @class = "form-control" })
L38: @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })
L46: @Html.TextBoxFor(m => m.ShipQtyInput, new { @class = "form-control", id = "txtShipQty" })
L88: <script src="@Url.Content("~/Scripts/app/shipment-entry.js")"></script>

### [JS] OrderFlow.Web/Scripts/app/shipment-entry.js (Encoding: UTF-8 (No BOM), Lines: 62)
L1: // 出荷指示登録画面 固有スクリプト
L14: function validateShipmentForm() {
L24: if (!/^\d+$/.test(qtyText)) {
L40: function loadStockSummary() {
L45: $.ajax({ url: "/Shipment/GetStockSummary", type: "POST", ... });

### [CS] OrderFlow.Web/Logics/ShipmentLogic.cs (Encoding: Shift-JIS (CP932), Lines: 112)
L10: namespace OrderFlow.Web.Logics
L12: public class ShipmentLogic
L16: public ShipmentLogic(DbManager db) { _dao = new ShipmentDao(db); }
L34: public ValidationResultInfo ValidateAndRegister(ShipmentEntryViewModel model, bool isAdmin)
L48: if (!_dao.ExistsActiveWarehouse(model.WarehouseCode))
L58: if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
L74: if (currentStatus == "02" && !isAdmin)

### [CS] OrderFlow.Web/Dao/ShipmentDao.cs (Encoding: Shift-JIS (CP932), Lines: 128)
L12: public class ShipmentDao
L22: public bool ExistsActiveWarehouse(string warehouseCode)
L44: public DataRow FindShipmentById(long shipmentId)
L68: public decimal GetAvailableStockByProc(string warehouseCode, long orderId) // usp_GetAvailableStock
L95: public int UpdateShipment(long shipmentId, decimal shipQty, byte[] rowVersion, string updateUser)

### [RESX] OrderFlow.Web/Resources/Messages.resx (Encoding: UTF-8 (BOM), Lines: 64)
L18: [ResxData] name="MSG_E001" value="{0}は必須入力です。"
L21: [ResxData] name="MSG_E004" value="指定された倉庫コードはマスタに登録されていません。"
L24: [ResxData] name="MSG_E012" value="引当可能数を超過しています。"
L27: [ResxData] name="MSG_W003" value="当日出荷締切時刻を過ぎています。"
L30: [ResxData] name="MSG_I001" value="出荷指示を登録しました。"

### [CONFIG] OrderFlow.Web/Web.config (Encoding: UTF-8 (BOM), Lines: 45)
L12: [connectionStrings] name="OrderFlowDb" connectionString="Data Source=db-stg01;Initial Catalog=OrderFlowDB;User Id=***MASKED***;Password=***MASKED***"
L18: [appSettings] key="DailyCutoffHour" value="15"
```

### 2-3. 【共通初回】プロンプト0 の実行結果（`00_ソース解析レポート.md` 完成サンプル）
`raw_index.txt` を Web版 M365 Copilot Chat（Think Deeper）に添付して [プロンプト0](../docs/05_unit-test-4way-verification.md) を実行し、返却されたMarkdownをローカルへ `00_ソース解析レポート.md` として保存する。

```markdown
# 00_ソース解析レポート（OrderFlow.Web）

## 1. アーキテクチャ概要
- **画面層（ASP.NET MVC 5 + jQuery）**：
  - `Controllers/*Controller.cs` はすべて `Common/BaseController` を継承。DIコンテナは未使用で、各アクション内で `new XxxLogic(Db)` を生成する構成。
  - `Models/*ViewModel.cs` の DataAnnotations と、`Scripts/app/*.js` の画面固有JavaScriptの双方で入力検証を実施。
  - ドロップダウン選択肢等に `ViewBag`（例：`ViewBag.WarehouseList`）を使用。
- **業務ロジック層**：
  - `Logics/*Logic.cs` に業務ルール・検証を集約し、コンストラクタで `DbManager` を受け取り `new XxxDao(db)` を生成。
- **DBアクセス層・共通基盤・定数**：
  - `Common/DbManager.cs`（独自ADO.NETラッパー）と `Dao/*Dao.cs`（`StringBuilder` 動的SQL・ストアド `usp_GetAvailableStock`・`DataTable`/`DataRow` 返却）。
  - メッセージ定義は `Resources/Messages.resx`、締切時刻等の設定は `Web.config`（`DailyCutoffHour`）に保持。
  - 一部レガシー `.cs` は Shift-JIS（CP932）で保存されているため、実ファイル添付時は `Convert-SourceToUtf8Text.ps1` による UTF-8 変換が必須。

## 2. 画面・機能別のファイルマッピング表
| 機能 / 画面名 | メインファイルパス | 役割・主要アクション/関数 | 主な関連クラス・リソース |
| :--- | :--- | :--- | :--- |
| **受注検索・登録** | `OrderFlow.Web/Controllers/OrderController.cs`<br>`OrderFlow.Web/Views/Order/...` | `Search`（GET）、`Edit`（POST）※約2,450行のFat Controller | `OrderLogic`, `BaseController`, `DbManager` |
| **出荷指示登録** | `OrderFlow.Web/Controllers/ShipmentController.cs`<br>`OrderFlow.Web/Models/ShipmentEntryViewModel.cs`<br>`OrderFlow.Web/Views/Shipment/Entry.cshtml`<br>`OrderFlow.Web/Scripts/app/shipment-entry.js` | `Entry`（GET/POST：出荷指示登録・更新）<br>`GetStockSummary`（Ajax在庫照会）<br>`validateShipmentForm()` / `loadStockSummary()` | `ShipmentLogic`, `ShipmentDao`, `BaseController`, `DbManager`, `Messages.resx`, `usp_GetAvailableStock.sql` |

## 3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
- **共通基盤・DB接続**：`OrderFlow.Web/Common/BaseController.cs`, `OrderFlow.Web/Common/DbManager.cs`, `OrderFlow.Web/Web.config`
- **メッセージ定義**：`OrderFlow.Web/Resources/Messages.resx`（`MSG_E001`, `MSG_E004`, `MSG_E012`, `MSG_W003`, `MSG_I001`）
- **ストアド定義**：`OrderFlow.Web/Sql/usp_GetAvailableStock.sql`
```

---

## 3. Step 1 実例：前処理済みデータの投入とプロンプト1出力

> 💡 **このステップでやっていること（ひとこと要約）**：いきなりソースコードを渡す前に、小さく切り出した設計書・Q&A・NGテスト6件と「案内地図」だけをAIに見せ、「今回の中身を調べるならどのファイルを読むべき？」と **5〜8ファイルだけ指名** させます。
> 指名されたファイルだけをPowerShellで文字化けしないUTF-8 `.txt` にまとめることで、AIの読み落としを防ぎます。

### 3-1. 第2章ルールに沿って前処理した4つの投入資料（合計 約28KB）

| 資料 | 前処理内容 | 抜粋サンプル（Copilotへ添付する実体） |
| :--- | :--- | :--- |
| **画面設計書PDF** | 全20画面入り巨大Excelから「出荷指示登録」シートのみ選択→「すべての列を1ページに印刷」でPDF出力 | `画面設計書_出荷指示登録_第2版.pdf`（項番5：出荷区分はドロップダウン `01:通常`, `02:急送`／項番8：出荷数量は小数2桁まで入力可／項番12：出荷確定後変更不可［※取消線あり旧記述含む］） |
| **Q&A合意抜粋** | Q&A表Excelから「対象機能＝出荷指示」かつ「有効合意（取消線・却下除く）」をTSV抜粋し末尾へチャット合意を追記 | `Q&A合意抜粋.txt`（下記参照） |
| **DB・メッセージ定義** | 参照テーブルと `.resx` の対象キーのみ抜粋 | `DB_メッセージ定義抜粋.txt`（下記参照） |
| **単体テスト仕様書** | 980行のExcelから NG・未確認の **6件のみ** を可視セルコピー（`Alt+;`→`Ctrl+C`）＋PowerShellでBOMなしUTF-8化 | `ut_target_cases.txt`（下記参照） |

**`Q&A合意抜粋.txt`（抜粋例）：**
```text
[正本: 仕様確認Q&A管理表_v2.4.xlsx / 対象フィルタ: 機能=出荷指示, ステータス=合意済]
No	起票日	質問概要	合意結論	設計書反映状態
Q&A-21	2026-11-18	出荷数量の小数入力について	バラ/重量品の出荷があるため、小数第2位まで（0.01〜99999999.99）入力可とする。	第2版反映済
Q&A-23	2026-11-28	出荷確定（ステータス02）後の数量変更可否	一般ユーザは変更不可。ただし管理者ロール（ROLE_ADMIN）に限り出荷当日中であれば変更可とする。	未反映（次版反映予定）
```

**`DB_メッセージ定義抜粋.txt`（抜粋例）：**
```text
[テーブル定義抜粋]
T_SHIPMENT: SHIPMENT_ID(BIGINT PK), ORDER_ID(BIGINT), WAREHOUSE_CD(VARCHAR(4)), SHIP_TYPE(CHAR(2)), SHIP_QTY(DECIMAL(10,2)), SHIP_STATUS(CHAR(2) 01:未出荷/02:出荷確定), ROW_VERSION(TIMESTAMP)
M_WAREHOUSE: WAREHOUSE_CD(VARCHAR(4) PK), WAREHOUSE_NAME(NVARCHAR(50)), ACTIVE_FLG(CHAR(1))
M_CODE: CODE_GROUP='SHIP_TYPE' -> '01':通常, '02':急送

[Messages.resx 抜粋]
MSG_E001: {0}は必須入力です。
MSG_E004: 指定された倉庫コードはマスタに登録されていません。
MSG_E012: 引当可能数を超過しています。
MSG_W003: 当日出荷締切時刻を過ぎています。
MSG_I001: 出荷指示を登録しました。
```

**`ut_target_cases.txt`（NG・未確認6件のみ TSV抜粋）：**
```text
ケースNo	観点	前提条件	操作手順・入力値	期待値	実施結果	実施者メモ
UT-010	正常系登録	倉庫WH01有効・引当可能数100.00	倉庫=WH01, 区分=01:通常, 数量=25, 時刻=10:00で登録押下	正常登録されMSG_I001表示、T_SHIPMENTに25.00で登録されること	未確認	DB確認済データ添付
UT-012	異常系桁数(AI生成)	出荷区分欄	出荷区分に「012」（3文字）を入力して登録押下	桁数エラーとなり登録されないこと	NG	3文字入力できないため実施不可
UT-015	正常系引当	倉庫WH02を選択（環境：STG-DB）	倉庫=WH02, 区分=01:通常, 数量=10で登録押下	正常登録されMSG_I001が表示されること	NG	MSG_E004エラー画面出力
UT-018	権限分岐更新	SHIP_STATUS='02'（出荷確定済）、管理者(ROLE_ADMIN)ログイン、当日	詳細表示→数量を20→30へ変更し登録押下	画面設計書通り更新エラーとなること	NG	エラーにならず更新されてしまった
UT-021	境界値小数	倉庫WH01有効・引当可能数100.00	倉庫=WH01, 区分=01:通常, 数量=12.5を入力し登録押下	小数2桁以内として正常登録されること	NG	整数入力エラーで弾かれる
UT-024	エラー再描画後更新	他端末で先に同出荷IDを更新済／または業務エラー発生後	数量=9999（引当超過）で一度エラー表示後、数量=10に直して再登録	エラー再表示時も倉庫リスト選択可能で、修正後再送信で正常更新されること	NG	エラー再表示時に画面が落ちる（または再送信時排他不正）
```

### 3-2. プロンプト1 実行結果（Copilot Think Deeper の回答例）

上記4資料＋`00_ソース解析レポート.md` を添付し、[プロンプト1](../docs/05_unit-test-4way-verification.md) を実行した応答例は以下の通りである。

> **Copilot（Think Deeper）回答例：**
>
> **1. ドキュメント間の食い違い・曖昧な箇所の一覧**
> - **食い違い①（出荷確定後の変更可否）**：`画面設計書_出荷指示登録_第2版.pdf` 項番12では「出荷確定（`02`）後は変更不可」と記載されていますが、`Q&A合意抜粋.txt`（Q&A-23、2026-11-28）では「管理者ロール（`ROLE_ADMIN`）に限り当日中変更可（本体設計書は未反映）」と合意されています。UT-018 の期待値が旧仕様（設計書第2版）のままになっている可能性が高いです。
> - **確認点②（UT-012の前提矛盾）**：画面設計書 項番5では出荷区分がドロップダウン固定（`01`/`02`）とされており、UT-012（3文字入力）のテストケース前提が画面UI仕様と矛盾している可能性があります。
> - **確認点③（UT-024の操作文脈）**：エラー再描画時の画面落ち（`ViewBag` 再設定漏れ疑い）と排他制御（`RowVersion` 保持疑い）を切り分けるため、Controller・View・ViewModel の一式確認が必要です。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・計7ファイル）**
> 1. `OrderFlow.Web/Controllers/ShipmentController.cs`（POST時の `ModelState` 検証、エラー再描画時の `ViewBag` 再設定、`IsAdminUser()` 分岐、例外・排他制御確認）
> 2. `OrderFlow.Web/Models/ShipmentEntryViewModel.cs`（`ShipQtyInput` の DataAnnotations 正規表現、`RowVersion` 定義確認）
> 3. `OrderFlow.Web/Views/Shipment/Entry.cshtml`（`DropDownListFor` 実装、`HiddenFor(m => m.RowVersion)` 有無、`ViewBag.WarehouseList` 参照確認）
> 4. `OrderFlow.Web/Scripts/app/shipment-entry.js`（`validateShipmentForm()` の小数チェック有無確認）
> 5. `OrderFlow.Web/Logics/ShipmentLogic.cs`（倉庫存在確認、数量パース処理 `int`/`decimal`、確定後更新可否判定確認）
> 6. `OrderFlow.Web/Common/BaseController.cs`（`IsAdminUser()` およびトランザクション/エラーハンドリング挙動確認）
> 7. `OrderFlow.Web/Resources/Messages.resx`（`MSG_E004` 等の文言正確な一致確認）

### 3-3. `Convert-SourceToUtf8Text.ps1` で指名7ファイルをUTF-8 `.txt` 変換
Copilot が返したリストをコピーし、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で Shift-JIS 混在ファイルを行番号付き・BOMなしUTF-8 の `nominated_sources_utf8.txt` へ一括変換する。

```powershell
$nominated = @'
OrderFlow.Web/Controllers/ShipmentController.cs
OrderFlow.Web/Models/ShipmentEntryViewModel.cs
OrderFlow.Web/Views/Shipment/Entry.cshtml
OrderFlow.Web/Scripts/app/shipment-entry.js
OrderFlow.Web/Logics/ShipmentLogic.cs
OrderFlow.Web/Common/BaseController.cs
OrderFlow.Web/Resources/Messages.resx
'@
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -Paths $nominated
```
```text
=== 指名ソース UTF-8（BOMなし）.txt 変換完了 ===
  変換ファイル数 : 7 件
  出力モード     : 結合出力（1ファイル）
  出力先         : C:\Users\dev01\Desktop\nominated_sources_utf8.txt
  合計サイズ     : 18.4 KB (18,842 bytes) [UTF-8 BOMなし]
```

**生成された `nominated_sources_utf8.txt` の主要箇所抜粋（実際の行番号付き出力）：**
```text
# NOMINATED SOURCE FILES FOR M365 COPILOT (UTF-8 No BOM)
# Generated At  : 2026-12-07 10:22:10
# Solution Root : C:\Work\OrderFlow
# File Count    : 7
# Line Numbers  : Enabled (L{n}: prefix)

==== FILE: OrderFlow.Web/Controllers/ShipmentController.cs (Encoding: Shift-JIS (CP932), Lines: 138) ====
L55:         [HttpPost]
L56:         [ValidateAntiForgeryToken]
L57:         public ActionResult Entry(ShipmentEntryViewModel model)
L58:         {
L59:             if (!ModelState.IsValid)
L60:             {
L61:                 var logicForList = new ShipmentLogic(Db);
L62:                 ViewBag.WarehouseList = logicForList.GetActiveWarehouseSelectList();
L63:                 ViewBag.ShipTypeList = logicForList.GetShipTypeSelectList();
L64:                 return View(model);
L65:             }
L66:
L67:             var logic = new ShipmentLogic(Db);
L68:             var result = logic.ValidateAndRegister(model, IsAdminUser(), CurrentUser.UserId);
L69:             if (!result.IsSuccess)
L70:             {
L71:                 ModelState.AddModelError(string.Empty, result.ErrorMessage);
L72:                 // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
L73:                 return View(model);
L74:             }
L75:
L76:             TempData["SuccessMessage"] = Resources.Messages.MSG_I001;
L77:             return RedirectToAction("Entry", new { orderId = model.OrderId, shipmentId = result.ShipmentId });
L78:         }
==== END FILE: OrderFlow.Web/Controllers/ShipmentController.cs ====

==== FILE: OrderFlow.Web/Models/ShipmentEntryViewModel.cs (Encoding: UTF-8 (BOM), Lines: 52) ====
L21:         [Required(ErrorMessage = "出荷倉庫を選択してください。")]
L22:         public string WarehouseCode { get; set; }
L25:         [Required]
L26:         public string ShipType { get; set; }
L35:         [Required(ErrorMessage = "出荷数量は必須です。")]
L36:         [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
L37:         public string ShipQtyInput { get; set; }
L48:         public byte[] RowVersion { get; set; }
==== END FILE: OrderFlow.Web/Models/ShipmentEntryViewModel.cs ====

==== FILE: OrderFlow.Web/Views/Shipment/Entry.cshtml (Encoding: UTF-8 (BOM), Lines: 96) ====
L18: @using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
L19: {
L20:     @Html.AntiForgeryToken()
L21:     @Html.HiddenFor(m => m.OrderId)
L22:     @Html.HiddenFor(m => m.ShipmentId)
L23:     @* 【バグ箇所】m.RowVersion の HiddenFor が欠落しており POST 時に null になる *@
L30:     @Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, "-- 選択 --", new { @class = "form-control" })
L38:     @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })
L46:     @Html.TextBoxFor(m => m.ShipQtyInput, new { @class = "form-control", id = "txtShipQty" })
==== END FILE: OrderFlow.Web/Views/Shipment/Entry.cshtml ====

==== FILE: OrderFlow.Web/Scripts/app/shipment-entry.js (Encoding: UTF-8 (No BOM), Lines: 62) ====
L14: function validateShipmentForm() {
L15:     var qtyText = $.trim($("#txtShipQty").val());
L24:     if (!/^\d+$/.test(qtyText)) {
L25:         alert("出荷数量は正の整数で入力してください。");
L26:         return false;
L27:     }
L28:     return true;
L29: }
==== END FILE: OrderFlow.Web/Scripts/app/shipment-entry.js ====

==== FILE: OrderFlow.Web/Logics/ShipmentLogic.cs (Encoding: Shift-JIS (CP932), Lines: 112) ====
L48:         if (!_dao.ExistsActiveWarehouse(model.WarehouseCode))
L49:         {
L50:             return ValidationResultInfo.Fail(Resources.Messages.MSG_E004);
L51:         }
L58:         if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
L59:         {
L60:             return ValidationResultInfo.Fail("出荷数量は正の数値で入力してください。");
L61:         }
L72:         if (model.ShipmentId.HasValue)
L73:         {
L74:             var current = _dao.FindShipmentById(model.ShipmentId.Value);
L75:             string status = Convert.ToString(current["SHIP_STATUS"]);
L76:             DateTime shipDate = Convert.ToDateTime(current["SHIP_DATE"]);
L77:             if (status == "02" && !(isAdmin && shipDate.Date == DateTime.Today))
L78:             {
L79:                 return ValidationResultInfo.Fail("出荷確定済みの指示は変更できません。");
L80:             }
L81:         }
==== END FILE: OrderFlow.Web/Logics/ShipmentLogic.cs ====
```

---

## 4. Step 2 実例：プロンプト2出力（「すべてを疑う4点突合」全6ケース）

> 💡 **このステップでやっていること（ひとこと要約）**：AIが指名した7ファイルのソースと、画面スクショ（`Win + Shift + S` → チャット欄へ `Ctrl + V` 直貼り）を渡し、「設計書・テスト・証跡・ソースのどこに誤りがあるか」を1件ずつ根拠付きで表にまとめさせます。
> 人間は全部のコードを1から追う必要はなく、表に書かれたファイル名と行番号を見て Yes/No を確認するだけです。

`nominated_sources_utf8.txt` を添付し、さらに Excel証跡ファイルではなく **`Win + Shift + S` で切り取った検証対象ケース（UT-010, UT-015, UT-018, UT-021, UT-024）の画面キャプチャ（5枚）をチャット欄へ `Ctrl + V` で直貼り**した上で、[プロンプト2](../docs/05_unit-test-4way-verification.md) を実行する（UT-010 は DB SELECT 結果TSVテキストもチャット貼付で補完）。

### Copilot（Think Deeper）の5区分判定結果テーブル（全6件）

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **UT-010** | **① 妥当（問題なし）** | 設計書項番8（小数可）・`ShipmentLogic.cs` L48-81・`Messages.resx` L30（`MSG_I001`）がすべて整合。直貼り画像上で `WH01` / `01:通常` / `25` 入力後に「出荷指示を登録しました。」表示を確認し、添付の `T_SHIPMENT` SELECT結果（`SHIP_QTY=25.00`, `SHIP_STATUS='01'`）とも一致。 | **【確認完了】** 設計書・実装・画面証跡・DB更新結果すべて整合しており問題ありません。本ケースはOKとしてクローズ可能です。 |
| **UT-012** | **② テストケース・前提自体の誤り・過剰品質** | 画面設計書PDF 項番5および `Entry.cshtml` L38（`Html.DropDownListFor(m => m.ShipType, ...)`）により、出荷区分は画面UI上で `01:通常` / `02:急送` の選択式に固定されており3文字の手入力自体が不可能。AI生成流用テストケースの前提誤り（過剰ケース）。 | **【テストケース修正・対象外化依頼】** UT-012は画面上でドロップダウン固定（`DropDownListFor`）となっている出荷区分に対して「3文字手入力の桁数エラー」を期待しており、UI仕様上発生しないケースです。単体テストからは対象外化（または選択肢の改ざん防止を確認したい場合はサーバー側異常系テストへ文言修正）をお願いします。 |
| **UT-015** | **③ テスト実施ミス・エビデンス不備** | 設計書・`ShipmentLogic.cs` L48-51・`Messages.resx` L21（`MSG_E004`）は「`M_WAREHOUSE` に有効登録済みの倉庫コードのみ許可」で完全に整合。直貼り画面画像では `MSG_E004: 指定された倉庫コードはマスタに登録されていません。` が出力されており、コード不具合ではなくテスト用DB（STG-DB）への倉庫 `WH02` マスタ未登録による実施前提不備。 | **【再テスト依頼（前提データ不備）】** UT-015で表示された `MSG_E004` はソースの正常なマスタチェック動作です。STG環境の `M_WAREHOUSE` テーブルにテスト前提である倉庫コード `WH02`（`ACTIVE_FLG='1'`）が未登録のまま実施された可能性が高いため、マスタ登録後に再打鍵と画面証跡の再取得をお願いします。 |
| **UT-018** | **④ 設計書間の矛盾・仕様要確認** | `画面設計書_出荷指示登録_第2版.pdf` 項番12は「出荷確定（`02`）後変更不可」と記載されている一方、`Q&A合意抜粋.txt` No.23（2026-11-28）では「`ROLE_ADMIN` のみ当日中変更可」と合意済み。`ShipmentLogic.cs` L77はQ&A-23に準拠して実装されており、直貼り画像でも管理者アカウントで更新成功している。本体設計書へのQ&A未反映によりテスト期待値が旧仕様のままになっている。 | **【PM・リーダー仕様確認依頼】** UT-018について、`ShipmentLogic.cs` は Q&A No.23（管理者ロールのみ出荷確定後も当日変更可）の通りに実装されていますが、画面設計書（第2版）への転記が漏れておりテスト仕様書が旧仕様「エラーになること」になっています。Q&A No.23を正本として設計書・UT-018の期待値を「正常更新されること」へ修正してよいかご確認ください。 |
| **UT-021** | **⑤ ソースの不具合（要修正）** | `画面設計書_出荷指示登録_第2版.pdf` 項番8・`Q&A-21`・DB定義 `T_SHIPMENT.SHIP_QTY DECIMAL(10,2)` では小数第2位まで許可されているが、以下の3箇所が整数前提のまま取り残されている（直貼り画像でも `12.5` 入力時にJSアラート「出荷数量は正の整数で入力してください。」でブロックされる状態を確認）：<br>1. `shipment-entry.js` L24（`/^\d+$/`）<br>2. `ShipmentEntryViewModel.cs` L36（`[RegularExpression(@"^\d+$")]`）<br>3. `ShipmentLogic.cs` L58（`int.TryParse`） | **【ソース修正対応中】** UT-021は小数入力対応の実装漏れ（JS・ViewModelの正規表現および `ShipmentLogic.cs` の `int.TryParse` 整数前提）を確認しました。設計書・DB定義（`DECIMAL(10,2)`）に合わせて修正します。なおDB更新箇所の型確認のため、`Dao/ShipmentDao.cs` を追加確認の上で修正差分を作成します。 |
| **UT-024** | **⑤ ソースの不具合（要修正）** | 1. `ShipmentController.cs` L69-74の業務エラー（引当超過等）再描画パスで `ViewBag.WarehouseList` と `ViewBag.ShipTypeList` が再設定されておらず、`Entry.cshtml` L30の `DropDownListFor` で `ViewData` 欠落例外（直貼り画像で `InvalidOperationException` 画面を確認）が発生。<br>2. `Entry.cshtml` L21-22に `OrderId`/`ShipmentId` はあるが `@Html.HiddenFor(m => m.RowVersion)` が欠落しており、再送信・更新時に `RowVersion` が `null` となる。 | **【ソース修正対応中】** UT-024は2点のMVC固有バグを確認しました。①業務エラー再描画時の `ViewBag` 選択肢リスト再設定漏れによる画面クラッシュ、②`Entry.cshtml` への `RowVersion` Hidden出力漏れによる楽観排他値消失です。`BaseController` の作法に沿って最小修正を行います。 |

> **追加指名の例（プロンプト2末尾ルールによる推測防止）**：
> Copilot が UT-021 の `ShipmentLogic.cs` 内で `decimal` へ変更する際、呼び出し先の `ShipmentDao.UpdateShipment` の引数型（`decimal shipQty`）と `DbManager` のパラメータ型定義に問題がないかを裏取りするため、`OrderFlow.Web/Dao/ShipmentDao.cs` の追加提出を求めてきた場合は、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で `ShipmentDao.cs` 1ファイルだけを変換して追加添付する（推測で進めさせない）。

---

## 5. Step 3 実例：プロンプト3出力（既存作法厳守の修正差分＆デグレ防止）

> 💡 **このステップでやっていること（ひとこと要約）**：Step 2 で本当にコードのバグ（⑤ソースの不具合）と確定した2件だけを対象に、「今のチームの書き方やフレームワークを壊さない最小限の修正コード」と「念のため確認すべきデグレ観点」をAIに出してもらいます。
> 勝手な大規模リファクタリングを避けつつ、安全に修正を反映できます。

UT-021 と UT-024 について、[プロンプト3](../docs/05_unit-test-4way-verification.md) にスタック明記（`C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5 / BaseController + DbManager`）をして投入した結果、以下のように **EF Core 導入や Controller の DI リファクタを一切行わない最小差分** が出力される。

### 5-1. UT-021（小数2桁対応）修正コード差分

#### ① `OrderFlow.Web/Models/ShipmentEntryViewModel.cs`（L35-37 周辺）
```csharp
// 【変更前】
[Required(ErrorMessage = "出荷数量は必須です。")]
[RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
public string ShipQtyInput { get; set; }

// 【変更後】整数部最大8桁＋小数部最大2桁（DECIMAL(10,2)整合）を許可
[Required(ErrorMessage = "出荷数量は必須です。")]
[RegularExpression(@"^\d{1,8}(\.\d{1,2})?$", ErrorMessage = "出荷数量は0より大きい数値（小数第2位まで）で入力してください。")]
public string ShipQtyInput { get; set; }
```

#### ② `OrderFlow.Web/Scripts/app/shipment-entry.js`（L24-27 周辺）
```javascript
// 【変更前】
if (!/^\d+$/.test(qtyText)) {
    alert("出荷数量は正の整数で入力してください。");
    return false;
}

// 【変更後】ViewModelのDataAnnotationsと正規表現・0超過判定を一致させる
if (!/^\d{1,8}(\.\d{1,2})?$/.test(qtyText) || parseFloat(qtyText) <= 0) {
    alert("出荷数量は0より大きい数値（小数第2位まで）で入力してください。");
    return false;
}
```

#### ③ `OrderFlow.Web/Logics/ShipmentLogic.cs`（L58-65 周辺）
```csharp
// 【変更前】
if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
{
    return ValidationResultInfo.Fail("出荷数量は正の数値で入力してください。");
}

// 【変更後】CultureInfo.InvariantCulture を指定し decimal(10,2) 範囲でパース
decimal parsedQty;
if (!decimal.TryParse(model.ShipQtyInput, System.Globalization.NumberStyles.AllowDecimalPoint, System.Globalization.CultureInfo.InvariantCulture, out parsedQty)
    || parsedQty <= 0m
    || parsedQty > 99999999.99m)
{
    return ValidationResultInfo.Fail("出荷数量は0より大きい数値（小数第2位まで）で入力してください。");
}
```
> ※ `ShipmentDao.cs` L95 の `UpdateShipment(long shipmentId, decimal shipQty, ...)` はすでに `decimal` 型で実装済みであることを追加読み込みで確認したため、DAO側の変更は不要。

### 5-2. UT-024（業務エラー再描画時 `ViewBag` 漏れ＆`RowVersion` Hidden 欠落）修正コード差分

#### ① `OrderFlow.Web/Controllers/ShipmentController.cs`（L59-74 周辺）
```csharp
// 【変更前】
if (!ModelState.IsValid)
{
    var logicForList = new ShipmentLogic(Db);
    ViewBag.WarehouseList = logicForList.GetActiveWarehouseSelectList();
    ViewBag.ShipTypeList = logicForList.GetShipTypeSelectList();
    return View(model);
}

var logic = new ShipmentLogic(Db);
var result = logic.ValidateAndRegister(model, IsAdminUser(), CurrentUser.UserId);
if (!result.IsSuccess)
{
    ModelState.AddModelError(string.Empty, result.ErrorMessage);
    return View(model);
}

// 【変更後】既存の ViewBag 詰めロジックを共通 private ヘルパー化し、業務エラー再描画パスでも必ず呼ぶ
if (!ModelState.IsValid)
{
    SetDropdownViewBags(new ShipmentLogic(Db));
    return View(model);
}

var logic = new ShipmentLogic(Db);
var result = logic.ValidateAndRegister(model, IsAdminUser(), CurrentUser.UserId);
if (!result.IsSuccess)
{
    ModelState.AddModelError(string.Empty, result.ErrorMessage);
    SetDropdownViewBags(logic);
    return View(model);
}
```
（※ `ShipmentController` 末尾に `private void SetDropdownViewBags(ShipmentLogic logic)` を追加し、`[HttpGet] Entry` からも共用する。）

#### ② `OrderFlow.Web/Views/Shipment/Entry.cshtml`（L21-24 周辺）
```html
<!-- 【変更前】 -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)

<!-- 【変更後】更新時の楽観排他トークンをPOST引き継ぎするため RowVersion を追加 -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)
@Html.HiddenFor(m => m.RowVersion)
```

### 5-3. デグレ防止・横展開影響チェックリスト
1. **JS・ModelState・Logic の3層整合**：`shipment-entry.js` と `ShipmentEntryViewModel.cs` で「`0`」「`0.00`」「`12.5`」「`12.555`（小数3桁）」「`99999999.99`」の境界値が同一結果になるか再確認する（なお `0` は ViewModel の正規表現を通過後に `ShipmentLogic` で弾かれるため、JS側と合わせて `ModelState` 側にも `[Range(typeof(decimal), "0.01", "99999999.99")]` 相当の検証または `ValidationResultInfo` の挙動一致を確認）。
2. **`RowVersion` モデルのバインド確認**：`byte[]` 型を `@Html.HiddenFor(m => m.RowVersion)` で出力すると ASP.NET MVC 5 標準では Base64 文字列として埋め込まれ POST 時に自動復元されるが、新規登録時（`ShipmentId == null`）に `RowVersion` が `null` でも `UpdateShipment` ではなく新規 INSERT ルートを通ることを併せて確認する。
3. **共通ロジック・類似画面への横展開**：`00_ソース解析レポート.md` 上で他画面（例：`OrderController.cs` の明細数量入力）が類似の整数正規表現 `/^\d+$/` を流用していないか検索確認し、受注側も小数許可仕様である場合は同修正の横展開要否をPMへ確認する。

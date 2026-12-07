# 【ASP.NET MVC オンボーディング】`OrderFlow.Web` 練習キット＋初回 Step 0 完全ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **ASP.NET MVC 実践シナリオ（本キットでそのまま体験できます）**：[11：シナリオ1（逆引き設計書精査）](11_mvc_scenario1_reverse_design.md) ｜ [12：シナリオ2（単体テスト4点突合）](12_mvc_scenario2_unit_test_4way.md) ｜ [13：シナリオ3（不具合調査・最小修正）](13_mvc_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[20：WPF（WarehouseClient.Wpf）](20_wpf_onboarding.md) ｜ [30：Spring Boot（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **このページの2つの使い方（目的に合わせてお読みください）**
> - **① サンプルデータで実際に動かしたい方**：[セクション2](#2-練習準備練習キット一括生成コマンド全シナリオ共通) の折りたたみを開いて練習キットを作成し、[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台) → 好きなシナリオ（[11](11_mvc_scenario1_reverse_design.md) / [12](12_mvc_scenario2_unit_test_4way.md) / [13](13_mvc_scenario3_bug_investigation.md)）の順に体験してください。
> - **② サンプル説明を見ながら実際のPJへ適用したい方**：**セクション2はスキップ**してそのまま **[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。各コマンドの下にある **「引数の解説」** と **「自分のPJではここを変える」** に沿ってパスを書き換えるだけで、そのまま実案件に適用できます。

---

## 1. 今回の題材：`OrderFlow.Web`（出荷指示登録画面）

### 1-1. システム前提と業務ルール
- **対象システム**：社内基幹「受発注・出荷指示管理システム」（`OrderFlow.Web`）
- **技術スタック**：C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5 + jQuery + SQL Server
- **現場固有の作法**：
  - DIコンテナは使わず、全画面の基底クラス `Common/BaseController.cs` が管理する独自ADO.NETラッパー `DbManager` を `new ShipmentLogic(Db)` へ渡す。
  - 初期構築時のバックエンド資産（`Controllers/`, `Logics/`, `Dao/`）は **Shift-JIS（CP932）**、画面・ViewModel・JS・設定ファイルは **UTF-8（BOMなし）** で混在している。
  - 社内イントラ専用で認証・ロール認可（`Session["LoginUser"]`, `IsAdminUser()`）は `BaseController` 側で強制済み。
- **主な業務ルール**：
  1. **倉庫マスタチェック**：入力された出荷倉庫コードが `M_WAREHOUSE`（`ACTIVE_FLG = '1'`）に未登録なら `MSG_E004`（「指定された倉庫コードはマスタに登録されていません。」）を返す。
  2. **出荷区分**：画面上はプルダウン固定（`01:通常`, `02:急送`）。
  3. **出荷数量**：`T_SHIPMENT.SHIP_QTY` は `DECIMAL(10,2)` であり、仕様（Q&A-21）では **小数第2位まで（`0.01`〜`99999999.99`）** 入力可。
  4. **引当残数チェック**：ストアド `usp_GetAvailableStock` の引当可能数を超える場合は `MSG_E012`（「引当可能数を超過しています。」）を返す。
  5. **出荷確定後の変更制御**：一般ユーザは変更不可だが、**Q&A-23（合意済・本体設計書第2版は未反映）** により管理者ロール（`ROLE_ADMIN`）に限り出荷当日中のみ変更可。

### 1-2. 登場するソースファイル（9ファイル）

| # | ファイルパス | 文字コード | 行数 | 役割と仕込まれている実戦トラップ |
| :---: | :--- | :---: | :---: | :--- |
| 1 | `Common/BaseController.cs` | UTF-8 (No BOM) | 49行 | 共通基底Controller（`DbManager`, `Session["LoginUser"]`, `IsAdminUser()`） |
| 2 | `Controllers/ShipmentController.cs` | **Shift-JIS** | 74行 | `[HttpGet] Entry`, `[HttpPost] Entry`, `Search`, `GetStockSummary`（**業務エラー再描画時の `ViewBag` 再設定漏れバグ入り**） |
| 3 | `Models/ShipmentEntryViewModel.cs` | UTF-8 (No BOM) | 25行 | `[Display(Name = "受注番号")]`, `ShipType`, `ShipQtyInput`（**整数正規表現 `^\d+$` バグ入り**）, `RowVersion` |
| 4 | `Views/Shipment/Entry.cshtml` | UTF-8 (No BOM) | 29行 | `DropDownListFor`, `HiddenFor(OrderId/ShipmentId)`（**`RowVersion` の `HiddenFor` 欠落バグ入り**）, `shipment-entry.js` 読込 |
| 5 | `Scripts/app/shipment-entry.js` | UTF-8 (No BOM) | 19行 | `validateShipmentForm()`（**`/^\d+$/` 整数限定バグ入り**）, `loadStockSummary()` |
| 6 | `Logics/ShipmentLogic.cs` | **Shift-JIS** | 98行 | 倉庫確認 `MSG_E004`、`int.TryParse`（**整数限定バグ**）、確定後ステータス `'02'` の管理者当日変更許可 `Q&A-23` 実装、引当残数超過 `MSG_E012` |
| 7 | `Dao/ShipmentDao.cs` | **Shift-JIS** | 86行 | マスタ確認、`StringBuilder` 検索SQL（**`"AND WAREHOUSE_CD = ..."` 先頭スペース欠落バグ入り**）、`UpdateShipment` |
| 8 | `Resources/Messages.resx` | UTF-8 (No BOM) | 18行 | `MSG_E001`, `MSG_E004`, `MSG_E012`, `MSG_W003`, `MSG_I001` |
| 9 | `Web.config` | UTF-8 (No BOM) | 10行 | ダミー接続文字列パスワード・`ExternalApiSecret` 入り（**自動マスク体験用**） |

---

## 2. 【練習準備】練習キット一括生成コマンド（全シナリオ共通）

> [!NOTE]
> **② サンプル説明を見ながら実際のPJへ適用したい方へ**：このセクションは練習用データ作成手順のため**スキップして構いません**。そのまま下の **[3. 初回共通 Step 0 ウォークスルー](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。

<details>
<summary>▶ ① サンプルデータで実際に動かしたい方はこちらをクリック（練習キット作成 ＆ お片付け手順）</summary>

デスクトップに練習専用フォルダ（`ai_playbook_practice\10_mvc_OrderFlow`）を作成し、上記 **9つのソースファイル（うち3つは実際に Shift-JIS 保存）** ＋ **共通資料3ファイル＋3シナリオ用入力ファイル3ファイル（計15ファイル）** を一括生成します。既存の案件ファイルには一切触れません。

- **生成スクリプト本体**：[`examples/scripts/Setup-10MvcPracticeKit.ps1`](scripts/Setup-10MvcPracticeKit.ps1)

#### 方法A：リポジトリを clone 済みで `.ps1` を実行できる場合
リポジトリのルートフォルダで以下を実行します（出力先を変えたい場合は `-BaseDir "C:\Temp\my_practice"` を付けます）。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-10MvcPracticeKit.ps1
```

#### 方法B：ブラウザ閲覧・VDI・セキュリティ制限環境の場合（重要・ダウンロード時の注意）

> [!WARNING]
> **`.ps1` ファイルをブラウザからそのままダウンロードして実行するとブロックされるリスクがあります**
> 企業端末やVDIでは、ブラウザからダウンロードした `.ps1` に Windows の **Zone.Identifier（Mark of the Web）** が付与され、セキュリティ警告や `ExecutionPolicy`・エンドポイント保護によってそのまま実行できないことがあります。以下のいずれかの安全な方法で実行してください。

1. **自分でローカルに新規保存して実行する方法（推奨）**：
   - 上記リンク（[`Setup-10MvcPracticeKit.ps1`](scripts/Setup-10MvcPracticeKit.ps1)）をブラウザで開いて中身を全コピーする。
   - メモ帳やエディタを新規作成して貼り付け、**UTF-8（BOM付き）** でローカルフォルダに `Setup-10MvcPracticeKit.ps1` として保存する（Windows PowerShell 5.1 では日本語を含む `.ps1` を BOM なし保存すると文字化け・構文エラーになるため、BOM付きを推奨）。
   - 保存したフォルダで `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Setup-10MvcPracticeKit.ps1` を実行する。
2. **ファイル保存なしで PowerShell コンソールへ直貼り実行する方法（VDIで `.ps1` 保存禁止の場合）**：
   - [`Setup-10MvcPracticeKit.ps1`](scripts/Setup-10MvcPracticeKit.ps1) の中身をコピーし、PowerShell コンソールで `& {` に続けて貼り付け、`}` で閉じて Enter を押す。

#### 練習が終わったら綺麗に消す1行お片付けコマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow') -Recurse -Force
```

</details>

---
## 3. 初回共通 Step 0 ウォークスルー（全シナリオの共通土台）

ここからは、全シナリオ（11 / 12 / 13）で共通の土台となる **Step 0（プロジェクト初回に1回だけ実施）** を実行します。

### 3-1. `Extract-SourceIndex.ps1` を実行して `raw_index.txt` を作る

本プレイブックのルートフォルダで以下を実行すると、デスクトップに **BOMなしUTF-8** の `raw_index.txt` が生成されます（元ソースは一切変更しません）。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot $practiceRoot
```

#### コマンド引数の解説

| 引数・オプション | 意味・役割 | 実務での変更要否 |
| :--- | :--- | :--- |
| `-NoProfile` | 個人のPowerShell設定プロファイルを読まずに起動し、環境差による誤動作を防ぐ | そのまま固定 |
| `-ExecutionPolicy Bypass` | この1回の実行だけスクリプト実行制限を一時緩和する（PCの恒久設定は変えない） | そのまま固定 |
| `-File .\scripts\Extract-SourceIndex.ps1` | 実行する抽出スクリプト本体（[`scripts/Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1)）のパス | 格納場所を変えた場合のみ変更 |
| `-SolutionRoot <パス>` | 走査対象ソリューション／プロジェクトのルートフォルダ（別名：`-ProjectRoot`） | **★ 自分のPJパスへ変更** |
| `-TargetSubFolder <相対パス>`（任意） | 出力が120KBを超える巨大ソリューションで、対象プロジェクト（例：`"OrderFlow.Web"`）だけに絞る | 120KB超過警告が出たときに追加 |
| `-OutputPath <ファイルパス>`（任意） | `raw_index.txt` の出力先を変更したい場合に指定（省略時はデスクトップへ出力） | 出力先を変えたいときのみ追加 |

#### 自分のPJへ適用するときはここを変える

実際のASP.NET MVC案件で実行するときは、**`-SolutionRoot` の後ろを自分のローカル作業フォルダ（`.sln` や Web プロジェクトのルート）に差し替えるだけ**です。

```powershell
# 例1：自分のASP.NET MVCソリューション全体を対象にする場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\MyOrderSystem"

# 例2：複数プロジェクト構成で 120KB 超過警告が出たため、Webプロジェクトだけに絞る場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\MyOrderSystem" -TargetSubFolder "MyOrderSystem.Web"
```

> **VDI環境で `.ps1` ファイルのダウンロード・実行が制限されている場合**：ブラウザから `.ps1` を直接ダウンロードするとブロックされることがあるため、[`CHEATSHEET.md`](../CHEATSHEET.md) の「VDI直貼り①」ブロックを使うか、[`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) の中身をコピーしてローカルに新規保存（UTF-8 BOM付き）してから実行してください。

**実際の実行ログ（実測結果）：**
```text
=== ソース構造インデックス抽出完了 ===
  走査ルート       : C:\Users\<user>\Desktop\ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web
  対象ファイル数   : 9 件（除外ファイル: 0 件）
  拡張子別内訳     : .config: 1, .cs: 5, .cshtml: 1, .js: 1, .resx: 1
  文字コード内訳   : Shift-JIS (CP932): 3, UTF-8 (No BOM): 6
  出力ファイル     : C:\Users\<user>\Desktop\raw_index.txt (UTF-8 BOMなし)
  出力サイズ       : 9.4 KB (9,605 bytes)
```

<details>
<summary>👀 生成された <code>raw_index.txt</code> プレビュー（9.4 KB・文字コード自動判別＆パスワード自動マスク済）</summary>

Shift-JIS（CP932）の `ShipmentController.cs` / `ShipmentLogic.cs` / `ShipmentDao.cs` も文字化けせず抽出され、`Web.config` の接続文字列パスワードと `ExternalApiSecret` が自動で `***MASKED***` に置換されていることが確認できます。

```text
# Source Structure Index (raw_index.txt)
# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md
# Solution Root   : C:\Users\<user>\Desktop\ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web
# Scanned Files   : 9 files (Excluded auto-gen/library files: 0)
# By Extension    : .config: 1, .cs: 5, .cshtml: 1, .js: 1, .resx: 1
# By Encoding     : Shift-JIS (CP932): 3, UTF-8 (No BOM): 6
# Total Size      : 9.4 KB (9,592 bytes, UTF-8 without BOM)

## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)
- Common/BaseController.cs (UTF-8 (No BOM))
- Resources/Messages.resx (UTF-8 (No BOM))
- Web.config (UTF-8 (No BOM))

## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)

### [CS] Common/BaseController.cs (Encoding: UTF-8 (No BOM), Lines: 49)
  L1: // 社内共通基盤：基底コントローラ・ログイン情報・独自DBマネージャ
  L8: namespace OrderFlow.Web.Common
  L10: public class LoginUserInfo
  L16: public class DbManager
  L28: public abstract class BaseController : Controller
  L30: protected DbManager Db { get; private set; }
  L31: protected LoginUserInfo CurrentUser => Session["LoginUser"] as LoginUserInfo;
  L33: protected override void OnActionExecuting(ActionExecutingContext filterContext)
  L44: protected bool IsAdminUser()

### [CS] Controllers/ShipmentController.cs (Encoding: Shift-JIS (CP932), Lines: 74)
  L1: // 出荷指示登録・照会コントローラ（Shift-JIS保存）
  L8: namespace OrderFlow.Web.Controllers
  L10: [Authorize]
  L11: public class ShipmentController : BaseController
  L13: [HttpGet]
  L14: public ActionResult Entry(long orderId, long? shipmentId = null)
  L17: ViewBag.WarehouseList = logic.GetActiveWarehouseSelectList();
  L18: ViewBag.ShipTypeList = logic.GetShipTypeSelectList();
  L33: [HttpPost]
  L34: [ValidateAntiForgeryToken]
  L35: public ActionResult Entry(ShipmentEntryViewModel model)
  L54: TempData["SuccessMessage"] = Resources.Messages.MSG_I001;
  L58: [HttpGet]
  L59: public ActionResult Search(string warehouseCode, string shipStatus)
  L66: [HttpPost]
  L67: public JsonResult GetStockSummary(string warehouseCode, long orderId)

### [CS] Dao/ShipmentDao.cs (Encoding: Shift-JIS (CP932), Lines: 86)
  L1: // 出荷指示DAO（Shift-JIS保存）
  L11: public class ShipmentDao
  L20: public bool ExistsActiveWarehouse(string warehouseCode)
  L27: public DataRow FindShipmentById(long shipmentId)
  L34: public decimal GetAvailableStockByProc(string warehouseCode, long orderId)
  L41: public DataTable SearchShipments(string warehouseCode, string shipStatus)
  L60: public long InsertShipment(long orderId, string warehouseCode, string shipType, decimal shipQty, string createUser)
  L72: public int UpdateShipment(long shipmentId, decimal shipQty, byte[] rowVersion, string updateUser)

### [CS] Logics/ShipmentLogic.cs (Encoding: Shift-JIS (CP932), Lines: 98)
  L1: // 出荷指示業務ロジック（Shift-JIS保存）
  L21: public class ShipmentLogic
  L30: public List<SelectListItem> GetActiveWarehouseSelectList()
  L35: public List<SelectListItem> GetShipTypeSelectList()
  L44: public decimal GetAvailableStock(string warehouseCode, long orderId)
  L49: public DataTable SearchShipments(string warehouseCode, string shipStatus)
  L54: public ValidationResultInfo ValidateAndRegister(ShipmentEntryViewModel model, bool isAdmin, string userId)

### [CS] Models/ShipmentEntryViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 25)
  L5: public class ShipmentEntryViewModel
  L10: [Display(Name = "受注番号")]
  L11: public string OrderNo { get; set; }
  L19: [Required(ErrorMessage = "出荷数量は必須です。")]
  L20: [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
  L21: public string ShipQtyInput { get; set; }
  L23: public byte[] RowVersion { get; set; }

### [RESX] Resources/Messages.resx (Encoding: UTF-8 (No BOM), Lines: 18)
  L3: [ResxData] name="MSG_E001" value="{0}は必須入力です。"
  L6: [ResxData] name="MSG_E004" value="指定された倉庫コードはマスタに登録されていません。"
  L9: [ResxData] name="MSG_E012" value="引当可能数を超過しています。"
  L12: [ResxData] name="MSG_W003" value="当日出荷締切時刻を過ぎています。"
  L15: [ResxData] name="MSG_I001" value="出荷指示を登録しました。"

### [JS] Scripts/app/shipment-entry.js (Encoding: UTF-8 (No BOM), Lines: 19)
  L1: // 出荷指示登録画面 固有スクリプト
  L2: function validateShipmentForm() {
  L11: function loadStockSummary() {
  L15: url: "/Shipment/GetStockSummary",

### [CSHTML] Views/Shipment/Entry.cshtml (Encoding: UTF-8 (No BOM), Lines: 29)
  L1: @model OrderFlow.Web.Models.ShipmentEntryViewModel
  L2: @{ ViewBag.Title = "出荷指示登録"; }
  L5: @using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
  L8: @Html.HiddenFor(m => m.OrderId)
  L9: @Html.HiddenFor(m => m.ShipmentId)
  L10: @* 【バグ箇所】m.RowVersion の HiddenFor が欠落しており POST 再送信時に null になる *@
  L17: @Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, "-- 選択 --", new { @class = "form-control" })
  L21: @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })
  L29: <script src="@Url.Content("~/Scripts/app/shipment-entry.js")"></script>

### [CONFIG] Web.config (Encoding: UTF-8 (No BOM), Lines: 10)
  L4: [connectionStrings] name="OrderFlowDb" connectionString="Data Source=db-stg01;Initial Catalog=OrderFlowDB;User Id=***MASKED***;Password=***MASKED***;"
  L7: [appSettings] key="DailyCutoffHour" value="15"
  L8: [appSettings] key="ExternalApiSecret" value="***MASKED***"
```

</details>

---

### 3-2. プロンプト0を実行して `00_ソース解析レポート.md` を作成する

Web版 Microsoft 365 Copilot Chat（職場アカウント）を開き、**「Think Deeper」** を ON にした新規チャットへ `raw_index.txt` を添付して、以下の **プロンプト0**（[`CHEATSHEET.md`](../CHEATSHEET.md) と完全同一）を送信します。

#### 【共通初回】プロンプト0（添付：`raw_index.txt`）
~~~text
添付したソース構造リストを読み込み、今後の設計書精査・単体テスト検証や不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View / XAML+CodeBehind/ViewModel / Spring MVC+Thymeleaf]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.html/.cs/.java/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス・設定（ViewModel / Form / Service / Logic / DAO / Mapper / Repository / Entity / 共通クラス）
3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
~~~

#### Copilotから返ってくる回答（`00_ソース解析レポート.md` 完成サンプル）
返却されたMarkdownをそのまま手元の練習フォルダ（またはデスクトップ）に **`00_ソース解析レポート.md`** として保存します。以後のシナリオ1〜3では、毎回この1ファイルを添付するだけでAIが即座に対象ファイルを指名できるようになります。

```markdown
# 00_ソース解析レポート（OrderFlow.Web）

## 1. アーキテクチャ概要
- **画面層（ASP.NET MVC 5 + jQuery）**：
  - `Controllers/ShipmentController.cs` は `Common/BaseController.cs` の `BaseController` を継承。DIコンテナは未使用で、各アクション内で `new ShipmentLogic(Db)` を生成する。
  - `Models/ShipmentEntryViewModel.cs` の DataAnnotations と `Scripts/app/shipment-entry.js`（`validateShipmentForm()`）の二重入力チェック構成。
  - ドロップダウンリストの選択肢は `ViewBag.WarehouseList` / `ViewBag.ShipTypeList` で受け渡す。
- **業務ロジック層**：
  - `Logics/ShipmentLogic.cs` が `DbManager` を受け取り `new ShipmentDao(db)` を生成。倉庫存在チェック・数量チェック・在庫引当・登録/更新を制御。
- **DBアクセス層・共通基盤・定数**：
  - `Common/BaseController.cs`（`LoginUserInfo`, `DbManager`, `BaseController`）と `Dao/ShipmentDao.cs`（`StringBuilder` 動的SQL・ストアド `usp_GetAvailableStock`）。
  - メッセージ定義は `Resources/Messages.resx`、設定値は `Web.config`（`DailyCutoffHour` 等）。
  - `Controllers/ShipmentController.cs`, `Logics/ShipmentLogic.cs`, `Dao/ShipmentDao.cs` は **Shift-JIS（CP932）** のため、実ファイル添付時は `Convert-SourceToUtf8Text.ps1` による UTF-8 変換が必須。

## 2. 画面・機能別のファイルマッピング表
| 機能 / 画面名 | メインファイルパス | 役割・主要アクション/関数 | 主な関連クラス・リソース |
| :--- | :--- | :--- | :--- |
| **出荷指示登録** | `Controllers/ShipmentController.cs`<br>`Models/ShipmentEntryViewModel.cs`<br>`Views/Shipment/Entry.cshtml`<br>`Scripts/app/shipment-entry.js` | `[HttpGet] Entry` / `[HttpPost] Entry`（登録・更新）<br>`[HttpPost] GetStockSummary`（Ajax在庫照会）<br>`validateShipmentForm()` / `loadStockSummary()` | `ShipmentLogic`, `ShipmentDao`, `BaseController`, `DbManager`, `Messages.resx` |
| **出荷指示一覧検索** | `Controllers/ShipmentController.cs`<br>`Logics/ShipmentLogic.cs`<br>`Dao/ShipmentDao.cs` | `[HttpGet] Search`（倉庫・ステータス条件検索）<br>`SearchShipments(warehouseCode, shipStatus)` | `BaseController`, `DbManager` |

## 3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
- **共通基盤・DB接続**：`Common/BaseController.cs`, `Web.config`
- **バリデーション**：`Models/ShipmentEntryViewModel.cs`, `Scripts/app/shipment-entry.js`, `Logics/ShipmentLogic.cs`
- **メッセージ定義**：`Resources/Messages.resx`（`MSG_E001`, `MSG_E004`, `MSG_E012`, `MSG_W003`, `MSG_I001`）
```

---

## 4. 次のステップ：3つの実践シナリオから好きなものを選ぼう

`00_ソース解析レポート.md` が手元にできたら、今すぐ試したい現場課題に合わせて **3つの実践シナリオのどれからでも** 始められます。

```mermaid
flowchart LR
    S0["初回共通 Step 0 完了\n00_ソース解析レポート.md\n＋ OrderFlow.Web 練習キット"]
    S1["11：シナリオ1\n逆引き設計書・チェックシート精査\n（区分A / B / C 一括仕分け）"]
    S2["12：シナリオ2\n単体テスト4点突合\n（5区分①〜⑤ ＋ 最小修正）"]
    S3["13：シナリオ3\n不具合調査・最小差分修正\n（500クラッシュ＆SQL構文エラー）"]

    S0 --> S1
    S0 --> S2
    S0 --> S3
```

| やりたいこと・今の困りごと | 進むページ | 使う練習キット内の入力ファイル |
| :--- | :--- | :--- |
| 上流から降ってきた逆引き詳細設計書や不整合チェックシート（6件）を根拠付きで仕分け、PMへの返答案を作りたい | **[11：MVC シナリオ1（逆引き設計書精査）](11_mvc_scenario1_reverse_design.md)** | `s1_reverse_check_sheet.txt`＋共通3ファイル |
| 単体テストNG・未確認（6件）を設計書・証跡・ソースの4点でゼロベース検証し、5区分判定と最小修正を出したい | **[12：MVC シナリオ2（単体テスト4点突合）](12_mvc_scenario2_unit_test_4way.md)** | `s2_ut_target_cases.txt`＋共通3ファイル |
| 画面の500エラークラッシュや倉庫指定時のSQL構文エラーの原因を行単位で特定し、既存作法厳守の最小修正を出したい | **[13：MVC シナリオ3（不具合調査・最小修正）](13_mvc_scenario3_bug_investigation.md)** | `s3_bug_report.txt`＋共通3ファイル |

> **お片付けコマンド（全シナリオ終了後）**
> ```powershell
> Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow') -Recurse -Force
> ```

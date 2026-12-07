# 【ASP.NET MVC オンボーディング】`OrderFlow.Web` 練習キット＋初回 Step 0 完全ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **ASP.NET MVC 実践シナリオ（本キットでそのまま体験できます）**：[11：シナリオ1（逆引き設計書精査）](11_mvc_scenario1_reverse_design.md) ｜ [12：シナリオ2（単体テスト4点突合）](12_mvc_scenario2_unit_test_4way.md) ｜ [13：シナリオ3（不具合調査・最小修正）](13_mvc_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[20：WPF（WarehouseClient.Wpf）](20_wpf_onboarding.md) ｜ [30：Spring Boot（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **まずは「読むだけ（5分）」でもOK！手を動かしたくなったら下の練習キットを1発生成できます**
> このページは、国内SI現場でよく見かける **ASP.NET MVC 5（.NET Framework 4.8 / Shift-JIS 混在 / DIなし・独自DB基盤）** の架空システム **`OrderFlow.Web`（出荷指示登録画面）** を題材に、初回共通ステップ（**Step 0：`raw_index.txt` → `00_ソース解析レポート.md`**）を安全に体験するオンボーディングガイドです。
> 1. まずはそのまま上から読み進めるだけでも、制約環境（Windows PowerShell 5.1 ＋ Web版 Microsoft 365 Copilot Chat［Think Deeperモード］）の全体像が掴めます。
> 2. 下の「練習キット生成コマンド」を PowerShell にコピペすれば、デスクトップに **`ai_playbook_practice\10_mvc_OrderFlow`** フォルダが生成され、続く **シナリオ1（11）・シナリオ2（12）・シナリオ3（13）** まで一気通貫でハンズオン体験できます。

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

## 2. 【ハンズオン準備】`OrderFlow.Web` 練習キットを一括生成する

下のPowerShellコマンドを **Windows PowerShell 5.1** にそのまま貼り付けて実行すると、デスクトップに **`ai_playbook_practice\10_mvc_OrderFlow`** が作成され、上記 **9ファイル** に加えて **共通資料3ファイル＋3シナリオ用入力ファイル3ファイル（計6ファイル）** がすべて揃います。

> **安心ポイント**：デスクトップに新しい練習専用フォルダを1つ作るだけで、既存の案件ファイルには一切触れません。練習後は下の「1行お片付けコマンド」で綺麗に削除できます。

```powershell
# ==============================================================================
# OrderFlow.Web (ASP.NET MVC) 練習キット生成スクリプト（Windows PowerShell 5.1）
# デスクトップに ai_playbook_practice\10_mvc_OrderFlow を安全に作成します
# ==============================================================================
$baseDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow'
if (Test-Path $baseDir) { Remove-Item -Path $baseDir -Recurse -Force }
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$sjis = [System.Text.Encoding]::GetEncoding(932)

$dirs = @(
    'OrderFlow.Web\Common',
    'OrderFlow.Web\Controllers',
    'OrderFlow.Web\Models',
    'OrderFlow.Web\Views\Shipment',
    'OrderFlow.Web\Scripts\app',
    'OrderFlow.Web\Logics',
    'OrderFlow.Web\Dao',
    'OrderFlow.Web\Resources'
)
foreach ($d in $dirs) {
    New-Item -ItemType Directory -Path (Join-Path $baseDir $d) -Force | Out-Null
}

# 1. Common/BaseController.cs (49行・UTF-8 No BOM)
$baseControllerCode = @'
// 社内共通基盤：基底コントローラ・ログイン情報・独自DBマネージャ
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Web.Mvc;

namespace OrderFlow.Web.Common
{
    public class LoginUserInfo
    {
        public string UserId { get; set; }
        public string Role { get; set; }
    }

    public class DbManager
    {
        public void BeginTransaction() { }
        public void Commit() { }
        public void Rollback() { }
        public SqlParameter CreateParameter(string name, object value) => new SqlParameter(name, value ?? DBNull.Value);
        public DataTable ExecuteDataTable(string sql, params SqlParameter[] parameters) => new DataTable();
        public object ExecuteScalar(string sql, params SqlParameter[] parameters) => 1;
        public int ExecuteNonQuery(string sql, params SqlParameter[] parameters) => 1;
        public decimal ExecuteStoredProcDecimal(string procName, params SqlParameter[] parameters) => 100.00m;
    }

    public abstract class BaseController : Controller
    {
        protected DbManager Db { get; private set; }
        protected LoginUserInfo CurrentUser => Session["LoginUser"] as LoginUserInfo;

        protected override void OnActionExecuting(ActionExecutingContext filterContext)
        {
            Db = new DbManager();
            if (CurrentUser == null)
            {
                filterContext.Result = new HttpUnauthorizedResult();
                return;
            }
            base.OnActionExecuting(filterContext);
        }

        protected bool IsAdminUser()
        {
            return CurrentUser != null && CurrentUser.Role == "ROLE_ADMIN";
        }
    }
}
'@

# 2. Controllers/ShipmentController.cs (74行・Shift-JIS CP932)
$controllerCode = @'
// 出荷指示登録・照会コントローラ（Shift-JIS保存）
using System;
using System.Web.Mvc;
using OrderFlow.Web.Common;
using OrderFlow.Web.Logics;
using OrderFlow.Web.Models;

namespace OrderFlow.Web.Controllers
{
    [Authorize]
    public class ShipmentController : BaseController
    {
        [HttpGet]
        public ActionResult Entry(long orderId, long? shipmentId = null)
        {
            var logic = new ShipmentLogic(Db);
            ViewBag.WarehouseList = logic.GetActiveWarehouseSelectList();
            ViewBag.ShipTypeList = logic.GetShipTypeSelectList();

            var model = new ShipmentEntryViewModel
            {
                OrderId = orderId,
                ShipmentId = shipmentId,
                OrderNo = "ORD-" + orderId.ToString("D6")
            };
            if (shipmentId.HasValue)
            {
                model.RowVersion = new byte[] { 0x00, 0x00, 0x00, 0x01 };
            }
            return View(model);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Entry(ShipmentEntryViewModel model)
        {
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
                // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
                return View(model);
            }

            TempData["SuccessMessage"] = Resources.Messages.MSG_I001;
            return RedirectToAction("Entry", new { orderId = model.OrderId, shipmentId = result.ShipmentId });
        }

        [HttpGet]
        public ActionResult Search(string warehouseCode, string shipStatus)
        {
            var logic = new ShipmentLogic(Db);
            var list = logic.SearchShipments(warehouseCode, shipStatus);
            return View(list);
        }

        [HttpPost]
        public JsonResult GetStockSummary(string warehouseCode, long orderId)
        {
            var logic = new ShipmentLogic(Db);
            var stock = logic.GetAvailableStock(warehouseCode, orderId);
            return Json(new { availableStock = stock });
        }
    }
}
'@

# 3. Models/ShipmentEntryViewModel.cs (25行・UTF-8 No BOM)
$viewModelCode = @'
using System.ComponentModel.DataAnnotations;

namespace OrderFlow.Web.Models
{
    public class ShipmentEntryViewModel
    {
        public long OrderId { get; set; }
        public long? ShipmentId { get; set; }

        [Display(Name = "受注番号")]
        public string OrderNo { get; set; }

        [Required(ErrorMessage = "出荷倉庫を選択してください。")]
        public string WarehouseCode { get; set; }

        [Required]
        public string ShipType { get; set; }

        [Required(ErrorMessage = "出荷数量は必須です。")]
        [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
        public string ShipQtyInput { get; set; }

        public byte[] RowVersion { get; set; }
    }
}
'@

# 4. Views/Shipment/Entry.cshtml (29行・UTF-8 No BOM)
$viewCode = @'
@model OrderFlow.Web.Models.ShipmentEntryViewModel
@{ ViewBag.Title = "出荷指示登録"; }
<h2>出荷指示登録</h2>
@Html.ValidationSummary(true, "", new { @class = "text-danger" })
@using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
{
    @Html.AntiForgeryToken()
    @Html.HiddenFor(m => m.OrderId)
    @Html.HiddenFor(m => m.ShipmentId)
    @* 【バグ箇所】m.RowVersion の HiddenFor が欠落しており POST 再送信時に null になる *@
    <div class="form-group">
        <label>受注番号</label>
        <span>@Model.OrderNo</span>
    </div>
    <div class="form-group">
        <label>出荷倉庫</label>
        @Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, "-- 選択 --", new { @class = "form-control" })
    </div>
    <div class="form-group">
        <label>出荷区分</label>
        @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })
    </div>
    <div class="form-group">
        <label>出荷数量</label>
        @Html.TextBoxFor(m => m.ShipQtyInput, new { @class = "form-control", id = "txtShipQty" })
    </div>
    <button type="submit" id="btnSubmit" onclick="return validateShipmentForm();">登録</button>
}
<script src="@Url.Content("~/Scripts/app/shipment-entry.js")"></script>
'@

# 5. Scripts/app/shipment-entry.js (19行・UTF-8 No BOM)
$jsCode = @'
// 出荷指示登録画面 固有スクリプト
function validateShipmentForm() {
    var qtyText = $.trim($("#txtShipQty").val());
    if (!/^\d+$/.test(qtyText)) {
        alert("出荷数量は正の整数で入力してください。");
        return false;
    }
    return true;
}

function loadStockSummary() {
    var wh = $("#WarehouseCode").val();
    var orderId = $("#OrderId").val();
    $.ajax({
        url: "/Shipment/GetStockSummary",
        type: "POST",
        data: { warehouseCode: wh, orderId: orderId }
    });
}
'@

# 6. Logics/ShipmentLogic.cs (98行・Shift-JIS CP932)
$logicCode = @'
// 出荷指示業務ロジック（Shift-JIS保存）
using System;
using System.Collections.Generic;
using System.Data;
using System.Web.Mvc;
using OrderFlow.Web.Common;
using OrderFlow.Web.Dao;
using OrderFlow.Web.Models;

namespace OrderFlow.Web.Logics
{
    public class ValidationResultInfo
    {
        public bool IsSuccess { get; set; }
        public string ErrorMessage { get; set; }
        public long? ShipmentId { get; set; }
        public static ValidationResultInfo Ok(long id) => new ValidationResultInfo { IsSuccess = true, ShipmentId = id };
        public static ValidationResultInfo Fail(string msg) => new ValidationResultInfo { IsSuccess = false, ErrorMessage = msg };
    }

    public class ShipmentLogic
    {
        private readonly ShipmentDao _dao;

        public ShipmentLogic(DbManager db)
        {
            _dao = new ShipmentDao(db);
        }

        public List<SelectListItem> GetActiveWarehouseSelectList()
        {
            return new List<SelectListItem> { new SelectListItem { Value = "WH01", Text = "東日本物流センター" } };
        }

        public List<SelectListItem> GetShipTypeSelectList()
        {
            return new List<SelectListItem>
            {
                new SelectListItem { Value = "01", Text = "01:通常" },
                new SelectListItem { Value = "02", Text = "02:急送" }
            };
        }

        public decimal GetAvailableStock(string warehouseCode, long orderId)
        {
            return _dao.GetAvailableStockByProc(warehouseCode, orderId);
        }

        public DataTable SearchShipments(string warehouseCode, string shipStatus)
        {
            return _dao.SearchShipments(warehouseCode, shipStatus);
        }

        public ValidationResultInfo ValidateAndRegister(ShipmentEntryViewModel model, bool isAdmin, string userId)
        {
            if (!_dao.ExistsActiveWarehouse(model.WarehouseCode))
            {
                return ValidationResultInfo.Fail(Resources.Messages.MSG_E004);
            }

            if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
            {
                return ValidationResultInfo.Fail("出荷数量は正の数値で入力してください。");
            }

            if (model.ShipmentId.HasValue)
            {
                var current = _dao.FindShipmentById(model.ShipmentId.Value);
                string status = Convert.ToString(current["SHIP_STATUS"]);
                DateTime shipDate = Convert.ToDateTime(current["SHIP_DATE"]);
                // Q&A-23: 確定済み('02')は一般不可、管理者ロールに限り出荷当日中のみ変更可
                if (status == "02" && !(isAdmin && shipDate.Date == DateTime.Today))
                {
                    return ValidationResultInfo.Fail("出荷確定済みの指示は変更できません。");
                }
            }

            decimal available = _dao.GetAvailableStockByProc(model.WarehouseCode, model.OrderId);
            if (parsedQty > available)
            {
                return ValidationResultInfo.Fail(Resources.Messages.MSG_E012);
            }

            if (model.ShipmentId.HasValue)
            {
                int rows = _dao.UpdateShipment(model.ShipmentId.Value, parsedQty, model.RowVersion, userId);
                if (rows == 0)
                {
                    return ValidationResultInfo.Fail("他端末で更新されたため保存できません。再読込してください。");
                }
                return ValidationResultInfo.Ok(model.ShipmentId.Value);
            }

            long newId = _dao.InsertShipment(model.OrderId, model.WarehouseCode, model.ShipType, parsedQty, userId);
            return ValidationResultInfo.Ok(newId);
        }
    }
}
'@

# 7. Dao/ShipmentDao.cs (86行・Shift-JIS CP932)
$daoCode = @'
// 出荷指示DAO（Shift-JIS保存）
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Text;
using OrderFlow.Web.Common;

namespace OrderFlow.Web.Dao
{
    public class ShipmentDao
    {
        private readonly DbManager _db;

        public ShipmentDao(DbManager db)
        {
            _db = db;
        }

        public bool ExistsActiveWarehouse(string warehouseCode)
        {
            string sql = "SELECT COUNT(1) FROM M_WAREHOUSE WHERE WAREHOUSE_CD = @WarehouseCd AND ACTIVE_FLG = '1'";
            object cnt = _db.ExecuteScalar(sql, _db.CreateParameter("@WarehouseCd", warehouseCode));
            return Convert.ToInt32(cnt) > 0;
        }

        public DataRow FindShipmentById(long shipmentId)
        {
            string sql = "SELECT SHIPMENT_ID, ORDER_ID, WAREHOUSE_CD, SHIP_TYPE, SHIP_QTY, SHIP_STATUS, SHIP_DATE, ROW_VERSION FROM T_SHIPMENT WHERE SHIPMENT_ID = @ShipmentId";
            DataTable dt = _db.ExecuteDataTable(sql, _db.CreateParameter("@ShipmentId", shipmentId));
            return dt.Rows.Count > 0 ? dt.Rows[0] : null;
        }

        public decimal GetAvailableStockByProc(string warehouseCode, long orderId)
        {
            return _db.ExecuteStoredProcDecimal("usp_GetAvailableStock",
                _db.CreateParameter("@WarehouseCd", warehouseCode),
                _db.CreateParameter("@OrderId", orderId));
        }

        public DataTable SearchShipments(string warehouseCode, string shipStatus)
        {
            var sql = new StringBuilder();
            var parameters = new List<SqlParameter>();
            sql.Append("SELECT SHIPMENT_ID, ORDER_ID, WAREHOUSE_CD, SHIP_TYPE, SHIP_QTY, SHIP_STATUS, SHIP_DATE FROM T_SHIPMENT WHERE 1=1");
            if (!string.IsNullOrEmpty(warehouseCode))
            {
                // 【バグ箇所】AND の前のスペースが欠落しており "1=1AND" でSQL構文エラーになる
                sql.Append("AND WAREHOUSE_CD = @WarehouseCd");
                parameters.Add(_db.CreateParameter("@WarehouseCd", warehouseCode));
            }
            if (!string.IsNullOrEmpty(shipStatus))
            {
                sql.Append(" AND SHIP_STATUS = @ShipStatus");
                parameters.Add(_db.CreateParameter("@ShipStatus", shipStatus));
            }
            return _db.ExecuteDataTable(sql.ToString(), parameters.ToArray());
        }

        public long InsertShipment(long orderId, string warehouseCode, string shipType, decimal shipQty, string createUser)
        {
            string sql = "INSERT INTO T_SHIPMENT (ORDER_ID, WAREHOUSE_CD, SHIP_TYPE, SHIP_QTY, SHIP_STATUS, SHIP_DATE, CREATE_USER) OUTPUT INSERTED.SHIPMENT_ID VALUES (@OrderId, @WarehouseCd, @ShipType, @ShipQty, '01', GETDATE(), @CreateUser)";
            object id = _db.ExecuteScalar(sql,
                _db.CreateParameter("@OrderId", orderId),
                _db.CreateParameter("@WarehouseCd", warehouseCode),
                _db.CreateParameter("@ShipType", shipType),
                _db.CreateParameter("@ShipQty", shipQty),
                _db.CreateParameter("@CreateUser", createUser));
            return Convert.ToInt64(id);
        }

        public int UpdateShipment(long shipmentId, decimal shipQty, byte[] rowVersion, string updateUser)
        {
            if (rowVersion == null || rowVersion.Length == 0)
            {
                return 0;
            }
            string sql = "UPDATE T_SHIPMENT SET SHIP_QTY = @ShipQty, UPDATE_USER = @UpdateUser WHERE SHIPMENT_ID = @ShipmentId AND ROW_VERSION = @RowVersion";
            return _db.ExecuteNonQuery(sql,
                _db.CreateParameter("@ShipQty", shipQty),
                _db.CreateParameter("@UpdateUser", updateUser),
                _db.CreateParameter("@ShipmentId", shipmentId),
                _db.CreateParameter("@RowVersion", rowVersion));
        }
    }
}
'@

# 8. Resources/Messages.resx (18行・UTF-8 No BOM)
$resxCode = @'
<?xml version="1.0" encoding="utf-8"?>
<root>
  <data name="MSG_E001" xml:space="preserve">
    <value>{0}は必須入力です。</value>
  </data>
  <data name="MSG_E004" xml:space="preserve">
    <value>指定された倉庫コードはマスタに登録されていません。</value>
  </data>
  <data name="MSG_E012" xml:space="preserve">
    <value>引当可能数を超過しています。</value>
  </data>
  <data name="MSG_W003" xml:space="preserve">
    <value>当日出荷締切時刻を過ぎています。</value>
  </data>
  <data name="MSG_I001" xml:space="preserve">
    <value>出荷指示を登録しました。</value>
  </data>
</root>
'@

# 9. Web.config (10行・UTF-8 No BOM ※自動マスク体験用のダミーパスワード入り)
$configCode = @'
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <connectionStrings>
    <add name="OrderFlowDb" connectionString="Data Source=db-stg01;Initial Catalog=OrderFlowDB;User Id=orderflow_stg;Password=DummyStgPassword!99;" providerName="System.Data.SqlClient" />
  </connectionStrings>
  <appSettings>
    <add key="DailyCutoffHour" value="15" />
    <add key="ExternalApiSecret" value="DummySecretToken_9999" />
  </appSettings>
</configuration>
'@

# 共通資料3ファイル + 3シナリオ入力ファイル
$specText = @'
[正本: 画面設計書_出荷指示登録_v2.xlsx / 対象シート: 出荷指示登録 / 第2版]
1. 画面項目定義
   - No.1  受注番号（OrderNo）：表示専用ラベル（[Display(Name = "受注番号")]）
   - No.5  出荷倉庫（WarehouseCode）：ドロップダウン選択（必須・M_WAREHOUSE の ACTIVE_FLG='1' のみ表示）
   - No.6  出荷区分（ShipType）：ドロップダウン選択固定（01:通常 / 02:急送 の2択のみ。手入力不可）
   - No.8  出荷数量（ShipQtyInput）：テキスト入力（必須・0より大きい数値・小数第2位まで入力可［0.01〜99999999.99］）
   - No.12 出荷確定後の変更可否：出荷ステータス '02'（出荷確定）後は画面から数量変更不可（※第2版時点の記述）
   - No.14 【廃止・取消線】旧配送ルートコード：（※原本Excelでは赤字取消線・2026-10 廃止済のため画面・DBとも対象外）

2. 業務ルール
   - 入力された出荷倉庫コードが M_WAREHOUSE（ACTIVE_FLG='1'）に存在しない場合、MSG_E004 を表示して登録しない。
   - 出荷数量が引当可能数（usp_GetAvailableStock）を超過する場合、MSG_E012 を表示して登録しない。
   - 入力チェックエラー・業務エラーによる画面再描画時も、ドロップダウン選択肢および楽観排他トークン（RowVersion）を保持すること。
   - 一覧検索画面（/Shipment/Search）では倉庫コード・出荷ステータスの任意指定で絞り込み検索できること。
'@

$qaText = @"
[正本: 仕様確認Q&A管理表_v2.4.xlsx / 対象フィルタ: 機能=出荷指示, ステータス=合意済]
No`t起票日`t質問概要`t合意結論`t設計書反映状態
Q&A-21`t2026-11-18`t出荷数量の小数入力について`tバラ/重量品の出荷があるため、小数第2位まで（0.01〜99999999.99）入力可とする。`t第2版反映済
Q&A-23`t2026-11-28`t出荷確定（ステータス02）後の数量変更可否`t一般ユーザは変更不可。ただし管理者ロール（ROLE_ADMIN）に限り出荷当日中であれば変更可とする。`t未反映（次版反映予定）
"@

$dbMsgText = @'
[テーブル定義抜粋]
T_SHIPMENT: SHIPMENT_ID(BIGINT PK IDENTITY), ORDER_ID(BIGINT), WAREHOUSE_CD(VARCHAR(4)), SHIP_TYPE(CHAR(2)), SHIP_QTY(DECIMAL(10,2)), SHIP_STATUS(CHAR(2) 01:未出荷/02:出荷確定), SHIP_DATE(DATETIME), ROW_VERSION(TIMESTAMP)
M_WAREHOUSE: WAREHOUSE_CD(VARCHAR(4) PK), WAREHOUSE_NAME(NVARCHAR(50)), ACTIVE_FLG(CHAR(1))
M_CODE: CODE_GROUP='SHIP_TYPE' -> '01':通常, '02':急送

[Messages.resx 抜粋]
MSG_E001: {0}は必須入力です。
MSG_E004: 指定された倉庫コードはマスタに登録されていません。
MSG_E012: 引当可能数を超過しています。
MSG_W003: 当日出荷締切時刻を過ぎています。
MSG_I001: 出荷指示を登録しました。
'@

$s1Text = @"
[対象ファイル名: AI逆引き_不整合チェックシート_v1.2.xlsx / 抜粋: CHK-01〜CHK-06 / 受領日: 2026-12-01]
項番`t対象システム・画面`t上流AIからの指摘内容（原文）
CHK-01`tOrderFlow.Web / 出荷指示登録`t画面設計書の項目名は「受注No」表記の箇所があるが、ViewModelのDisplay属性では「受注番号」と表記されており不一致。
CHK-02`tOrderFlow.Web / 出荷指示登録`t画面設計書（項目表 No.14）に「旧配送ルートコード」の記載があるが、Entry.cshtml および T_SHIPMENT 登録処理に実装が見当たらない。
CHK-03`tOrderFlow.Web / 出荷指示登録`t出荷区分（ShipType）に対して、3文字超過文字列やSQL記号をPOSTされた場合の多段バリデーション・サニタイズ処理が欠如している。
CHK-04`tOrderFlow.Web / 出荷指示登録`t逆引き詳細設計書 §3.2 にある自動採番メソッド「GenerateAutoShipmentSeq()」による「YYYYMM＋連番5桁」採番処理が ShipmentLogic.cs に実装されていない。
CHK-05`tOrderFlow.Web / 出荷指示登録`t画面設計書（第2版 No.12）では「出荷確定後は変更不可」とあるが、現行実装では管理者ロール（ROLE_ADMIN）に限り当日変更が許可されており設計書と不整合。
CHK-06`tOrderFlow.Web / 出荷指示登録`tT_SHIPMENT.SHIP_QTY は DECIMAL(10,2) で小数入力可の仕様だが、画面側JS・ViewModel・Logicが整数のみ許可しており「12.5」等の小数登録ができない。
"@

$s2Text = @"
ケースNo`t観点`t前提条件`t操作手順・入力値`t期待値`t実施結果`t画面エラー表示・実施者メモ
UT-010`t正常系登録`t倉庫WH01有効・引当可能数100.00`t倉庫=WH01, 区分=01:通常, 数量=25で登録押下`t正常登録されMSG_I001表示、T_SHIPMENTに25.00で登録されること`t未確認`t完了画面表示済。T_SHIPMENT SELECT結果: SHIP_QTY=25.00, SHIP_STATUS='01'
UT-012`t異常系桁数(AI生成)`t出荷区分欄`t出荷区分に「012」（3文字）を入力して登録押下`t桁数エラーとなり登録されないこと`tNG`tAI生成テストケース。画面上はドロップダウン固定で3文字手入力不可のため実施不可
UT-015`t正常系引当`t倉庫WH02を選択（環境：STG-DB）`t倉庫=WH02, 区分=01:通常, 数量=10で登録押下`t正常登録されMSG_I001が表示されること`tNG`t画面にMSG_E004「指定された倉庫コードはマスタに登録されていません。」出力（STG-DBのM_WAREHOUSEにWH02未投入）
UT-018`t権限分岐更新`tSHIP_STATUS='02'（出荷確定済）、管理者(ROLE_ADMIN)ログイン、出荷当日`t詳細表示→数量を20→30へ変更し登録押下`t画面設計書第2版 No.12通り更新エラーとなること`tNG`tエラーにならず正常更新されてしまった
UT-021`t境界値小数`t倉庫WH01有効・引当可能数100.00`t倉庫=WH01, 区分=01:通常, 数量=12.5を入力し登録押下`t小数2桁以内として正常登録されること`tNG`tJSアラート「出荷数量は正の整数で入力してください。」で弾かれる
UT-024`tエラー再描画後更新`t既存出荷指示（ShipmentId=501）を開いた状態`t数量=9999（引当超過）で登録押下→エラー表示後、数量=10に直して再登録`tエラー再表示時も倉庫・区分リストが崩れず再表示され、再送信で正常更新されること`tNG`t業務エラー時に500画面（InvalidOperationException）で落ちる。また再描画後の再送信で更新失敗する
"@

$s3Text = @'
# 不具合報告・再現手順メモ（s3_bug_report.txt）

## 事象①：出荷指示登録・更新画面（/Shipment/Entry）のエラー再描画クラッシュ＆再送信失敗
- 発生画面：出荷指示登録・更新画面（ShipmentController / Entry）
- 再現手順1（業務エラー再描画時の500クラッシュ）：
  1. 既存の出荷指示（OrderId=1001, ShipmentId=501）を編集画面で開く。
  2. 倉庫=WH01、区分=01:通常、出荷数量=9999（引当可能数 100.00 を超過）を入力して「登録」ボタンを押下。
  3. 期待：引当超過エラー（MSG_E012）が赤字で画面再表示される。
  4. 実際：HTTP 500（System.InvalidOperationException: ViewData にキー 'WarehouseCode' の IEnumerable<SelectListItem> 項目がありません）で画面がクラッシュする。
- 再現手順2（再描画後の再送信で更新失敗）：
  1. 入力検証エラー等で画面が再描画された後、出荷数量=10 に修正して再度「登録」ボタンを押下。
  2. 実際：「他端末で更新されたため保存できません。再読込してください。」と表示され更新できない（POST時に RowVersion が消失している疑い）。

## 事象②：出荷指示一覧検索（/Shipment/Search）で倉庫指定時のみ SQL構文エラー
- 発生画面：出荷指示一覧検索画面（ShipmentController / Search）
- 再現手順：
  1. 検索条件を空のまま「検索」押下 → 正常に一覧が表示される。
  2. 倉庫コード=WH01 を指定して「検索」押下 → HTTP 500（System.Data.SqlClient.SqlException: 'AND' 付近に不適切な構文があります。）が発生する。
'@

[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Common\BaseController.cs'), $baseControllerCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Controllers\ShipmentController.cs'), $controllerCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Models\ShipmentEntryViewModel.cs'), $viewModelCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Views\Shipment\Entry.cshtml'), $viewCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Scripts\app\shipment-entry.js'), $jsCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Logics\ShipmentLogic.cs'), $logicCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Dao\ShipmentDao.cs'), $daoCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Resources\Messages.resx'), $resxCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'OrderFlow.Web\Web.config'), $configCode, $utf8NoBom)

[System.IO.File]::WriteAllText((Join-Path $baseDir '画面設計書_出荷指示登録_v2.txt'), $specText, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'qa_agreed_excerpt.txt'), $qaText, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'db_and_messages_excerpt.txt'), $dbMsgText, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's1_reverse_check_sheet.txt'), $s1Text, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's2_ut_target_cases.txt'), $s2Text, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's3_bug_report.txt'), $s3Text, $utf8NoBom)

Write-Host "OrderFlow.Web 練習キットを作成しました！ -> $baseDir" -ForegroundColor Green
```

#### 練習が終わったら綺麗に消す1行コマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow') -Recurse -Force
```

---

## 3. 初回共通 Step 0 ウォークスルー：`raw_index.txt` → `00_ソース解析レポート.md`

ここからは、全シナリオ（11 / 12 / 13）で共通の土台となる **Step 0（プロジェクト初回に1回だけ実施）** を実行します。

### 3-1. `Extract-SourceIndex.ps1` を実行して `raw_index.txt` を作る

本プレイブックのルートフォルダで以下を実行すると、デスクトップに **BOMなしUTF-8** の `raw_index.txt` が生成されます（元ソースは一切変更しません）。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot $practiceRoot
```

> **VDI環境で `.ps1` ファイルの実行が制限されている場合**：[`CHEATSHEET.md`](../CHEATSHEET.md) の「VDI直貼り①」ブロックを使うか、`& { <scripts/Extract-SourceIndex.ps1 の中身を貼り付け> } -SolutionRoot $practiceRoot` でそのまま実行できます。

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
添付したソース構造リストを読み込み、今後の単体テスト検証や不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View または XAML+CodeBehind/ViewModel]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.cs/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス（ViewModel / Service / Logic / DAO / Repository / Entity / 共通クラス）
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

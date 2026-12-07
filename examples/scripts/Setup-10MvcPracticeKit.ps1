<#
.SYNOPSIS
    10系 ASP.NET MVC（OrderFlow.Web）練習キット一括生成スクリプト（Windows PowerShell 5.1 対応）

.DESCRIPTION
    デスクトップ配下（既定：Desktop\ai_playbook_practice\10_mvc_OrderFlow）に、オンボーディングおよびシナリオ1〜3で
    共通利用するサンプルソース・設計書・Q&A抜粋・各シナリオ入力ファイルを一括生成します。
    既存の案件ファイルには一切触れず、不要になったら出力フォルダごと削除できます。

    【セキュリティ制限環境（VDI等）でのご注意】
    ブラウザから .ps1 をそのままダウンロードすると Zone.Identifier ブロックや
    ExecutionPolicy により実行できない場合があります。その場合は、このファイルの中身を
    コピーしてローカルに新規保存（UTF-8 BOM付き推奨）してから実行するか、
    中身を PowerShell コンソールへ直接貼り付けて実行してください。

.PARAMETER BaseDir
    練習キットの出力先フォルダパス。省略時はデスクトップ配下の ai_playbook_practice\10_mvc_OrderFlow に作成します。

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-10MvcPracticeKit.ps1

.EXAMPLE
    # 出力先を任意の作業フォルダに変更して作成する場合
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-10MvcPracticeKit.ps1 -BaseDir "C:\Temp\my_practice"
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$BaseDir = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# ==============================================================================
# OrderFlow.Web (ASP.NET MVC) 練習キット生成スクリプト（Windows PowerShell 5.1）
# デスクトップに ai_playbook_practice\10_mvc_OrderFlow を安全に作成します
# ==============================================================================
# 出力先はパラメータ -BaseDir（既定：デスクトップ配下）を使用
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

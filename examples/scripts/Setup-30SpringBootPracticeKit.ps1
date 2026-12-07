<#
.SYNOPSIS
    30系 Java / Spring Boot（ProcureFlow.Boot）練習キット一括生成スクリプト（Windows PowerShell 5.1 対応）

.DESCRIPTION
    デスクトップ配下（既定：Desktop\ai_playbook_practice\30_springboot_ProcureFlow）に、オンボーディングおよびシナリオ1〜3で
    共通利用するサンプルソース・設計書・Q&A抜粋・各シナリオ入力ファイルを一括生成します。
    既存の案件ファイルには一切触れず、不要になったら出力フォルダごと削除できます。

    【セキュリティ制限環境（VDI等）でのご注意】
    ブラウザから .ps1 をそのままダウンロードすると Zone.Identifier ブロックや
    ExecutionPolicy により実行できない場合があります。その場合は、このファイルの中身を
    コピーしてローカルに新規保存（UTF-8 BOM付き推奨）してから実行するか、
    中身を PowerShell コンソールへ直接貼り付けて実行してください。

.PARAMETER BaseDir
    練習キットの出力先フォルダパス。省略時はデスクトップ配下の ai_playbook_practice\30_springboot_ProcureFlow に作成します。

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-30SpringBootPracticeKit.ps1

.EXAMPLE
    # 出力先を任意の作業フォルダに変更して作成する場合
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-30SpringBootPracticeKit.ps1 -BaseDir "C:\Temp\my_practice"
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$BaseDir = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# ============================================================
# Spring Boot (30系) 練習キット一括生成コマンド（PowerShell 5.1）
# デスクトップに ai_playbook_practice\30_springboot_ProcureFlow を作成
# ============================================================
# 出力先はパラメータ -BaseDir（既定：デスクトップ配下）を使用
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$sjis = [System.Text.Encoding]::GetEncoding(932)

$dirs = @(
    'ProcureFlow.Boot\src\main\java\com\example\procure\controller',
    'ProcureFlow.Boot\src\main\java\com\example\procure\form',
    'ProcureFlow.Boot\src\main\java\com\example\procure\service',
    'ProcureFlow.Boot\src\main\java\com\example\procure\mapper',
    'ProcureFlow.Boot\src\main\resources\templates\purchase',
    'ProcureFlow.Boot\src\main\resources\static\js',
    'ProcureFlow.Boot\src\main\resources\mapper'
)
foreach ($sub in $dirs) {
    New-Item -ItemType Directory -Path (Join-Path $baseDir $sub) -Force | Out-Null
}

# 1. PurchaseOrderController.java (71行・UTF-8)
$controllerCode = @'
package com.example.procure.controller;

import com.example.procure.form.PurchaseOrderForm;
import com.example.procure.service.PurchaseOrderService;
import jakarta.servlet.http.HttpSession;
import jakarta.validation.Valid;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.validation.BindingResult;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

/** 購買・発注登録画面コントローラ */
@Controller
public class PurchaseOrderController {

    private final PurchaseOrderService purchaseOrderService;

    public PurchaseOrderController(PurchaseOrderService purchaseOrderService) {
        this.purchaseOrderService = purchaseOrderService;
    }

    @GetMapping("/purchase/entry")
    public String showEntry(Model model) {
        model.addAttribute("form", new PurchaseOrderForm());
        populateSelectLists(model);
        return "purchase/entry";
    }

    @PostMapping("/purchase/entry")
    public String submitEntry(
            @Valid @ModelAttribute("form") PurchaseOrderForm form,
            BindingResult bindingResult,
            HttpSession session,
            Model model) throws Exception {
        if (bindingResult.hasErrors()) {
            populateSelectLists(model);
            return "purchase/entry";
        }
        String userRole = (String) session.getAttribute("LOGIN_ROLE");
        try {
            String message = purchaseOrderService.registerOrder(form, userRole);
            model.addAttribute("successMessage", message);
            populateSelectLists(model);
        } catch (IllegalStateException ex) {
            model.addAttribute("errorMessage", ex.getMessage());
            return "purchase/entry";
        }
        return "purchase/entry";
    }

    @GetMapping("/purchase/search")
    public String searchOrders(@RequestParam(value = "orderType", required = false) String orderType, Model model) {
        model.addAttribute("orders", purchaseOrderService.searchOrders(orderType));
        model.addAttribute("selectedOrderType", orderType);
        populateSelectLists(model);
        return "purchase/search";
    }

    private void populateSelectLists(Model model) {
        Map<String, String> orderTypes = new LinkedHashMap<>();
        orderTypes.put("1", "通常発注");
        orderTypes.put("2", "緊急発注");
        orderTypes.put("3", "分納発注");
        model.addAttribute("orderTypes", orderTypes);
    }
}
'@

# 2. PurchaseOrderForm.java (51行・UTF-8)
$formCode = @'
package com.example.procure.form;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

/** 購買・発注登録フォーム */
public class PurchaseOrderForm {

    private Long orderId;

    private String orderNo;

    @NotBlank(message = "{MSG_PO_E001}")
    private String supplierCode;

    @NotBlank(message = "{MSG_PO_E002}")
    private String orderType;

    @NotBlank(message = "{MSG_PO_E003}")
    @Pattern(regexp = "^\\d+$", message = "{MSG_PO_E003}")
    private String unitPriceInput;

    @NotNull
    @Min(1)
    private Integer quantity;

    private Integer version;

    public Long getOrderId() { return orderId; }
    public void setOrderId(Long orderId) { this.orderId = orderId; }

    public String getOrderNo() { return orderNo; }
    public void setOrderNo(String orderNo) { this.orderNo = orderNo; }

    public String getSupplierCode() { return supplierCode; }
    public void setSupplierCode(String supplierCode) { this.supplierCode = supplierCode; }

    public String getOrderType() { return orderType; }
    public void setOrderType(String orderType) { this.orderType = orderType; }

    public String getUnitPriceInput() { return unitPriceInput; }
    public void setUnitPriceInput(String unitPriceInput) { this.unitPriceInput = unitPriceInput; }

    public Integer getQuantity() { return quantity; }
    public void setQuantity(Integer quantity) { this.quantity = quantity; }

    public Integer getVersion() { return version; }
    public void setVersion(Integer version) { this.version = version; }
}
'@

# 3. templates/purchase/entry.html (41行・UTF-8)
$htmlCode = @'
<!DOCTYPE html>
<html xmlns:th="http://www.thymeleaf.org">
<head>
    <meta charset="UTF-8" />
    <title>購買・発注登録 | ProcureFlow.Boot</title>
</head>
<body>
    <h2>購買・発注登録</h2>
    <p th:if="${errorMessage}" class="error" th:text="${errorMessage}"></p>
    <p th:if="${successMessage}" class="success" th:text="${successMessage}"></p>

    <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
        <input type="hidden" th:field="*{orderId}" />
        <div>
            <label>発注番号</label>
            <input type="text" th:field="*{orderNo}" maxlength="20" />
        </div>
        <div>
            <label>仕入先コード</label>
            <input type="text" id="supplierCode" th:field="*{supplierCode}" maxlength="10" />
        </div>
        <div>
            <label>発注区分</label>
            <select id="orderType" th:field="*{orderType}">
                <option value="">-- 選択してください --</option>
                <option th:each="item : ${orderTypes}" th:value="${item.key}" th:text="${item.value}"></option>
            </select>
        </div>
        <div>
            <label>単価（円）</label>
            <input type="text" id="unitPriceInput" th:field="*{unitPriceInput}" />
        </div>
        <div>
            <label>数量</label>
            <input type="number" id="quantity" th:field="*{quantity}" min="1" />
        </div>
        <button type="submit">発注登録</button>
    </form>
    <script th:src="@{/js/purchase-entry.js}"></script>
</body>
</html>
'@

# 4. static/js/purchase-entry.js (26行・UTF-8)
$jsCode = @'
// 購買・発注登録画面 クライアント側入力チェック
function validatePurchaseForm() {
    var supplierCode = document.getElementById("supplierCode").value.trim();
    var orderType = document.getElementById("orderType").value;
    var unitPrice = document.getElementById("unitPriceInput").value.trim();
    var quantity = document.getElementById("quantity").value.trim();

    if (!supplierCode) {
        alert("仕入先コードは必須です。");
        return false;
    }
    if (!orderType) {
        alert("発注区分を選択してください。");
        return false;
    }
    var priceRegex = /^\d+$/;
    if (!priceRegex.test(unitPrice)) {
        alert("単価は正の整数で入力してください。");
        return false;
    }
    if (!/^\d+$/.test(quantity) || parseInt(quantity, 10) < 1) {
        alert("数量は1以上の整数で入力してください。");
        return false;
    }
    return true;
}
'@

# 5. PurchaseOrderService.java (73行・あえて Shift-JIS 保存！)
$serviceCode = @'
package com.example.procure.service;

import com.example.procure.form.PurchaseOrderForm;
import com.example.procure.mapper.PurchaseOrderMapper;
import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** 購買・発注登録業務サービス（あえて Shift-JIS 保存） */
@Service
public class PurchaseOrderService {

    private static final BigDecimal DISCOUNT_THRESHOLD = new BigDecimal("100000");
    private static final BigDecimal DISCOUNT_RATE = new BigDecimal("0.95");
    private static final BigDecimal APPROVAL_THRESHOLD = new BigDecimal("1000000");

    private final PurchaseOrderMapper purchaseOrderMapper;

    public PurchaseOrderService(PurchaseOrderMapper purchaseOrderMapper) {
        this.purchaseOrderMapper = purchaseOrderMapper;
    }

    public List<Map<String, Object>> searchOrders(String orderType) {
        return purchaseOrderMapper.searchOrders(orderType);
    }

    @Transactional
    public String registerOrder(PurchaseOrderForm form, String userRole) throws IOException {
        if (!purchaseOrderMapper.existsSupplier(form.getSupplierCode())) {
            throw new IllegalStateException("MSG_PO_E004: 指定された仕入先コードはマスタに存在しません。");
        }

        BigDecimal unitPrice = new BigDecimal(form.getUnitPriceInput());
        BigDecimal subtotal = unitPrice.multiply(BigDecimal.valueOf(form.getQuantity()));

        // 仕様：小計 100,000円以上はボリューム割引（5%引）
        if (subtotal.compareTo(DISCOUNT_THRESHOLD) > 0) {
            subtotal = subtotal.multiply(DISCOUNT_RATE).setScale(0, RoundingMode.DOWN);
        }

        // Q&A-15合意：小計 1,000,000円超は ROLE_APPROVER のみ即時確定(CONFIRMED)、一般は承認待ち(PENDING)
        String status = "CONFIRMED";
        if (subtotal.compareTo(APPROVAL_THRESHOLD) > 0 && !"ROLE_APPROVER".equals(userRole)) {
            status = "PENDING";
        }

        if (form.getOrderId() == null) {
            purchaseOrderMapper.insertOrder(
                form.getOrderNo(), form.getSupplierCode(), form.getOrderType(),
                unitPrice, form.getQuantity(), subtotal, status);
        } else {
            int updated = purchaseOrderMapper.updateOrder(
                form.getOrderId(), form.getSupplierCode(), form.getOrderType(),
                unitPrice, form.getQuantity(), subtotal, status, form.getVersion());
            if (updated == 0) {
                throw new IllegalStateException("MSG_PO_E005: 他のユーザーによって更新されています。再読み込みしてください。");
            }
        }

        exportOrderJournal(form.getOrderNo(), subtotal);
        return "MSG_PO_I001: 発注を登録しました（確定金額: " + subtotal.toPlainString() + "円 / 状態: " + status + "）";
    }

    private void exportOrderJournal(String orderNo, BigDecimal totalAmount) throws IOException {
        if ("ERR-IO".equals(orderNo)) {
            throw new IOException("監査ログ出力先ディスクへの書き込みに失敗しました。");
        }
    }
}
'@

# 6. PurchaseOrderMapper.java (35行・UTF-8)
$mapperJavaCode = @'
package com.example.procure.mapper;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

/** 購買・発注 MyBatis Mapper */
@Mapper
public interface PurchaseOrderMapper {

    boolean existsSupplier(@Param("supplierCode") String supplierCode);

    List<Map<String, Object>> searchOrders(@Param("orderType") String orderType);

    int insertOrder(
        @Param("orderNo") String orderNo,
        @Param("supplierCode") String supplierCode,
        @Param("orderType") String orderType,
        @Param("unitPrice") BigDecimal unitPrice,
        @Param("quantity") Integer quantity,
        @Param("totalAmount") BigDecimal totalAmount,
        @Param("status") String status);

    int updateOrder(
        @Param("orderId") Long orderId,
        @Param("supplierCode") String supplierCode,
        @Param("orderType") String orderType,
        @Param("unitPrice") BigDecimal unitPrice,
        @Param("quantity") Integer quantity,
        @Param("totalAmount") BigDecimal totalAmount,
        @Param("status") String status,
        @Param("version") Integer version);
}
'@

# 7. mapper/PurchaseOrderMapper.xml (46行・UTF-8)
$mapperXmlCode = @'
<?xml version="1.0" encoding="UTF-8" ?>
<!DOCTYPE mapper PUBLIC "-//mybatis.org//DTD Mapper 3.0//EN"
  "http://mybatis.org/dtd/mybatis-3-mapper.dtd">
<!-- 購買・発注 SQL マッパー -->
<mapper namespace="com.example.procure.mapper.PurchaseOrderMapper">

    <select id="existsSupplier" resultType="boolean">
        SELECT CASE WHEN COUNT(*) > 0 THEN TRUE ELSE FALSE END
        FROM M_SUPPLIER
        WHERE SUPPLIER_CODE = #{supplierCode}
          AND ACTIVE_FLG = '1'
    </select>

    <select id="searchOrders" resultType="map">
        SELECT ORDER_ID, ORDER_NO, SUPPLIER_CODE, ORDER_TYPE, UNIT_PRICE, QUANTITY, TOTAL_AMOUNT, STATUS, VERSION
        FROM T_PURCHASE_ORDER
        WHERE 1 = 1
        <if test="orderType == '1'">
            AND ORDER_TYPE = '1'
        </if>
        <if test="orderType == '2'">
            AND ORDER_TYPE = '2'
        </if>
        ORDER BY ORDER_ID DESC
    </select>

    <insert id="insertOrder">
        INSERT INTO T_PURCHASE_ORDER
            (ORDER_NO, SUPPLIER_CODE, ORDER_TYPE, UNIT_PRICE, QUANTITY, TOTAL_AMOUNT, STATUS, VERSION)
        VALUES
            (#{orderNo}, #{supplierCode}, #{orderType}, #{unitPrice}, #{quantity}, #{totalAmount}, #{status}, 1)
    </insert>

    <update id="updateOrder">
        UPDATE T_PURCHASE_ORDER
        SET SUPPLIER_CODE = #{supplierCode},
            ORDER_TYPE = #{orderType},
            UNIT_PRICE = #{unitPrice},
            QUANTITY = #{quantity},
            TOTAL_AMOUNT = #{totalAmount},
            STATUS = #{status},
            VERSION = VERSION + 1
        WHERE ORDER_ID = #{orderId}
          AND VERSION = #{version}
    </update>
</mapper>
'@

# 8. messages.properties (6行・UTF-8)
$messagesProp = @'
MSG_PO_E001=仕入先コードは必須です。
MSG_PO_E002=発注区分を選択してください。
MSG_PO_E003=単価は正の数値（小数2桁まで）で入力してください。
MSG_PO_E004=指定された仕入先コードはマスタに存在しません。
MSG_PO_E005=他のユーザーによって更新されています。再読み込みしてください。
MSG_PO_I001=発注を登録しました。
'@

# 9. application.yml (10行・ダミーパスワード入り・UTF-8)
$appYml = @'
spring:
  datasource:
    url: jdbc:postgresql://db-procure.internal:5432/procuredb
    username: procure_app
    password: DemoDbPass!2026
  thymeleaf:
    cache: false

mybatis:
  mapper-locations: classpath:mapper/*.xml
'@

# 10. 共通資料3点（画面設計書 / Q&A合意抜粋 / DB・メッセージ抜粋）
$specDoc = @'
[正本ファイル名: 画面設計書_購買発注登録_v2.xlsx / シート: PO_ENTRY / 最終更新日: 2026-06-01]
# 画面設計書：購買・発注登録画面（ProcureFlow.Boot）

1. 画面項目定義
- 項番1 発注No（orderNo）：テキスト入力（任意・最大20文字）
- 項番2 仕入先コード（supplierCode）：テキスト入力（必須・最大10文字・M_SUPPLIER存在必須）
- 項番3 発注区分（orderType）：プルダウン固定選択（1:通常発注 / 2:緊急発注 / 3:分納発注）
- 項番4 単価（unitPriceInput）：数値入力（必須・小数2桁まで許可、例: 1250.50）
- 項番5 数量（quantity）：数値入力（必須・1以上の整数）
- 項番6 [赤字取消線・廃止済み] 旧FAX送信フラグ（oldFaxSendFlg）：2026-04改訂で廃止（画面・DBともに削除）

2. 業務ルール（本体設計書 第2版）
- 仕入先コードが M_SUPPLIER（ACTIVE_FLG='1'）に存在しない場合、MSG_PO_E004 を表示して登録しない。
- ボリューム割引：小計（単価×数量）が **100,000円以上** の場合、5%割引（円未満切り捨て）を適用する。
- 高額発注承認：小計が 1,000,000円 を超える場合は、すべて承認待ち（STATUS='PENDING'）で登録する（※旧記述）。
- 更新時は楽観排他（VERSION一致）を確認し、不一致時は MSG_PO_E005 を表示する。
- エラー再描画時も入力値・プルダウン選択肢（orderTypes）・hidden項目（orderId, version）を維持する。
'@

$qaDoc = @'
[正本ファイル名: 仕様確認管理表_Q&A_v3.xlsx / フィルタ: 購買・発注登録 かつ 合意済（取消線・却下除く）]
Q&A-12（合意日: 2026-05-10 / 決定者: 業務PM）: 項目No.6「旧FAX送信フラグ」は電子EDI移行に伴い完全廃止。設計書上の取消線の通り画面・DBとも実装不要。
Q&A-15（合意日: 2026-05-22 / 決定者: 業務PM）: 小計 1,000,000円超の発注について、ログインユーザーのロールが承認者（ROLE_APPROVER）である場合は、承認待ちにせず即時確定（STATUS='CONFIRMED'）とすること。一般ロールのみ承認待ち（PENDING）とする。
Q&A-18（合意日: 2026-05-28 / 決定者: アーキテクト）: 本システムは社内イントラ認証済み前提であり、Spring MVC + Thymeleaf + MyBatis 構成を踏襲する。WebFlux化やJPA書換、過剰なサニタイズ追加は行わない。
'@

$dbMsgDoc = @'
[抜粋元: テーブル定義書_購買.xlsx & messages.properties]
1. テーブル定義
- M_SUPPLIER: SUPPLIER_CODE VARCHAR(10) PK, SUPPLIER_NAME VARCHAR(100), ACTIVE_FLG CHAR(1)
  ※テストDB初期データ: SUP-01（有効: ACTIVE_FLG='1'）, SUP-02（有効: ACTIVE_FLG='1'）のみ登録済み
- T_PURCHASE_ORDER:
  ORDER_ID BIGINT IDENTITY PK, ORDER_NO VARCHAR(20), SUPPLIER_CODE VARCHAR(10),
  ORDER_TYPE VARCHAR(2), UNIT_PRICE DECIMAL(12,2), QUANTITY INT,
  TOTAL_AMOUNT DECIMAL(14,0), STATUS VARCHAR(20), VERSION INT

2. メッセージ定義（messages.properties）
- MSG_PO_E001=仕入先コードは必須です。
- MSG_PO_E002=発注区分を選択してください。
- MSG_PO_E003=単価は正の数値（小数2桁まで）で入力してください。
- MSG_PO_E004=指定された仕入先コードはマスタに存在しません。
- MSG_PO_E005=他のユーザーによって更新されています。再読み込みしてください。
- MSG_PO_I001=発注を登録しました。
'@

# 11. シナリオ1入力：s1_reverse_check_sheet.txt (SB-CHK-01〜SB-CHK-06)
$s1Text = @"
[対象ファイル名: AI逆引き_不整合チェックシート_ProcureFlow_v1.0.xlsx / 抜粋: SB-CHK-01〜SB-CHK-06 / 受領日: 2026-06-15]
項番`t対象画面`t上流AIからの指摘内容（原文）
SB-CHK-01`t購買・発注登録`t画面設計書（項番1）の項目名は「発注No」だが、entry.html のラベルでは「発注番号」と表記されており不一致。
SB-CHK-02`t購買・発注登録`t画面設計書（項番6）に「旧FAX送信フラグ（oldFaxSendFlg）」の記載があるが、entry.html および T_PURCHASE_ORDER 登録SQLに実装が見当たらない。
SB-CHK-03`t購買・発注登録`t発注区分（orderType）に対して100文字超やSQL記号をPOSTされた場合の多段サニタイズ処理が欠如している。またSpring MVCをWebFluxへ非同期リアクティブ化すべき。
SB-CHK-04`t購買・発注登録`t逆引き詳細設計書 §4.1 にある外部承認基盤連携メソッド「ApprovalWorkflowClient.requestExternalApprove()」の呼び出しが PurchaseOrderService.java に実装されていない。
SB-CHK-05`t購買・発注登録`t画面設計書（第2版）では「100万円超はすべて承認待ち（PENDING）」とあるが、現行実装では ROLE_APPROVER 時に即時確定（CONFIRMED）となっており設計書と不整合。
SB-CHK-06`t購買・発注登録`t小計100,000円以上で5%割引の仕様だがちょうど100,000円で割引されず、さらに DB(DECIMAL(12,2)) 許可の小数単価（例: 1250.50）が画面JSとForm検証で登録できない。
"@

# 12. シナリオ2入力：s2_ut_target_cases.txt (SB-UT-001〜SB-UT-006)
$s2Text = @"
ケースNo`tテスト項目`t入力値・前提`t期待結果`t実施結果`t画面エラー表示・DB補足メモ
SB-UT-001`t通常発注 正常登録`t発注No=PO-2026-001 / 仕入先=SUP-01 / 区分=1(通常発注) / 単価=800 / 数量=10 / ロール=ROLE_USER`tMSG_PO_I001（確定金額: 8000円 / 状態: CONFIRMED）が表示され、T_PURCHASE_ORDER に TOTAL_AMOUNT=8000, STATUS=CONFIRMED で登録されること`tOK確認依頼`t完了画面に「MSG_PO_I001: 発注を登録しました（確定金額: 8000円 / 状態: CONFIRMED）」表示、DB SELECT結果も一致
SB-UT-002`t発注区分 100文字入力（AI生成ケース）`t仕入先=SUP-01 / 区分=あいう...(100文字) / 単価=800 / 数量=10`t桁数超過エラーが表示されること`t未確認`t画面から手入力しようとしたがプルダウン固定のため入力できない
SB-UT-003`t通常発注（仕入先SUP-99）`t発注No=PO-2026-002 / 仕入先=SUP-99 / 区分=1 / 単価=800 / 数量=10`tMSG_PO_I001 で登録完了すること`tNG`t画面に「MSG_PO_E004: 指定された仕入先コードはマスタに存在しません。」が表示（テストDBのM_SUPPLIERにはSUP-01, SUP-02のみ登録）
SB-UT-004`t100万円超 承認者ロール登録`t発注No=PO-2026-003 / 仕入先=SUP-01 / 区分=1 / 単価=12000 / 数量=100 / ロール=ROLE_APPROVER`t旧設計書通り「状態: PENDING（承認待ち）」になること`tNG`t画面に「確定金額: 1140000円 / 状態: CONFIRMED」と表示（Q&A-15ではROLE_APPROVER即時確定と合意）
SB-UT-005`t割引境界100,000円 ＆ 小数単価入力`t①単価=1000, 数量=100(小計100,000円) / ②単価=1250.50, 数量=10`t①5%割引で確定金額95000円になること / ②小数単価1250.50が登録できること`tNG`t①確定金額100000円のまま割引されない / ②1250.50入力でJSアラート「単価は正の整数で入力してください。」およびFormエラー MSG_PO_E003 発生
SB-UT-006`t業務エラー再描画＆既存発注更新`t①仕入先SUP-99で業務エラー発生後の再描画画面 / ②既存発注(orderId=1, version=1)を開いて数量変更し更新ボタン押下`t①発注区分プルダウンが選択可能なこと / ②楽観排他一致で更新成功すること`tNG`t①業務エラー後の再描画で発注区分プルダウンの選択肢が空になる / ②更新時に必ず「MSG_PO_E005: 他のユーザーによって更新されています。」になる
"@

# 13. シナリオ3入力：s3_bug_report.txt (結合・運用保守 不具合報告3件)
$s3Text = @'
# 結合テスト 不具合調査依頼（ProcureFlow.Boot 購買・発注登録／検索）

## 事象①：発注区分「1（通常発注）」で検索しても絞り込まれない
- 操作手順：検索画面（GET /purchase/search?orderType=1）で発注区分に「1（通常発注）」を選択して検索ボタンを押下。
- 発生事象：通常発注（ORDER_TYPE='1'）だけでなく、緊急発注（'2'）や分納発注（'3'）まで全件表示されてしまう（WHERE条件が無視されている）。

## 事象②：業務エラー再描画後にプルダウンが消え、更新登録も必ず排他エラーになる
- 操作手順：
  1. 登録画面で仕入先コードに未登録コードを入力して「発注登録」を押下し、業務エラー（MSG_PO_E004）を表示させる。
  2. 続けて既存の発注データ（orderId=1, version=1）の編集画面から内容を変更して「発注登録」を押下する。
- 発生事象：
  1. 業務エラー再描画後の画面で「発注区分」プルダウンの中身（通常発注・緊急発注・分納発注）が消えている。
  2. 他の誰も更新していないのに、更新時に必ず「MSG_PO_E005: 他のユーザーによって更新されています。」エラーになる。

## 事象③：監査ログ出力（IOException）で落ちたのにDBへ発注データが登録されてしまう
- 操作手順：発注Noに「ERR-IO」を指定して登録を実行し、exportOrderJournal で IOException を発生させる。
- 発生事象：画面はエラー（500）で失敗しているにもかかわらず、T_PURCHASE_ORDER テーブルを SELECT すると該当の発注レコードがロールバックされず残ってしまっている。
'@

[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\java\com\example\procure\controller\PurchaseOrderController.java'), $controllerCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\java\com\example\procure\form\PurchaseOrderForm.java'), $formCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\resources\templates\purchase\entry.html'), $htmlCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\resources\static\js\purchase-entry.js'), $jsCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\java\com\example\procure\service\PurchaseOrderService.java'), $serviceCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\java\com\example\procure\mapper\PurchaseOrderMapper.java'), $mapperJavaCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\resources\mapper\PurchaseOrderMapper.xml'), $mapperXmlCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\resources\messages.properties'), $messagesProp, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ProcureFlow.Boot\src\main\resources\application.yml'), $appYml, $utf8NoBom)

[System.IO.File]::WriteAllText((Join-Path $baseDir '画面設計書_購買発注登録_v2.txt'), $specDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'qa_agreed_excerpt.txt'), $qaDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'db_and_messages_excerpt.txt'), $dbMsgDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's1_reverse_check_sheet.txt'), $s1Text, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's2_ut_target_cases.txt'), $s2Text, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's3_bug_report.txt'), $s3Text, $utf8NoBom)

Write-Host "Spring Boot 練習キットを作成しました！ -> $baseDir" -ForegroundColor Green

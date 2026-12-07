# 【Java / Spring Boot 編】`ProcureFlow.Boot` オンボーディング ＆ 10分お試し練習キット

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **Java / Spring Boot 実践シナリオ（このキットの続き）**：[シナリオ1：逆引き設計書精査](31_springboot_scenario1_reverse_design.md) ｜ [シナリオ2：単体テスト4点突合](32_springboot_scenario2_unit_test_4way.md) ｜ [シナリオ3：不具合調査・最小修正](33_springboot_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [WPF 編（WarehouseClient.Wpf）](20_wpf_onboarding.md)

---

> [!TIP]
> **このページの2つの使い方（目的に合わせてお読みください）**
> - **① サンプルデータで実際に動かしたい方**：[セクション2](#2-練習準備練習キット一括生成コマンド全シナリオ共通) の折りたたみを開いて練習キットを作成し、[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台) → 好きなシナリオ（[31](31_springboot_scenario1_reverse_design.md) / [32](32_springboot_scenario2_unit_test_4way.md) / [33](33_springboot_scenario3_bug_investigation.md)）の順に体験してください。
> - **② サンプル説明を見ながら実際のPJへ適用したい方**：**セクション2はスキップ**してそのまま **[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。各コマンドの下にある **「引数の解説」** と **「自分のPJではここを変える」** に沿ってパスを書き換えるだけで、そのまま実案件（Spring MVC + Thymeleaf + MyBatis）に適用できます。

---

## 1. 今回の題材：`ProcureFlow.Boot`（購買・発注登録画面）

架空の社内購買管理システム **`ProcureFlow.Boot`**（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis / PostgreSQL想定）の「購買・発注登録／検索機能」を題材にします。

### 業務ルール（画面設計書＋Q&A合意）
1. **仕入先マスタ存在チェック**：入力された仕入先コードが `M_SUPPLIER`（有効フラグ `ACTIVE_FLG = '1'`）に存在しない場合、`MSG_PO_E004`（「指定された仕入先コードはマスタに存在しません。」）を表示して登録しない。
2. **単価・数量とボリューム割引**：単価は小数2桁まで許可（DB列 `DECIMAL(12,2)`）。`単価 × 数量` の小計が **100,000円以上** なら **5%割引**（円未満切り捨て）で確定金額を算出する。
3. **高額発注の承認判定（Q&A-15合意）**：旧設計書では「小計100万円超はすべて承認待ち（`PENDING`）」だったが、**Q&A-15** により **「承認者ロール（`ROLE_APPROVER`）による登録は100万円超でも即時確定（`CONFIRMED`）」** へ仕様変更・合意済み。
4. **楽観排他制御とトランザクション**：更新時は `version` で楽観排他チェックを行い、不一致なら `MSG_PO_E005` を返す。また登録・監査出力処理は同一トランザクションで原子性を保つ。
5. **発注区分検索**：検索画面（`/purchase/search`）で発注区分（`'1'`：通常発注 / `'2'`：緊急発注 / `'3'`：分納発注）による絞り込みを行う。

### 登場するソースファイル（全9ファイル）

練習キットには、現場でよく遭遇する **「Shift-JIS 混在」「`.yml` のDBパスワード」「バグの種」** を仕込んであります。

| # | ファイルパス（`ProcureFlow.Boot/` 配下） | 行数 | 文字コード | 役割（ひとこと） | 仕込まれているポイント（実務あるある） |
| :---: | :--- | :---: | :---: | :--- | :--- |
| 1 | `src/main/java/com/example/procure/controller/PurchaseOrderController.java` | 71行 | UTF-8 | 登録・検索の画面受付（`@GetMapping` / `@PostMapping`） | バリデーションエラー時は `populateSelectLists(model)` を呼ぶが、**業務エラー（`catch`）時の再設定漏れ**あり |
| 2 | `src/main/java/com/example/procure/form/PurchaseOrderForm.java` | 51行 | UTF-8 | 画面入力フォーム・Bean Validation | `@Pattern(regexp = "^\\d+$")` で**小数単価が弾かれるバグ**あり |
| 3 | `src/main/resources/templates/purchase/entry.html` | 41行 | UTF-8 | Thymeleaf 登録画面テンプレート | `*{orderId}` の `hidden` はあるが **`*{version}` の `hidden` が欠落** |
| 4 | `src/main/resources/static/js/purchase-entry.js` | 26行 | UTF-8 | 画面側クライアント検証JS | `priceRegex = /^\d+$/` で**小数単価が弾かれるバグ**あり |
| 5 | `src/main/java/com/example/procure/service/PurchaseOrderService.java` | 73行 | **Shift-JIS (CP932)** | 仕入先確認・割引計算・承認判定・登録 | ①**あえてShift-JIS保存** ②割引 `compareTo > 0` で**100,000円境界値漏れ** ③`@Transactional` に **`rollbackFor = Exception.class` 未指定** |
| 6 | `src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java` | 35行 | UTF-8 | MyBatis `@Mapper` インターフェース | `existsSupplier` / `searchOrders` / `insertOrder` / `updateOrder` |
| 7 | `src/main/resources/mapper/PurchaseOrderMapper.xml` | 46行 | UTF-8 | MyBatis SQL マッパーXML | `<if test="orderType == '1'">` による **OGNL `char` 比較不一致バグ**あり |
| 8 | `src/main/resources/messages.properties` | 6行 | UTF-8 | メッセージ定義（`MSG_PO_E001`〜`I001`） | エラー・完了メッセージ一覧 |
| 9 | `src/main/resources/application.yml` | 10行 | UTF-8 | Spring Boot / MyBatis 設定 | ダミーDBパスワード入り（**自動マスク体験用**） |

---

## 2. 【練習準備】練習キット一括生成コマンド（全シナリオ共通）

> [!NOTE]
> **② サンプル説明を見ながら実際のPJへ適用したい方へ**：このセクションは練習用データ作成手順のため**スキップして構いません**。そのまま下の **[3. 初回共通 Step 0 ウォークスルー](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。

<details>
<summary>▶ ① サンプルデータで実際に動かしたい方はこちらをクリック（練習キット作成 ＆ お片付け手順）</summary>

デスクトップに練習専用フォルダ（`ai_playbook_practice\30_springboot_ProcureFlow`）を作成し、上記 **9つのソースファイル（うち `PurchaseOrderService.java` は実際に Shift-JIS 保存）** ＋ **共通資料3ファイル＋3シナリオ用入力ファイル3ファイル（計15ファイル）** を一括生成します。既存の案件ファイルには一切触れません。

- **生成スクリプト本体**：[`examples/scripts/Setup-30SpringBootPracticeKit.ps1`](scripts/Setup-30SpringBootPracticeKit.ps1)

#### 方法A：リポジトリを clone 済みで `.ps1` を実行できる場合
リポジトリのルートフォルダで以下を実行します（出力先を変えたい場合は `-BaseDir "C:\Temp\my_practice"` を付けます）。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-30SpringBootPracticeKit.ps1
```

#### 方法B：ブラウザ閲覧・VDI・セキュリティ制限環境の場合（重要・ダウンロード時の注意）

> [!WARNING]
> **`.ps1` ファイルをブラウザからそのままダウンロードして実行するとブロックされるリスクがあります**
> 企業端末やVDIでは、ブラウザからダウンロードした `.ps1` に Windows の **Zone.Identifier（Mark of the Web）** が付与され、セキュリティ警告や `ExecutionPolicy`・エンドポイント保護によってそのまま実行できないことがあります。以下のいずれかの安全な方法で実行してください。

1. **自分でローカルに新規保存して実行する方法（推奨）**：
   - 上記リンク（[`Setup-30SpringBootPracticeKit.ps1`](scripts/Setup-30SpringBootPracticeKit.ps1)）をブラウザで開いて中身を全コピーする。
   - メモ帳やエディタを新規作成して貼り付け、**UTF-8（BOM付き）** でローカルフォルダに `Setup-30SpringBootPracticeKit.ps1` として保存する（Windows PowerShell 5.1 では日本語を含む `.ps1` を BOM なし保存すると文字化け・構文エラーになるため、BOM付きを推奨）。
   - 保存したフォルダで `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Setup-30SpringBootPracticeKit.ps1` を実行する。
2. **ファイル保存なしで PowerShell コンソールへ直貼り実行する方法（VDIで `.ps1` 保存禁止の場合）**：
   - [`Setup-30SpringBootPracticeKit.ps1`](scripts/Setup-30SpringBootPracticeKit.ps1) の中身をコピーし、PowerShell コンソールで `& {` に続けて貼り付け、`}` で閉じて Enter を押す。

#### 練習が終わったら綺麗に消す1行お片付けコマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow') -Recurse -Force
```

</details>

---
## 3. 初回共通 Step 0 ウォークスルー（全シナリオの共通土台）

どのシナリオ（[31](31_springboot_scenario1_reverse_design.md) / [32](32_springboot_scenario2_unit_test_4way.md) / [33](33_springboot_scenario3_bug_investigation.md)）へ進む場合も、**プロジェクト初回に1回だけ**この Step 0 を行います。

### Step 0-1：PowerShell 5.1 で `Extract-SourceIndex.ps1` を実行する

リポジトリのルートフォルダに移動した状態で、[`../scripts/Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) を実行し、デスクトップに **`raw_index.txt`** を出力します（完全読み取り専用・ソースコード改変ゼロ）。

```powershell
# 練習用 Spring Boot プロジェクトに対して Extract-SourceIndex.ps1 を実行（デスクトップに raw_index.txt を出力）
$projectRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -ProjectRoot $projectRoot
```

#### コマンド引数の解説

| 引数・オプション | 意味・役割 | 実務での変更要否 |
| :--- | :--- | :--- |
| `-NoProfile` | 個人のPowerShell設定プロファイルを読まずに起動し、環境差による誤動作を防ぐ | そのまま固定 |
| `-ExecutionPolicy Bypass` | この1回の実行だけスクリプト実行制限を一時緩和する（PCの恒久設定は変えない） | そのまま固定 |
| `-File .\scripts\Extract-SourceIndex.ps1` | 実行する抽出スクリプト本体（[`scripts/Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1)）のパス | 格納場所を変えた場合のみ変更 |
| `-ProjectRoot <パス>` | 走査対象Spring Bootプロジェクトのルートフォルダ（`-SolutionRoot` の別名） | **★ 自分のPJパスへ変更** |
| `-TargetSubFolder <相対パス>`（任意） | マルチモジュール等で出力が120KBを超える場合に対象モジュール（例：`"procure-web"`）だけに絞る | 120KB超過警告が出たときに追加 |
| `-OutputPath <ファイルパス>`（任意） | `raw_index.txt` の出力先を変更したい場合に指定（省略時はデスクトップへ出力） | 出力先を変えたいときのみ追加 |

#### 自分のPJへ適用するときはここを変える

実際のSpring Boot案件で実行するときは、**`-ProjectRoot` の後ろを自分のリポジトリルート（`pom.xml` や `build.gradle` があるフォルダ）に差し替えるだけ**です。

```powershell
# 例1：単一モジュールの Spring Boot プロジェクトを対象にする場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -ProjectRoot "C:\Work\my-spring-app"

# 例2：マルチモジュール構成で 120KB 超過警告が出たため、対象サブモジュールだけに絞る場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -ProjectRoot "C:\Work\my-spring-app" -TargetSubFolder "procure-web"
```

> [!TIP]
> **VDI環境で `.ps1` ファイルのダウンロード・実行が禁止されている場合**
> ブラウザから `.ps1` を直接ダウンロードするとブロックされることがあるため、[`CHEATSHEET.md`](../CHEATSHEET.md) の「VDI直貼り①」ブロックを使うか、[`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) の中身をコピーしてローカルに新規保存（UTF-8 BOM付き）してから実行してください。

```text
=== ソース構造インデックス抽出完了 ===
  走査ルート       : C:\Users\<user>\Desktop\ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot
  対象ファイル数   : 9 件（除外ファイル: 0 件）
  拡張子別内訳     : .html: 1, .java: 4, .js: 1, .properties: 1, .xml: 1, .yml: 1
  文字コード内訳   : Shift-JIS (CP932): 1, UTF-8 (No BOM): 8
  出力ファイル     : C:\Users\<user>\Desktop\raw_index.txt (UTF-8 BOMなし)
  出力サイズ       : 7.7 KB (7,906 bytes)
```
（※出力バイト数はパス文字列長に応じて数バイト前後します。）

<details>
<summary>👀 実際に作られる <code>raw_index.txt</code> の中身を見てみよう（7.7 KB・パスワード自動マスク＆Shift-JIS自動判別済み）</summary>

`application.yml` の `password` が自動で `***MASKED***` にマスクされ、`PurchaseOrderService.java` が **Shift-JIS (CP932)** であることも自動記録されています。

```text
# Source Structure Index (raw_index.txt)
# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md
# Scanned Files   : 9 files (Excluded auto-gen/library files: 0)
# By Extension    : .html: 1, .java: 4, .js: 1, .properties: 1, .xml: 1, .yml: 1
# By Encoding     : Shift-JIS (CP932): 1, UTF-8 (No BOM): 8
# Total Size      : 7.7 KB (7,893 bytes, UTF-8 without BOM)

## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)
- src/main/resources/application.yml (UTF-8 (No BOM))
- src/main/resources/mapper/PurchaseOrderMapper.xml (UTF-8 (No BOM))
- src/main/resources/messages.properties (UTF-8 (No BOM))

## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)

### [JAVA] src/main/java/com/example/procure/controller/PurchaseOrderController.java (Encoding: UTF-8 (No BOM), Lines: 71)
  L1: package com.example.procure.controller;
  L11: import org.springframework.validation.BindingResult;
  L17: /** 購買・発注登録画面コントローラ */
  L18: @Controller
  L19: public class PurchaseOrderController {
  L21: private final PurchaseOrderService purchaseOrderService;
  L27: @GetMapping("/purchase/entry")
  L28: public String showEntry(Model model) {
  L29: model.addAttribute("form", new PurchaseOrderForm());
  L34: @PostMapping("/purchase/entry")
  L35: public String submitEntry( @Valid @ModelAttribute("form") PurchaseOrderForm form,
  L37: BindingResult bindingResult,
  L40: if (bindingResult.hasErrors()) {
  L47: model.addAttribute("successMessage", message);
  L50: model.addAttribute("errorMessage", ex.getMessage());
  L56: @GetMapping("/purchase/search")
  L57: public String searchOrders(@RequestParam(value = "orderType", required = false) String orderType, Model model) {
  L58: model.addAttribute("orders", purchaseOrderService.searchOrders(orderType));
  L59: model.addAttribute("selectedOrderType", orderType);
  L69: model.addAttribute("orderTypes", orderTypes);

### [JAVA] src/main/java/com/example/procure/form/PurchaseOrderForm.java (Encoding: UTF-8 (No BOM), Lines: 51)
  L1: package com.example.procure.form;
  L8: /** 購買・発注登録フォーム */
  L9: public class PurchaseOrderForm {
  L11: private Long orderId;
  L13: private String orderNo;
  L15: @NotBlank(message = "{MSG_PO_E001}")
  L16: private String supplierCode;
  L18: @NotBlank(message = "{MSG_PO_E002}")
  L19: private String orderType;
  L21: @NotBlank(message = "{MSG_PO_E003}")
  L22: @Pattern(regexp = "^\\d+$", message = "{MSG_PO_E003}")
  L23: private String unitPriceInput;
  L25: @NotNull
  L26: @Min(1)
  L27: private Integer quantity;
  L29: private Integer version;
...（ゲッター／セッター L31〜L50）

### [JAVA] src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java (Encoding: UTF-8 (No BOM), Lines: 35)
  L1: package com.example.procure.mapper;
  L9: /** 購買・発注 MyBatis Mapper */
  L10: @Mapper
  L11: public interface PurchaseOrderMapper {

### [JAVA] src/main/java/com/example/procure/service/PurchaseOrderService.java (Encoding: Shift-JIS (CP932), Lines: 73)
  L1: package com.example.procure.service;
  L13: /** 購買・発注登録業務サービス（あえて Shift-JIS 保存） */
  L14: @Service
  L15: public class PurchaseOrderService {
  L21: private final PurchaseOrderMapper purchaseOrderMapper;
  L27: public List<Map<String, Object>> searchOrders(String orderType) {
  L31: @Transactional
  L32: public String registerOrder(PurchaseOrderForm form, String userRole) throws IOException {
  L34: throw new IllegalStateException("MSG_PO_E004: 指定された仕入先コードはマスタに存在しません。");
  L40: // 仕様：小計 100,000円以上はボリューム割引（5%引）
  L60: throw new IllegalStateException("MSG_PO_E005: 他のユーザーによって更新されています。再読み込みしてください。");
  L70: throw new IOException("監査ログ出力先ディスクへの書き込みに失敗しました。");

### [YML] src/main/resources/application.yml (Encoding: UTF-8 (No BOM), Lines: 10)
  L1: spring:
  L2: datasource:
  L3: url: jdbc:postgresql://db-procure.internal:5432/procuredb
  L4: username: procure_app
  L5: password: ***MASKED***
  L6: thymeleaf:
  L7: cache: false
  L9: mybatis:
  L10: mapper-locations: classpath:mapper/*.xml

### [XML] src/main/resources/mapper/PurchaseOrderMapper.xml (Encoding: UTF-8 (No BOM), Lines: 46)
  L4: <!-- 購買・発注 SQL マッパー -->
  L5: <mapper namespace="com.example.procure.mapper.PurchaseOrderMapper">
  L7: <select id="existsSupplier" resultType="boolean">
  L14: <select id="searchOrders" resultType="map">
  L18: <if test="orderType == '1'">
  L21: <if test="orderType == '2'">
  L27: <insert id="insertOrder">
  L34: <update id="updateOrder">
  L46: </mapper>

### [PROPERTIES] src/main/resources/messages.properties (Encoding: UTF-8 (No BOM), Lines: 6)
  L1: MSG_PO_E001=仕入先コードは必須です。
  L2: MSG_PO_E002=発注区分を選択してください。
  L3: MSG_PO_E003=単価は正の数値（小数2桁まで）で入力してください。
  L4: MSG_PO_E004=指定された仕入先コードはマスタに存在しません。
  L5: MSG_PO_E005=他のユーザーによって更新されています。再読み込みしてください。
  L6: MSG_PO_I001=発注を登録しました。

### [JS] src/main/resources/static/js/purchase-entry.js (Encoding: UTF-8 (No BOM), Lines: 26)
  L1: // 購買・発注登録画面 クライアント側入力チェック
  L2: function validatePurchaseForm() {

### [HTML] src/main/resources/templates/purchase/entry.html (Encoding: UTF-8 (No BOM), Lines: 41)
  L5: <title>購買・発注登録 | ProcureFlow.Boot</title>
  L9: <p th:if="${errorMessage}" class="error" th:text="${errorMessage}"></p>
  L10: <p th:if="${successMessage}" class="success" th:text="${successMessage}"></p>
  L12: <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
  L13: <input type="hidden" th:field="*{orderId}" />
  L16: <input type="text" th:field="*{orderNo}" maxlength="20" />
  L20: <input type="text" id="supplierCode" th:field="*{supplierCode}" maxlength="10" />
  L24: <select id="orderType" th:field="*{orderType}">
  L26: <option th:each="item : ${orderTypes}" th:value="${item.key}" th:text="${item.value}"></option>
  L31: <input type="text" id="unitPriceInput" th:field="*{unitPriceInput}" />
  L35: <input type="number" id="quantity" th:field="*{quantity}" min="1" />
  L39: <script th:src="@{/js/purchase-entry.js}"></script>
```
</details>

---

### Step 0-2：プロンプト0を送り、『`00_ソース解析レポート.md`』を保存する

Web版 Microsoft 365 Copilot Chat（職場アカウント）を開き、**Think Deeper** スイッチを ON にしたうえで **`raw_index.txt`** を添付し、下の **プロンプト0** を送信します。

> **Spring Boot 案件での読替メモ**：プロンプト0はプレイブック全技術スタック共通の確定文言です。本文中の「`Controller+View`」「`.cshtml/.xaml/.cs/.js`」は、Spring Boot では **「`Controller + Form + Thymeleaf(.html) + 画面固有.js`」「`Service + Mapper(.java / .xml) + .properties / .yml`」** として読み替えて出力されます（出力精度を上げたい場合は、添付時に「対象システムは Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis です」と1行添えても構いません）。

**【共通初回】プロンプト0（添付：`raw_index.txt`）**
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

#### Copilotから返ってくる『`00_ソース解析レポート.md`』完成サンプル

返ってきたMarkdownをそのまま **`00_ソース解析レポート.md`** としてデスクトップ（または練習フォルダ直下）に保存しておきます。

> **1. アーキテクチャ概要**
> - **構成**：Spring Boot 3.x（Spring MVC + Thymeleaf + MyBatis）のレイヤ構成。コンストラクタインジェクションにより `PurchaseOrderController` → `PurchaseOrderService` → `PurchaseOrderMapper`（XMLマッパー `PurchaseOrderMapper.xml`）へ配線。
> - **文字コード混在注意**：全9ファイルのうち `src/main/java/com/example/procure/service/PurchaseOrderService.java` のみ **Shift-JIS (CP932)** で保存されており、実コード投入時は `Convert-SourceToUtf8Text.ps1` による UTF-8 変換が必須。
>
> **2. 画面・機能別のファイルマッピング表**
>
> | 機能/画面名 | メインファイルパス | 役割・主要アクション／メソッド概要 | 主な関連クラス・リソース |
> | :--- | :--- | :--- | :--- |
> | **購買・発注登録画面** | `src/main/java/com/example/procure/controller/PurchaseOrderController.java`<br>`src/main/java/com/example/procure/form/PurchaseOrderForm.java`<br>`src/main/resources/templates/purchase/entry.html`<br>`src/main/resources/static/js/purchase-entry.js` | `@GetMapping("/purchase/entry")` 初期表示、`@PostMapping("/purchase/entry")` 入力検証・登録・再描画、JS側 `validatePurchaseForm()` | `PurchaseOrderService`（`registerOrder`）<br>`PurchaseOrderMapper` / `PurchaseOrderMapper.xml`（`existsSupplier`, `insertOrder`, `updateOrder`） |
> | **購買・発注検索機能** | `src/main/java/com/example/procure/controller/PurchaseOrderController.java` | `@GetMapping("/purchase/search")` 発注区分 `orderType` による検索 | `PurchaseOrderService`（`searchOrders`）<br>`PurchaseOrderMapper` / `PurchaseOrderMapper.xml`（`searchOrders`） |
>
> **3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧**
> - **バリデーション**：Bean Validation（`PurchaseOrderForm.java`）＋ 画面JS（`purchase-entry.js`）
> - **メッセージ定義**：`src/main/resources/messages.properties`（`MSG_PO_E001`〜`MSG_PO_E005`, `MSG_PO_I001`）
> - **DB・フレームワーク設定**：`src/main/resources/application.yml`（PostgreSQL接続・Thymeleafキャッシュ無効・`mybatis.mapper-locations: classpath:mapper/*.xml`）、`src/main/resources/mapper/PurchaseOrderMapper.xml`

---

## 4. 次のステップ：3つの実践シナリオから好きなものを選ぼう

Step 0 で **`00_ソース解析レポート.md`** が手元に揃いました。ここからは目的に合わせて、**どのシナリオからでも**そのまま進めます！

```mermaid
flowchart LR
    S0["Step 0 完了\n00_ソース解析レポート.md\n＋ 練習キット作成済み"]
    SC1["シナリオ1 (31)\n逆引き設計書・\nチェックシート一括精査\n(区分A/B/C仕分け)"]
    SC2["シナリオ2 (32)\n単体テスト4点突合\n(5区分判定＆\n最小修正差分)"]
    SC3["シナリオ3 (33)\n不具合原因調査＆\n最小差分修正\n(S3-1〜S3-3)"]

    S0 --> SC1
    S0 --> SC2
    S0 --> SC3
```

| やりたいこと | 使う練習ファイル（作成済み） | 進む先 |
| :--- | :--- | :--- |
| 上流AIが作った逆引き設計書やチェックシートの指摘（`SB-CHK-01`〜`06`）を一括仕分けしたい | `s1_reverse_check_sheet.txt`<br>`画面設計書_購買発注登録_v2.txt` / `qa_agreed_excerpt.txt` | **[31：シナリオ1 逆引き設計書精査へ](31_springboot_scenario1_reverse_design.md)** |
| 単体テストNG・未確認（`SB-UT-001`〜`006`）を設計書・証跡・コードと4点突合し、修正差分まで出したい | `s2_ut_target_cases.txt`<br>`画面設計書_購買発注登録_v2.txt` / `qa_agreed_excerpt.txt` / `db_and_messages_excerpt.txt` | **[32：シナリオ2 単体テスト4点突合へ](32_springboot_scenario2_unit_test_4way.md)** |
| 結合・運用保守の不具合報告3件（MyBatis検索罠・再描画プルダウン消失・`@Transactional`未ロールバック）を最小修正したい | `s3_bug_report.txt` | **[33：シナリオ3 不具合調査・最小修正へ](33_springboot_scenario3_bug_investigation.md)** |

# 【Java / Spring Boot 実践】シナリオ2：単体テスト「すべてを疑う4点突合」ワークフロー（`ProcureFlow.Boot`）

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md) ｜ [第5章（シナリオ2本編）](../docs/05_unit-test-4way-verification.md)
>
> **Java / Spring Boot シリーズ**：[30：オンボーディング＆練習キット](30_springboot_onboarding.md) ｜ [31：シナリオ1 逆引き設計書精査](31_springboot_scenario1_reverse_design.md) ｜ **32：シナリオ2（本ページ）** ｜ [33：シナリオ3 不具合調査・最小修正](33_springboot_scenario3_bug_investigation.md)

---

## 1. このページで体験すること

[30：オンボーディング＆練習キット](30_springboot_onboarding.md) で作成した `ProcureFlow.Boot`（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis）と `00_ソース解析レポート.md` を使い、単体テスト結果 **6件（`SB-UT-001`〜`SB-UT-006`）** を **「設計書」「単体テスト仕様書」「画面・DB証跡」「指名ソースコード」の4点突合** で検証し、**5区分判定（①〜⑤）** から **⑤ソース不具合の最小修正差分・デグレ点検** までを一気通貫で体験します。

```mermaid
flowchart LR
    S1["Step 1：前提資料4点を添付\n(00_ソース解析レポート.md / 設計書 /\nQ&A・DB抜粋 / s2_ut_target_cases.txt)\n→ プロンプト1 (ファイル指名)"]
    CONV["Step 1.5：指名7ファイルを変換\nConvert-SourceToUtf8Text.ps1\n→ nominated_sources_utf8.txt\n(16.2 KB / Lxx付与)"]
    S2["Step 2：すべてを疑う4点突合\nプロンプト2 送信\n→ 5区分 (①〜⑤) 判定表＆\nフィードバック文案生成"]
    S3["Step 3：⑤のみ最小差分修正\nプロンプト3 送信 (SB-UT-005 / 006)\n→ Java 17 / Spring Boot 3.x 作法厳守\nの修正コード＋デグレ点検"]

    S1 --> CONV --> S2 --> S3
```

---

## 2. Step 1：投入資料の確認とプロンプト1（ソース指名）

### 2-1. 今回検証する単体テスト抜粋（`s2_ut_target_cases.txt`：6件）

練習キットの `s2_ut_target_cases.txt` には、以下の 6件が入っています（実務では Excel の NG/未確認行だけフィルタして TSV 化したもの＋`Win + Shift + S` の直貼り画面スクショ・DB SELECT 結果を使います）。

| ケースNo | テスト項目 | 入力値・前提 | 期待結果 | 実施結果 | 画面エラー表示・DB補足メモ |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **SB-UT-001** | 通常発注 正常登録 | 発注No=`PO-2026-001` / 仕入先=`SUP-01` / 区分=`1` / 単価=`800` / 数量=`10` / ロール=`ROLE_USER` | `MSG_PO_I001`（確定金額: 8000円 / 状態: `CONFIRMED`）表示、`T_PURCHASE_ORDER` 登録一致 | OK確認依頼 | 完了画面に `MSG_PO_I001: 発注を登録しました（確定金額: 8000円 / 状態: CONFIRMED）` 表示、DB SELECT 結果も一致 |
| **SB-UT-002** | 発注区分 100文字入力（AI生成ケース） | 仕入先=`SUP-01` / 区分=`あいう...(100文字)` / 単価=`800` / 数量=`10` | 桁数超過エラーが表示されること | 未確認 | 画面から手入力しようとしたがプルダウン固定のため入力できない |
| **SB-UT-003** | 通常発注（仕入先 `SUP-99`） | 発注No=`PO-2026-002` / 仕入先=`SUP-99` / 区分=`1` / 単価=`800` / 数量=`10` | `MSG_PO_I001` で登録完了すること | NG | 画面に `MSG_PO_E004: 指定された仕入先コードはマスタに存在しません。` 表示（テストDBの `M_SUPPLIER` には `SUP-01`, `SUP-02` のみ登録） |
| **SB-UT-004** | 100万円超 承認者ロール登録 | 発注No=`PO-2026-003` / 仕入先=`SUP-01` / 区分=`1` / 単価=`12000` / 数量=`100` / ロール=`ROLE_APPROVER` | 旧設計書通り「状態: `PENDING`（承認待ち）」になること | NG | 画面に `確定金額: 1140000円 / 状態: CONFIRMED` と表示（`Q&A-15` では `ROLE_APPROVER` 即時確定と合意） |
| **SB-UT-005** | 割引境界 100,000円 ＆ 小数単価入力 | ①単価=`1000`, 数量=`100`（小計100,000円） / ②単価=`1250.50`, 数量=`10` | ①5%割引で確定金額 `95000円` / ②小数単価 `1250.50` が登録できること | NG | ①確定金額 `100000円` のまま割引されない / ② `1250.50` 入力でJSアラートおよびFormエラー `MSG_PO_E003` 発生 |
| **SB-UT-006** | 業務エラー再描画＆既存発注更新 | ①仕入先 `SUP-99` で業務エラー発生後の再描画画面 / ②既存発注（`orderId=1, version=1`）の数量変更更新 | ①発注区分プルダウンが選択可能なこと / ②楽観排他一致で更新成功すること | NG | ①業務エラー後の再描画で発注区分プルダウンの選択肢が空になる / ②更新時に必ず `MSG_PO_E005: 他のユーザーによって更新されています。` になる |

### 2-2. プロンプト1を送信する（まだ実ソースは添付しない）

Web版 M365 Copilot Chat（**Think Deeper ON**）で新規スレッドを開き、練習フォルダ内の以下 **5ファイル** を添付して **プロンプト1**（[第5章](../docs/05_unit-test-4way-verification.md) 確定文言）を送信します。

- `00_ソース解析レポート.md`
- `画面設計書_購買発注登録_v2.txt`
- `qa_agreed_excerpt.txt`
- `db_and_messages_excerpt.txt`
- `s2_ut_target_cases.txt`

**【シナリオ2】プロンプト1**
~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Logic / Service / DAO / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### 2-3. Copilot から返ってくるプロンプト1の回答例

> **1. ドキュメント間の食い違い・曖昧な箇所**
> - **100万円超の承認ステータス矛盾（`SB-UT-004`）**：`画面設計書_購買発注登録_v2.txt` では「1,000,000円超はすべて承認待ち（`PENDING`）」とある一方、`qa_agreed_excerpt.txt` の **Q&A-15** では「`ROLE_APPROVER` は即時確定（`CONFIRMED`）」と合意されており、本体設計書とQ&Aが矛盾しています。
> - **プルダウン項目への自由入力テスト（`SB-UT-002`）**：設計書項番3では発注区分が「プルダウン固定選択」とされており、100文字入力のテスト条件が画面仕様と矛盾しています。
> - **テストDBのデータ前提（`SB-UT-003`）**：`db_and_messages_excerpt.txt` のテストDB初期データは `SUP-01`, `SUP-02` のみ登録済みであり、`SUP-99` はマスタ未登録データです。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・7ファイル）**
> 1. `src/main/java/com/example/procure/controller/PurchaseOrderController.java`（確認観点：業務エラー時の `populateSelectLists(model)` 呼び出し有無、`LOGIN_ROLE` 取得）
> 2. `src/main/java/com/example/procure/service/PurchaseOrderService.java`（確認観点：仕入先チェック、100,000円境界値判定、Q&A-15 承認判定、`updateOrder` 排他チェック）
> 3. `src/main/java/com/example/procure/form/PurchaseOrderForm.java`（確認観点：`unitPriceInput` の `@Pattern`、`version` フィールド定義）
> 4. `src/main/resources/templates/purchase/entry.html`（確認観点：`orderType` の `<select>` 制御、`*{orderId}` と `*{version}` の `hidden` タグ有無）
> 5. `src/main/resources/static/js/purchase-entry.js`（確認観点：`validatePurchaseForm()` の単価正規表現）
> 6. `src/main/resources/mapper/PurchaseOrderMapper.xml`（確認観点：`existsSupplier` SQL、`updateOrder` の `WHERE` 条件）
> 7. `src/main/resources/messages.properties`（確認観点：`MSG_PO_E003`〜`E005`, `MSG_PO_I001` の定義文言）

---

## 3. Step 1.5：指名された7ファイルを UTF-8 変換（`Convert-SourceToUtf8Text.ps1`）

[`../scripts/Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で、Shift-JIS 保存の `PurchaseOrderService.java` を含む7ファイルを **行番号付き BOMなしUTF-8 の 1ファイル（`nominated_sources_utf8.txt`）** に変換します（Spring MVC + Thymeleaf + MyBatis の確認定石セットについては [第3章](../docs/03_architecture-playbook.md) も参照）。

```powershell
$projectRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot'
$nominated = @'
src/main/java/com/example/procure/controller/PurchaseOrderController.java
src/main/java/com/example/procure/form/PurchaseOrderForm.java
src/main/resources/templates/purchase/entry.html
src/main/resources/static/js/purchase-entry.js
src/main/java/com/example/procure/service/PurchaseOrderService.java
src/main/resources/mapper/PurchaseOrderMapper.xml
src/main/resources/messages.properties
'@
.\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot $projectRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-ProjectRoot`（別名 `-SolutionRoot`）：**自分のSpring Bootリポジトリのルート**（例：`"C:\Work\my-spring-app"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **プロンプト1の回答を `Ctrl + C` でそのままコピー**して `-UseClipboard` で実行すると手入力不要です（個別 `.txt` 出力は `-SplitFiles`、巨大クラスの部分抜粋は `path:開始行-終了行`）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**：`$nominated | Set-Clipboard` 後に `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot "C:\Work\my-spring-app" -UseClipboard` を実行してください。

**実際の実行ログ（実測値）**：
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] src/main/java/com/example/procure/controller/PurchaseOrderController.java | 元コード: UTF-8 (No BOM) | 行数: 71 | 3.3 KB
  [02] src/main/java/com/example/procure/form/PurchaseOrderForm.java | 元コード: UTF-8 (No BOM) | 行数: 51 | 2.1 KB
  [03] src/main/resources/templates/purchase/entry.html | 元コード: UTF-8 (No BOM) | 行数: 41 | 2.0 KB
  [04] src/main/resources/static/js/purchase-entry.js | 元コード: UTF-8 (No BOM) | 行数: 26 | 1.3 KB
  [05] src/main/java/com/example/procure/service/PurchaseOrderService.java | 元コード: Shift-JIS (CP932) | 行数: 73 | 3.8 KB
  [06] src/main/resources/mapper/PurchaseOrderMapper.xml | 元コード: UTF-8 (No BOM) | 行数: 46 | 2.1 KB
  [07] src/main/resources/messages.properties | 元コード: UTF-8 (No BOM) | 行数: 6 | 0.6 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 16.2 KB (16,595 bytes)
```

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code>（16.2 KB）の重要箇所と行番号</summary>

```text
==== FILE: src/main/java/com/example/procure/controller/PurchaseOrderController.java (Encoding: UTF-8 (No BOM), Lines: 71) ====
L40:         if (bindingResult.hasErrors()) {
L41:             populateSelectLists(model);
L42:             return "purchase/entry";
L43:         }
L44:         String userRole = (String) session.getAttribute("LOGIN_ROLE");
L45:         try {
L46:             String message = purchaseOrderService.registerOrder(form, userRole);
L47:             model.addAttribute("successMessage", message);
L48:             populateSelectLists(model);
L49:         } catch (IllegalStateException ex) {
L50:             model.addAttribute("errorMessage", ex.getMessage());
L51:             return "purchase/entry";
L52:         }

==== FILE: src/main/resources/templates/purchase/entry.html (Encoding: UTF-8 (No BOM), Lines: 41) ====
L12:     <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
L13:         <input type="hidden" th:field="*{orderId}" />
L14:         <div>

==== FILE: src/main/java/com/example/procure/service/PurchaseOrderService.java (Encoding: Shift-JIS (CP932), Lines: 73) ====
L33:         if (!purchaseOrderMapper.existsSupplier(form.getSupplierCode())) {
L34:             throw new IllegalStateException("MSG_PO_E004: 指定された仕入先コードはマスタに存在しません。");
L35:         }
...
L41:         if (subtotal.compareTo(DISCOUNT_THRESHOLD) > 0) {
L42:             subtotal = subtotal.multiply(DISCOUNT_RATE).setScale(0, RoundingMode.DOWN);
L43:         }
...
L56:             int updated = purchaseOrderMapper.updateOrder(
L57:                 form.getOrderId(), form.getSupplierCode(), form.getOrderType(),
L58:                 unitPrice, form.getQuantity(), subtotal, status, form.getVersion());
L59:             if (updated == 0) {
L60:                 throw new IllegalStateException("MSG_PO_E005: 他のユーザーによって更新されています。再読み込みしてください。");
L61:             }

==== FILE: src/main/resources/mapper/PurchaseOrderMapper.xml (Encoding: UTF-8 (No BOM), Lines: 46) ====
L34:     <update id="updateOrder">
L35:         UPDATE T_PURCHASE_ORDER
...
L42:             VERSION = VERSION + 1
L43:         WHERE ORDER_ID = #{orderId}
L44:           AND VERSION = #{version}
L45:     </update>
```
</details>

---

## 4. Step 2：プロンプト2で「すべてを疑う4点突合」＆5区分判定

同じチャット欄に **`nominated_sources_utf8.txt`** を添付し（実務では画面キャプチャを **`Win + Shift + S` → `Ctrl + V`** で直貼り）、**プロンプト2**（[第5章](../docs/05_unit-test-4way-verification.md) 確定文言）を送信します。

**【シナリオ2】プロンプト2（添付：`nominated_sources_utf8.txt` ［＋実務では直貼り画面画像］）**
~~~text
指名されたソースファイルとエビデンス画像を添付しました。
先ほどの設計書・補足資料・単体テスト仕様書（抜粋）と突き合わせて検証してください。

【重要前提】
単体テスト仕様書自体（AI生成ケース含む）、テスト実施者の手順・前提データ理解、設計書の記述、ソースコードの「すべてに誤りや過剰品質の可能性がある」と疑ってゼロベースで検証してください。

対象ケースについて、1件ずつ以下の項目で表にまとめてください。
・ケースNo
・判定区分（①問題なし / ②テストケース・前提自体の誤り・過剰 / ③テスト実施ミス・エビデンス不備 / ④設計書間の矛盾・仕様要確認 / ⑤ソースの不具合）
・突合した根拠（設計書の記述、ソースのファイル名・該当処理、エビデンスの状態を突き合わせた理由）
・テスト担当者（またはPM）へそのまま返せるフィードバックコメント案

※判定にあたり追加で確認が必要な別ファイルがあれば、推測で進めずファイルパスを追加指名してください。
~~~

### Copilot から返ってくる 5区分（①〜⑤）判定結果表

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **SB-UT-001** | **① 妥当（問題なし）** | ・設計書業務ルール、`PurchaseOrderController.java` L46-L48、`PurchaseOrderService.java` L37-L65（`800 × 10 = 8,000円`、割引・承認閾値未満で `CONFIRMED`）、`messages.properties` L6（`MSG_PO_I001`）、画面表示および `T_PURCHASE_ORDER` DB結果がすべて一致。 | SB-UT-001 は画面表示・DB登録値ともに仕様・ソースと整合していることを確認しました。確認完了とします。 |
| **SB-UT-002** | **② テストケース・前提自体の誤り・過剰** | ・設計書項番3では発注区分は「プルダウン固定選択」であり、`entry.html` L24-L27 でも `<select id="orderType" th:field="*{orderType}">` で選択肢固定（`PurchaseOrderController.java` L64-L70 の `"1"`/`"2"`/`"3"` のみ）。画面上から100文字を手入力することは不可能な過剰品質ケース。 | SB-UT-002 は画面上（`entry.html` L24-L27）プルダウン固定で手入力できない項目に対する100文字超過テストのため、事前合意基準に基づき「単体テスト対象外（パラメータ改ざん観点が必要な場合は結合セキュリティテストへ移管）」としてクローズさせてください。 |
| **SB-UT-003** | **③ テスト実施ミス・エビデンス不備** | ・`PurchaseOrderService.java` L33-L35 および `PurchaseOrderMapper.xml` L7-L12 では、`M_SUPPLIER`（`ACTIVE_FLG = '1'`）に仕入先が存在しない場合に `MSG_PO_E004`（`messages.properties` L4）を返す正常仕様。<br>・`db_and_messages_excerpt.txt` の通りテストDBには `SUP-01`, `SUP-02` しか登録されておらず、`SUP-99` の事前データ未登録が原因。 | SB-UT-003 のエラーはプログラムの不具合ではなく、テスト用DBの `M_SUPPLIER` に `SUP-99` が未登録であることが原因です。`M_SUPPLIER` へ `SUP-99`（`ACTIVE_FLG='1'`）を投入するか、登録済みの `SUP-01` を指定して再テストをお願いします。 |
| **SB-UT-004** | **④ 設計書間の矛盾・仕様要確認** | ・`画面設計書_購買発注登録_v2.txt` では「1,000,000円超はすべて `PENDING`」とあるが、有効Q&A抜粋の **Q&A-15** では「`ROLE_APPROVER` は即時確定（`CONFIRMED`）」と合意されており、`PurchaseOrderService.java` L45-L49 は Q&A-15 通りに実装済み。テスト期待値が旧設計書ベースのため NG 判定になっている。 | SB-UT-004 について、本体設計書（すべて `PENDING`）と Q&A-15（`ROLE_APPROVER` は `CONFIRMED`）で記述が矛盾しています。現行ソース（`PurchaseOrderService.java` L45-L49）は Q&A-15 準拠で実装済みのため、Q&A-15 を正として設計書・テストケースの期待値を更新してよいか PM ご確認をお願いします。 |
| **SB-UT-005** | **⑤ ソースの不具合（要修正）** | ・① 設計書では小計 **100,000円以上** で5%割引だが、`PurchaseOrderService.java` L41 が `subtotal.compareTo(DISCOUNT_THRESHOLD) > 0` となっており、`100,000` ちょうどが含まれない（`>= 0` にすべき）。<br>・② 設計書項番4・DB（`DECIMAL(12,2)`）は小数2桁許可だが、`purchase-entry.js` L16 の `var priceRegex = /^\d+$/;` と `PurchaseOrderForm.java` L22 の `@Pattern(regexp = "^\\d+$")` が整数限定のため `1250.50` が弾かれる。 | SB-UT-005 はソース側の2点の不具合（①割引境界値 `compareTo > 0`、②画面JS・Form バリデーションの整数限定正規表現）を確認しました。境界値修正および小数2桁対応の最小差分修正を実施し、修正後に再テストします。 |
| **SB-UT-006** | **⑤ ソースの不具合（要修正）** | ・① `PurchaseOrderController.java` L49-L52 の `catch (IllegalStateException ex)` ブロックで `populateSelectLists(model);` を呼び忘れており、業務エラー再描画時に `orderTypes` が `model` に入らず `entry.html` L26 のプルダウン選択肢が消える。<br>・② `entry.html` L13 に `th:field="*{orderId}"` はあるが `th:field="*{version}"` の `hidden` が欠落しているため、更新送信時に `form.getVersion()` が `null` となり `PurchaseOrderMapper.xml` L44（`AND VERSION = #{version}`）が0件更新になって `PurchaseOrderService.java` L59-L61 で必ず `MSG_PO_E005` が発生する。 | SB-UT-006 はソース側の2点の不具合（①`PurchaseOrderController.java` L49-L52 の `populateSelectLists(model)` 呼び出し漏れ、②`entry.html` L13 付近の `*{version}` hidden 欠落）を確認しました。最小差分で修正し、エラー再描画と既存更新の両方を再テストします。 |

---

## 5. Step 3：プロンプト3で「⑤ソースの不具合」2件だけ最小差分修正＆デグレ点検

①〜④の4件は、上のフィードバックコメント案をそのまま返すだけで対応完了です。
**⑤ ソースの不具合** となった **`SB-UT-005`** と **`SB-UT-006`** についてのみ、同一スレッドで **プロンプト3**（[第5章](../docs/05_unit-test-4way-verification.md) 確定文言に技術スタックを明記）を送信します。

**【シナリオ2】プロンプト3**
~~~text
判定で「⑤ソースの不具合」となったケースNo.[SB-UT-005, SB-UT-006]について、既存の実装方針（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis）の作法を崩さずに修正する手順と、修正後のJavaコード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

### Copilot から返ってくる最小修正コード差分＆デグレ点検ポイント

#### 1. `SB-UT-005` の修正差分（境界値 `>= 0` ＋ 小数2桁許可）

**① `src/main/java/com/example/procure/service/PurchaseOrderService.java`（L40-L43）**
```java
// 【変更前】
        // 仕様：小計 100,000円以上はボリューム割引（5%引）
        if (subtotal.compareTo(DISCOUNT_THRESHOLD) > 0) {
            subtotal = subtotal.multiply(DISCOUNT_RATE).setScale(0, RoundingMode.DOWN);
        }

// 【変更後】100,000円ちょうどを含むよう >= 0 に変更（Shift-JIS保存維持に注意）
        // 仕様：小計 100,000円以上はボリューム割引（5%引）
        if (subtotal.compareTo(DISCOUNT_THRESHOLD) >= 0) {
            subtotal = subtotal.multiply(DISCOUNT_RATE).setScale(0, RoundingMode.DOWN);
        }
```

**② `src/main/java/com/example/procure/form/PurchaseOrderForm.java`（L21-L23）**
```java
// 【変更前】
    @NotBlank(message = "{MSG_PO_E003}")
    @Pattern(regexp = "^\\d+$", message = "{MSG_PO_E003}")
    private String unitPriceInput;

// 【変更後】正の数値・小数2桁まで許可
    @NotBlank(message = "{MSG_PO_E003}")
    @Pattern(regexp = "^\\d+(\\.\\d{1,2})?$", message = "{MSG_PO_E003}")
    private String unitPriceInput;
```

**③ `src/main/resources/static/js/purchase-entry.js`（L16-L20）**
```javascript
// 【変更前】
    var priceRegex = /^\d+$/;
    if (!priceRegex.test(unitPrice)) {
        alert("単価は正の整数で入力してください。");
        return false;
    }

// 【変更後】Form側の @Pattern と一致させる（小数2桁まで許可）
    var priceRegex = /^\d+(\.\d{1,2})?$/;
    if (!priceRegex.test(unitPrice)) {
        alert("単価は正の数値（小数2桁まで）で入力してください。");
        return false;
    }
```

#### 2. `SB-UT-006` の修正差分（業務エラー再描画＋`version` hidden 追加）

**① `src/main/java/com/example/procure/controller/PurchaseOrderController.java`（L49-L52）**
```java
// 【変更前】
        } catch (IllegalStateException ex) {
            model.addAttribute("errorMessage", ex.getMessage());
            return "purchase/entry";
        }

// 【変更後】既存の private ヘルパー populateSelectLists(model) を1行追加
        } catch (IllegalStateException ex) {
            model.addAttribute("errorMessage", ex.getMessage());
            populateSelectLists(model);
            return "purchase/entry";
        }
```

**② `src/main/resources/templates/purchase/entry.html`（L12-L14）**
```html
<!-- 【変更前】 -->
    <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
        <input type="hidden" th:field="*{orderId}" />

<!-- 【変更後】*{version} の hidden フィールドを1行追加 -->
    <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
        <input type="hidden" th:field="*{orderId}" />
        <input type="hidden" th:field="*{version}" />
```

#### 3. デグレが起きやすい注意点・確認ポイント
- **割引境界値の3点テスト**：`99,999円`（割引なし）、`100,000円`（5%引 → `95,000円`）、`100,001円`（5%引・切り捨て → `95,000円`）をセットで確認する。
- **小数単価の0円・3桁入力**：`0` や `0.00` を弾く仕様か確認が必要であれば別途業務確認（今回の正規表現は正の数値仕様に準拠）、および `1250.555`（小数3桁）がJSとFormの両方で弾かれることを確認する。
- **業務エラー再描画後の入力値保持**：`catch` ブロックで `populateSelectLists(model)` を呼んだ後、選択していた `orderType` が `th:field="*{orderType}"` により再選択状態で維持されるか確認する。
- **`Shift-JIS` エンコーディング維持**：`PurchaseOrderService.java` を編集保存する際、IDEやエディタの文字コード設定が変わってコメント文字化け・ビルドエラーにならないよう元のエンコーディング（CP932）を保つ。

---

**次のステップ**：結合テスト・運用保守で発生する **MyBatis OGNL の罠・`@Transactional` 未ロールバック** と、「AIによるお節介リファクタリング（勝手に JPA/Hibernate 書換や REST/SPA 化）」を防ぐ手順は、[33：シナリオ3 不具合調査・最小修正](33_springboot_scenario3_bug_investigation.md) へ進んでください。

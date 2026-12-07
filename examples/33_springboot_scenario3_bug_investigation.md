# 【Java / Spring Boot 実践】シナリオ3：ファイル指名型の不具合調査と最小差分修正（`ProcureFlow.Boot`）

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md) ｜ [第6章（シナリオ3本編）](../docs/06_targeted-bug-investigation.md)
>
> **Java / Spring Boot シリーズ**：[30：オンボーディング＆練習キット](30_springboot_onboarding.md) ｜ [31：シナリオ1 逆引き設計書精査](31_springboot_scenario1_reverse_design.md) ｜ [32：シナリオ2 単体テスト4点突合](32_springboot_scenario2_unit_test_4way.md) ｜ **33：シナリオ3（本ページ）**

---

## 1. このページで体験すること

[30：オンボーディング＆練習キット](30_springboot_onboarding.md) で作成した `ProcureFlow.Boot`（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis）と `00_ソース解析レポート.md` を使い、結合テスト・運用保守で報告された **3件の不具合（`s3_bug_report.txt`）** を、**S3-1（`*Mapper.xml` 省略厳禁のソース指名）→ UTF-8変換（`.yml` 自動マスク確認）→ S3-2（行単位実行トレース）→ S3-3（お節介リファクタリング禁止の最小差分修正＆横展開チェック）** の手順で解決します。

```mermaid
flowchart LR
    S31["Step 1：事象整理＆指名 (S3-1)\n00_ソース解析レポート.md +\ns3_bug_report.txt\n→ *Mapper.xml 省略厳禁で7ファイル指名"]
    CONV["Step 1.5：UTF-8変換＆自動マスク\nConvert-SourceToUtf8Text.ps1\n→ nominated_sources_utf8.txt\n(16.4 KB / yml機密自動マスク)"]
    S32["Step 2：行単位実行トレース (S3-2)\nOGNL char罠 / populateSelectLists漏れ /\nversion hidden欠落 / @Transactional仕様を特定"]
    S33["Step 3：最小差分修正＆横展開 (S3-3)\n❌ JPA書換・REST/SPA化を禁止\n✅ Spring MVC + Thymeleaf + MyBatis\n厳守で最小修正＋呼出元検索"]

    S31 --> CONV --> S32 --> S33
```

---

## 2. Step 1：不具合報告の確認とプロンプト S3-1（`*Mapper.xml` 省略厳禁指名）

### 2-1. 今回調査する不具合報告（`s3_bug_report.txt`）

```text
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
```

### 2-2. Copilot で新規チャットを開き、プロンプト S3-1 を送信する

Web版 M365 Copilot Chat（**Think Deeper ON**）で新しいスレッドを開き、`00_ソース解析レポート.md` と `s3_bug_report.txt` を添付して **プロンプト S3-1**（[第6章](../docs/06_targeted-bug-investigation.md) 確定文言に Spring Boot 用の指名指定注記を添えたもの）を送信します。

> **Spring Boot + MyBatis 調査の最重要ポイント**：AIに任せると `*Mapper.java` だけ指名して SQL 本体がある **`*Mapper.xml` を抜かしがち** です。必ず **「`*Mapper.xml` 省略厳禁」** を明示してください（詳細観点は [第3章](../docs/03_architecture-playbook.md) 参照）。

**【シナリオ3】プロンプト1（S3-1）**
~~~text
発生している不具合の原因調査を行います。
添付した『00_ソース解析レポート.md』、事象・再現手順メモ、エラー画面キャプチャを読み込み、以下の2点を出力してください。

1. 現時点で想定される原因仮説の切り分け（①画面UI・JS・Thymeleaf層 / ②業務ロジック・状態引き継ぎ・トランザクション層 / ③共通基盤・MyBatis・DB・文字コード層 / ④マスタデータ・環境設定・古い資材などの非コード要因）
2. 原因を特定するために全文を読み込むべきソースコードのファイルパス一覧（対象画面一式に加え、Form / Service / *Mapper.java / *Mapper.xml（省略厳禁）/ application.yml / .properties も含め、優先度順で最大5〜8ファイル程度）

※Spring Boot（Spring MVC + Thymeleaf + MyBatis）の場合は「Controller + Form + Thymeleaf HTML + Service + *Mapper.java + *Mapper.xml（省略厳禁）」をセットで候補に含めてください。
※この時点では推測で原因や修正コードを断定せず、指名ファイルごとの確認観点のみを出してください。
~~~

### 2-3. Copilot から返ってくる S3-1 回答例

> **1. 現時点で想定される原因仮説の切り分け**
> - **①画面UI・Thymeleaf層（事象②）**：エラー再描画時のモデル属性（`orderTypes`）再設定漏れ、および更新フォーム内の `version` hidden 項目欠落。
> - **②業務ロジック・トランザクション層（事象②③）**：`@Transactional` のロールバック対象例外（`rollbackFor` 未指定による検査例外 `IOException` スルー）、楽観排他 `version` の引き継ぎ不備。
> - **③MyBatis・DB・設定層（事象①③）**：`PurchaseOrderMapper.xml` の `<if test="...">` における OGNL 評価不一致、`application.yml` の設定・マッパー配置。
> - **④非コード要因（事象①②）**：`T_PURCHASE_ORDER` のテストデータ偏り、別セッションによる実更新の有無（実コード確認前に前提データも要確認）。
>
> **2. 原因特定のため全文を読み込むべきソースコード一覧（7ファイル）**
> 1. `src/main/resources/mapper/PurchaseOrderMapper.xml`（※省略厳禁：`<select id="searchOrders">` の動的SQL条件と `<update id="updateOrder">` の `VERSION` 条件確認）
> 2. `src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java`（`@Param` 名称と引数型確認）
> 3. `src/main/java/com/example/procure/service/PurchaseOrderService.java`（`@Transactional` 属性、`searchOrders`、`updateOrder` 呼び出し、`exportOrderJournal` 例外型確認）
> 4. `src/main/java/com/example/procure/controller/PurchaseOrderController.java`（業務エラー `catch` 内の `populateSelectLists(model)` 有無、`searchOrders` 処理）
> 5. `src/main/resources/templates/purchase/entry.html`（`<select>` 描画と `*{version}` hidden フィールド有無）
> 6. `src/main/java/com/example/procure/form/PurchaseOrderForm.java`（`version` フィールド定義確認）
> 7. `src/main/resources/application.yml`（MyBatis・トランザクション設定確認）

---

## 3. Step 1.5：指名7ファイルを UTF-8 変換（`Convert-SourceToUtf8Text.ps1`）

[`../scripts/Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を実行します。今回は **`application.yml`** も含まれていますが、既定で `-MaskSecrets $true` が有効なため、**DBパスワードは自動で `***MASKED***` に置換**され、安全に Copilot へ添付できます。

```powershell
$projectRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot'
$nominated = @'
src/main/java/com/example/procure/controller/PurchaseOrderController.java
src/main/java/com/example/procure/form/PurchaseOrderForm.java
src/main/resources/templates/purchase/entry.html
src/main/java/com/example/procure/service/PurchaseOrderService.java
src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java
src/main/resources/mapper/PurchaseOrderMapper.xml
src/main/resources/application.yml
'@
.\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot $projectRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-ProjectRoot`（別名 `-SolutionRoot`）：**自分のSpring Bootリポジトリのルート**（例：`"C:\Work\my-spring-app"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **S3-1 の回答を `Ctrl + C` でそのままコピー**して `-UseClipboard` で実行するのが最速です（`application.yml` / `.properties` を含めても既定 `-MaskSecrets $true` でパスワード等は自動マスクされます）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**：`$nominated | Set-Clipboard` 後に `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot "C:\Work\my-spring-app" -UseClipboard` を実行してください。

**実際の実行ログ（実測値）**：
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] src/main/java/com/example/procure/controller/PurchaseOrderController.java | 元コード: UTF-8 (No BOM) | 行数: 71 | 3.3 KB
  [02] src/main/java/com/example/procure/form/PurchaseOrderForm.java | 元コード: UTF-8 (No BOM) | 行数: 51 | 2.1 KB
  [03] src/main/resources/templates/purchase/entry.html | 元コード: UTF-8 (No BOM) | 行数: 41 | 2.0 KB
  [04] src/main/java/com/example/procure/service/PurchaseOrderService.java | 元コード: Shift-JIS (CP932) | 行数: 73 | 3.8 KB
  [05] src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java | 元コード: UTF-8 (No BOM) | 行数: 35 | 1.6 KB
  [06] src/main/resources/mapper/PurchaseOrderMapper.xml | 元コード: UTF-8 (No BOM) | 行数: 46 | 2.1 KB
  [07] src/main/resources/application.yml | 元コード: UTF-8 (No BOM) | 行数: 10 | 0.4 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 16.4 KB (16,758 bytes)
```

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code>（16.4 KB）の重要箇所と <code>application.yml</code> 自動マスク結果</summary>

```text
==== FILE: src/main/java/com/example/procure/service/PurchaseOrderService.java (Encoding: Shift-JIS (CP932), Lines: 73) ====
L31:     @Transactional
L32:     public String registerOrder(PurchaseOrderForm form, String userRole) throws IOException {
...
L64:         exportOrderJournal(form.getOrderNo(), subtotal);
L65:         return "MSG_PO_I001: 発注を登録しました（確定金額: " + subtotal.toPlainString() + "円 / 状態: " + status + "）";
L66:     }
L67: 
L68:     private void exportOrderJournal(String orderNo, BigDecimal totalAmount) throws IOException {
L69:         if ("ERR-IO".equals(orderNo)) {
L70:             throw new IOException("監査ログ出力先ディスクへの書き込みに失敗しました。");
L71:         }
L72:     }

==== FILE: src/main/resources/mapper/PurchaseOrderMapper.xml (Encoding: UTF-8 (No BOM), Lines: 46) ====
L14:     <select id="searchOrders" resultType="map">
L15:         SELECT ORDER_ID, ORDER_NO, SUPPLIER_CODE, ORDER_TYPE, UNIT_PRICE, QUANTITY, TOTAL_AMOUNT, STATUS, VERSION
L16:         FROM T_PURCHASE_ORDER
L17:         WHERE 1 = 1
L18:         <if test="orderType == '1'">
L19:             AND ORDER_TYPE = '1'
L20:         </if>
L21:         <if test="orderType == '2'">
L22:             AND ORDER_TYPE = '2'
L23:         </if>
L24:         ORDER BY ORDER_ID DESC
L25:     </select>

==== FILE: src/main/resources/application.yml (Encoding: UTF-8 (No BOM), Lines: 10, Secrets: Masked) ====
L1: spring:
L2:   datasource:
L3:     url: jdbc:postgresql://db-procure.internal:5432/procuredb
L4:     username: procure_app
L5:     password: ***MASKED***
L6:   thymeleaf:
L7:     cache: false
L9: mybatis:
L10:   mapper-locations: classpath:mapper/*.xml
```
</details>

---

## 4. Step 2：プロンプト S3-2 で行単位の実行トレース＆根本原因特定

同じチャット欄に **`nominated_sources_utf8.txt`** を添付し、**プロンプト S3-2**（[第6章](../docs/06_targeted-bug-investigation.md) 確定文言）を送信します。

**【シナリオ3】プロンプト2（S3-2）（添付：`nominated_sources_utf8.txt`）**
~~~text
指名されたソースファイルを添付しました。
再現手順・エラー画面の状態とソースコードの実行経路を行単位でトレースし、以下の3点を出力してください。

1. 根本原因の判定（①ソースコードの不具合 / ②前提マスタデータ・環境設定・資材差異 / ③設計仕様自体の未定義・矛盾）
2. 原因箇所の実行トレースと根拠（該当ファイル名、行番号 Lxx、変数の値・状態遷移、なぜ特定操作で不具合が起きるかのメカニズム）
3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無

※ストアドプロシージャ（.sql）や呼び出し元クラスなど追加で読むべきファイルがあれば、推測で補完せずファイルパスを追加指名してください。
~~~

### Copilot から返ってくる S3-2 行単位実行トレース結果

> **1. 根本原因の判定**
> - 事象①・②・③はいずれも **「① ソースコードの不具合」** と特定されました。
>
> **2. 原因箇所の実行トレースと根拠**
> - **事象①（発注区分 `'1'` 検索で絞り込まれない）**：
>   1. `PurchaseOrderController.java` L57-L58：`orderType = "1"`（`java.lang.String`）を `purchaseOrderService.searchOrders(orderType)` へ渡す。
>   2. `PurchaseOrderService.java` L27-L29 → `PurchaseOrderMapper.java` L15：同じく `String` 型 `"1"` のまま MyBatis へ渡す。
>   3. **`PurchaseOrderMapper.xml` L18 & L21**：`<if test="orderType == '1'">` と記述されている。MyBatis の式評価（OGNL）では、シングルクォートの1文字リテラル `'1'` は **`java.lang.Character`** として解釈されるため、`String("1").equals(Character('1'))` が **`false`** になる。結果として `AND ORDER_TYPE = '1'` が付与されず、`WHERE 1 = 1` のまま全件返却される。
> - **事象②（業務エラー再描画時プルダウン消失＆更新時排他エラー `MSG_PO_E005`）**：
>   1. **`PurchaseOrderController.java` L49-L52**：`BindingResult` 検証エラー時（L40-L43）は L41 で `populateSelectLists(model);` を呼んでいるが、業務エラー `catch (IllegalStateException ex)` 側（L49-L52）で `populateSelectLists(model);` を呼び忘れている。そのため `model` に `orderTypes` が入らず、`entry.html` L26 の `th:each="item : ${orderTypes}"` が空振りしてプルダウン選択肢が消失する。
>   2. **`entry.html` L13**：`<input type="hidden" th:field="*{orderId}" />` のみが存在し、`*{version}` の `hidden` 入力が欠落している。そのため更新送信時に `form.getVersion()` が `null` となり、`PurchaseOrderService.java` L56-L61 → `PurchaseOrderMapper.xml` L44 `AND VERSION = #{version}` が `VERSION = NULL` 比較になって更新件数 `0` 件となり、必ず `MSG_PO_E005` が発生する。
> - **事象③（`IOException` 発生時に DB 登録がロールバックされない）**：
>   1. **`PurchaseOrderService.java` L31-L32**：`@Transactional` に `rollbackFor` 属性が未指定。Spring の `@Transactional` は既定で非検査例外（`RuntimeException` / `Error`）のみをロールバック対象とする。
>   2. 同 L52 で `purchaseOrderMapper.insertOrder(...)` を実行した後、L64 で呼ぶ `exportOrderJournal(...)`（L68-L72）が検査例外 **`IOException`** を送出する。
>   3. この `IOException` が L32 `throws IOException` からプロキシ境界を抜けても、Spring トランザクションマネージャはロールバックを行わず、`T_PURCHASE_ORDER` への `INSERT` がそのままコミットされてしまう。
>
> **3. 同一ファイル内・類似バグの横展開箇所**
> - `PurchaseOrderMapper.xml` **L21**：`<if test="orderType == '2'">` も同様に OGNL の `char` 比較罠に陥っており、`'2'`（緊急発注）検索でも同じ不具合が起きる。さらに `'3'`（分納発注）の分岐自体も存在しない（あるいは `#{orderType}` バインドへの統一が必要）。

---

## 5. Step 3：プロンプト S3-3 で最小差分修正（❌NG お節介リファクタ vs ✅OK 最小差分）

ここで制約なしで「直して」と頼むと、AIは **「MyBatis の XML をやめて Spring Data JPA / Hibernate に書き換える」「Thymeleaf をやめて REST API + React/SPA 化する」「WebFlux / Lombok を勝手に導入する」** といった破壊的提案を出してきます。
**プロンプト S3-3**（[第6章](../docs/06_targeted-bug-investigation.md) 確定文言に Spring Boot 制約を明記）でこれを完全に封じます。

**【シナリオ3】プロンプト3（S3-3）**
~~~text
特定されたソース不具合について、以下の【既存アーキテクチャ厳守ルール】に従って最小差分の修正案を作成してください。

【既存アーキテクチャ厳守ルール（絶対遵守）】
1. 現行ターゲットフレームワーク（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis）でそのままコンパイル・実行可能な構文のみを使用すること（勝手に WebFlux 化や全面的な非同期化を持ち込まない）。
2. 新規依存ライブラリ（Spring Data JPA / Hibernate / QueryDSL / Lombok 等）の追加、REST API + SPA への画面方式変更、クラス分割などのリファクタリングは一切行わないこと。
3. 既存の実装作法（コンストラクタDI、Controller + Form + Thymeleaf HTML + Service + @Mapper / *Mapper.xml、@Transactional、messages.properties 参照）を100%踏襲し、変更行数を最小限に抑えること。

【出力項目】
1. 修正方針サマリ（既存構造を壊さず最小リスクで直すポイント）
2. ファイル別の修正コード差分（該当行番号の目安と「変更前」「変更後」が明確に比較できる形式）
3. デグレ防止・横展開影響チェックリスト
   ・Spring MVC + Thymeleaf の場合：エラー再描画時の populateSelectLists(model) 再設定、hidden 項目の保持、JS と Bean Validation の二重検証整合
   ・MyBatis の場合：OGNL の '1'（char）vs '1'.toString() / &quot;1&quot;（String）評価一致、他 Mapper.xml での類似条件有無
   ・@Transactional / Service を変更した場合：呼び出し元の他画面・バッチへの影響と再テストすべき観点
~~~

---

### 5-1. ❌ NG修正例（制約なしで頼んだ場合の「お節介リファクタリング事故」）

```java
// ❌ 現場の Spring MVC + Thymeleaf + MyBatis 構成を勝手に破壊する提案
// ・存在しない Spring Data JPA Entity / JpaRepository に全面書換（pom.xml にない・DBマッピング不一致）
// ・@Controller + Thymeleaf を勝手に @RestController（REST/SPA化）へ変更し画面遷移不能
// ・勝手な @RequiredArgsConstructor (Lombok) 導入でコンパイルエラー
@RestController
@RequestMapping("/api/purchase")
@RequiredArgsConstructor
public class PurchaseOrderApiController {
    private final PurchaseOrderJpaRepository jpaRepository; // ← MyBatis 資産を全否定
    // ...
}
```
> **なぜ事故になるか**：`ProcureFlow.Boot` は **Spring MVC + Thymeleaf + MyBatis** で統一されており、画面遷移もサーバーサイドHTML描画前提です。JPA/Hibernate や REST/SPA へ勝手に書き換えるとビルドすら通らず、レビュー全差し戻しになります。

---

### 5-2. ✅ OK最小差分修正例（S3-3適用：Spring MVC + Thymeleaf + MyBatis 厳守）

#### ① 事象①の最小修正：`src/main/resources/mapper/PurchaseOrderMapper.xml`（L14-L25）

```xml
<!-- 【変更前】シングルクォート '1' / '2' が OGNL で char 評価され、String 型 orderType と一致しない -->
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

<!-- 【変更後】.toString()（または &quot;1&quot; / パラメータバインド）で文字列比較・分納 '3' も含め安全に統一 -->
    <select id="searchOrders" resultType="map">
        SELECT ORDER_ID, ORDER_NO, SUPPLIER_CODE, ORDER_TYPE, UNIT_PRICE, QUANTITY, TOTAL_AMOUNT, STATUS, VERSION
        FROM T_PURCHASE_ORDER
        WHERE 1 = 1
        <if test="orderType != null and orderType != ''">
            AND ORDER_TYPE = #{orderType}
        </if>
        ORDER BY ORDER_ID DESC
    </select>
```
> ※ もし業務上 `orderType == '1'` のときだけ特殊条件を付けたい場合でも、必ず `<if test='orderType == "1"'>` または `<if test="orderType == '1'.toString()">` と記述して `String` として比較させます。

#### ② 事象②の最小修正：`PurchaseOrderController.java`（L49-L52）＆ `entry.html`（L13）

**`src/main/java/com/example/procure/controller/PurchaseOrderController.java`（L49-L52）**
```java
// 【変更前】
        } catch (IllegalStateException ex) {
            model.addAttribute("errorMessage", ex.getMessage());
            return "purchase/entry";
        }

// 【変更後】既存の populateSelectLists(model) を1行追加するのみ
        } catch (IllegalStateException ex) {
            model.addAttribute("errorMessage", ex.getMessage());
            populateSelectLists(model);
            return "purchase/entry";
        }
```

**`src/main/resources/templates/purchase/entry.html`（L12-L14）**
```html
<!-- 【変更前】 -->
    <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
        <input type="hidden" th:field="*{orderId}" />

<!-- 【変更後】*{version} の hidden を1行追加するのみ -->
    <form id="purchaseEntryForm" th:action="@{/purchase/entry}" th:object="${form}" method="post" onsubmit="return validatePurchaseForm();">
        <input type="hidden" th:field="*{orderId}" />
        <input type="hidden" th:field="*{version}" />
```

#### ③ 事象③の最小修正：`src/main/java/com/example/procure/service/PurchaseOrderService.java`（L31-L32）

```java
// 【変更前】既定では RuntimeException / Error のみロールバックされ、IOException でロールバックされない
    @Transactional
    public String registerOrder(PurchaseOrderForm form, String userRole) throws IOException {

// 【変更後】rollbackFor = Exception.class を明示追加する1行修正（Shift-JIS保存維持に注意）
    @Transactional(rollbackFor = Exception.class)
    public String registerOrder(PurchaseOrderForm form, String userRole) throws IOException {
```

---

### 5-3. 横展開・デグレ防止チェックリスト（適用前10秒確認）

修正を適用したら、類似バグと呼び出し元への影響を PowerShell 5.1 の読み取り専用検索で確認してから再テストします。

```powershell
# 1. 他 Mapper.xml に同じ OGNL 1文字比較罠（== '1' 等）がないか横展開検索
$projectRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot'
Get-ChildItem -Path $projectRoot -Recurse -Include *Mapper.xml |
    Select-String -Pattern "==\s*'[0-9A-Za-z]'" |
    Format-Table Path, LineNumber, Line -AutoSize

# 2. PurchaseOrderService / PurchaseOrderMapper の呼び出し元画面・バッチを全抽出
Get-ChildItem -Path $projectRoot -Recurse -Include *.java,*.html,*.xml |
    Where-Object { $_.FullName -notmatch '\\(target|build|\.gradle|\.git)\\' } |
    Select-String -Pattern "registerOrder|searchOrders|updateOrder" |
    Format-Table Path, LineNumber, Line -AutoSize
```

- [ ] **MyBatis 検索**：`orderType` が空（全件）、`'1'`（通常発注）、`'2'`（緊急発注）、`'3'`（分納発注）それぞれで意図通り絞り込まれること。
- [ ] **業務エラー再描画＋更新**：`SUP-99` で `MSG_PO_E004` を出した後の画面でプルダウン3択が維持され、既存発注（`orderId=1, version=1`）の更新が成功し `VERSION` が `2` に上がる（かつ他者が先に更新済みなら `MSG_PO_E005` が出る）こと。
- [ ] **トランザクションロールバック**：`orderNo = "ERR-IO"` で `IOException` が発生した際、`T_PURCHASE_ORDER` を `SELECT` してレコードが残っていない（ロールバックされている）こと。

---

**お片付け**：すべての練習が終わったら、[30：オンボーディング＆練習キット](30_springboot_onboarding.md) 記載の1行コマンドでデスクトップの練習フォルダを削除できます。
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow') -Recurse -Force
```

# 【Java / Spring Boot 実践】シナリオ1：逆引き詳細設計書・チェックシートの一括精査（`ProcureFlow.Boot`）

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md) ｜ [第4章（シナリオ1本編）](../docs/04_reverse-design-verification.md)
>
> **Java / Spring Boot シリーズ**：[30：オンボーディング＆練習キット](30_springboot_onboarding.md) ｜ **31：シナリオ1（本ページ）** ｜ [32：シナリオ2 単体テスト4点突合](32_springboot_scenario2_unit_test_4way.md) ｜ [33：シナリオ3 不具合調査・最小修正](33_springboot_scenario3_bug_investigation.md)

---

## 1. このページで体験すること

上流PMや別チームが高性能AIで生成した **「不整合チェックシート（`SB-CHK-01`〜`SB-CHK-06`）」** を受け取った想定で、Web版 Microsoft 365 Copilot Chat（**Think Deeper** モード）を使い、**3区分（区分A / 区分B / 区分C［C-1〜C-3］）** へ根拠付きで一括仕分けし、PMへそのまま返却できる回答表を作成するエンドツーエンド実践例です。

- **前提準備**：[30：オンボーディング＆練習キット](30_springboot_onboarding.md) で作成したデスクトップの `ai_playbook_practice\30_springboot_ProcureFlow` と、`00_ソース解析レポート.md` をそのまま使用します。
- **仕様の優先順位（[第4章](../docs/04_reverse-design-verification.md) 準拠）**：**有効な Q&A 合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し除外） ＞ 逆引き詳細設計書／チェックシート**

```mermaid
flowchart LR
    P1["Step 1：4資料を添付\n(00_ソース解析レポート.md /\n画面設計書 / Q&A抜粋 /\ns1_reverse_check_sheet.txt)\n→ プロンプト S1-1"]
    CONV["Step 2：指名6ファイルを変換\nConvert-SourceToUtf8Text.ps1\n→ nominated_sources_utf8.txt\n(15.5 KB / Lxx付与)"]
    P2["Step 3：実コード突合\nプロンプト S1-2 送信\n→ 3区分 (A/B/C) 仕分け＆\nPM回答案テーブル生成"]
    ACT["人間の承認 (Yes/No)\n区分C(4件)・区分B(1件)は即返却\n区分A(1件: SB-CHK-06)のみ修正へ"]

    P1 --> CONV --> P2 --> ACT
```

---

## 2. Step 1：投入資料の確認とプロンプト S1-1（一次判定＋ソース指名）

### 2-1. 今回精査するチェックシート抜粋（`s1_reverse_check_sheet.txt`）

練習キットで作成された `s1_reverse_check_sheet.txt` には、上流AIから以下の **6件** の指摘が来ています（`画面設計書_購買発注登録_v2.txt` と `qa_agreed_excerpt.txt` も同時に使います）。

```text
[対象ファイル名: AI逆引き_不整合チェックシート_ProcureFlow_v1.0.xlsx / 抜粋: SB-CHK-01〜SB-CHK-06 / 受領日: 2026-06-15]
項番	対象画面	上流AIからの指摘内容（原文）
SB-CHK-01	購買・発注登録	画面設計書（項番1）の項目名は「発注No」だが、entry.html のラベルでは「発注番号」と表記されており不一致。
SB-CHK-02	購買・発注登録	画面設計書（項番6）に「旧FAX送信フラグ（oldFaxSendFlg）」の記載があるが、entry.html および T_PURCHASE_ORDER 登録SQLに実装が見当たらない。
SB-CHK-03	購買・発注登録	発注区分（orderType）に対して100文字超やSQL記号をPOSTされた場合の多段サニタイズ処理が欠如している。またSpring MVCをWebFluxへ非同期リアクティブ化すべき。
SB-CHK-04	購買・発注登録	逆引き詳細設計書 §4.1 にある外部承認基盤連携メソッド「ApprovalWorkflowClient.requestExternalApprove()」の呼び出しが PurchaseOrderService.java に実装されていない。
SB-CHK-05	購買・発注登録	画面設計書（第2版）では「100万円超はすべて承認待ち（PENDING）」とあるが、現行実装では ROLE_APPROVER 時に即時確定（CONFIRMED）となっており設計書と不整合。
SB-CHK-06	購買・発注登録	小計100,000円以上で5%割引の仕様だがちょうど100,000円で割引されず、さらに DB(DECIMAL(12,2)) 許可の小数単価（例: 1250.50）が画面JSとForm検証で登録できない。
```

### 2-2. Copilot で新規チャットを開き、プロンプト S1-1 を送信する

Web版 M365 Copilot Chat（**Think Deeper ON**）で新しいスレッドを開き、以下の **4ファイル**（まだソースコード本体は添付しません）を添付して **プロンプト S1-1**（[第4章](../docs/04_reverse-design-verification.md) 確定文言）を送信します。

- `00_ソース解析レポート.md`（Step 0 で保存したもの）
- `画面設計書_購買発注登録_v2.txt`
- `qa_agreed_excerpt.txt`
- `s1_reverse_check_sheet.txt`

**【シナリオ1】プロンプト1（S1-1）**
~~~text
上流（または別AI）で作成された「逆引き詳細設計書／不整合チェックシート」の妥当性を精査します。
添付した『00_ソース解析レポート.md』、原本の画面設計書、仕様確認シート・Q&A合意抜粋、および精査対象ドキュメント（抜粋）を読み込み、以下の2点を出力してください。

【前提ルール】
・仕様の優先順位は「有効なQ&A合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し等の廃止記述は除外） ＞ 逆引き詳細設計書」とします。
・逆引き詳細設計書やチェックシート自体にも、AIの推測補完（ハルシネーション）、Q&A見落とし、実害のない表記ブレが含まれている前提で扱ってください。

1. ドキュメント間の照合だけで一次判定できる項目の一覧（Q&A合意の本体未反映候補、明らかな表記ブレ・取消線誤読候補）
2. 実質的な仕様不整合の有無や、逆引き記述の真偽を裏取りするために全文を読み込むべきソースコードのファイルパス一覧（画面層だけでなく呼び出し先のViewModel / Logic / DAO / 共通基盤 / .resx も含め、優先度順で最大5〜8ファイル程度）

※この時点では推測でコード不具合と断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### 2-3. Copilot から返ってくる S1-1 回答例

> **1. ドキュメント間の照合だけで一次判定できる候補**
> - **SB-CHK-01**：原本画面設計書（項番1「発注No」）と画面ラベル（「発注番号」）の表記揺れであり、`C-1: 表記ブレ` 候補。
> - **SB-CHK-02**：原本画面設計書（項番6）に `[赤字取消線・廃止済み]` と明記されており、さらに **Q&A-12** でも「完全廃止・実装不要」と合意済み。取消線誤読による `C-1` 候補。
> - **SB-CHK-03**：**Q&A-18** にて「社内イントラ前提・Spring MVC 構成踏襲・WebFlux 化や過剰サニタイズ不要」と明文化済み。`C-2: 過剰品質` 候補。
> - **SB-CHK-04**：`00_ソース解析レポート.md` 上に `ApprovalWorkflowClient` クラスの記載が一切見当たらない。実コードを確認のうえ `C-3: AI逆引きハルシネーション疑い` として裏取りが必要。
> - **SB-CHK-05**：有効な **Q&A-15** にて「`ROLE_APPROVER` のみ 100万円超でも即時確定（`CONFIRMED`）」と合意済み。実コードが Q&A-15 通りなら `区分B（設計書未反映）` 候補。
>
> **2. 裏取りのために全文を読み込むべきソースコード一覧（優先度順・6ファイル）**
> 1. `src/main/java/com/example/procure/service/PurchaseOrderService.java`（確認観点：`ApprovalWorkflowClient` 呼び出し有無、`ROLE_APPROVER` 判定、100,000円割引境界値）
> 2. `src/main/java/com/example/procure/controller/PurchaseOrderController.java`（確認観点：`LOGIN_ROLE` の受け渡し、`populateSelectLists` による選択肢供給）
> 3. `src/main/java/com/example/procure/form/PurchaseOrderForm.java`（確認観点：`orderNo` 定義、`unitPriceInput` の `@Pattern` 正規表現）
> 4. `src/main/resources/templates/purchase/entry.html`（確認観点：`発注番号` ラベル、`orderType` の `<select>` 制御、廃止項目の有無）
> 5. `src/main/resources/static/js/purchase-entry.js`（確認観点：`validatePurchaseForm()` の単価正規表現）
> 6. `src/main/resources/mapper/PurchaseOrderMapper.xml`（確認観点：SQLのパラメータ化（`#{...}`）、廃止カラムや外部連携痕跡の有無）

---

## 3. Step 2：指名された6ファイルを UTF-8 変換（`Convert-SourceToUtf8Text.ps1`）

`PurchaseOrderService.java` は **Shift-JIS（CP932）** で保存されているため、そのまま添付せず [`../scripts/Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で **行番号付き・BOMなしUTF-8 の 1ファイル（`nominated_sources_utf8.txt`）** に変換します。

```powershell
# PowerShell 5.1 で指名6ファイルを結合変換（デスクトップに nominated_sources_utf8.txt を出力）
$projectRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\30_springboot_ProcureFlow\ProcureFlow.Boot'
$nominated = @'
src/main/java/com/example/procure/controller/PurchaseOrderController.java
src/main/java/com/example/procure/form/PurchaseOrderForm.java
src/main/resources/templates/purchase/entry.html
src/main/resources/static/js/purchase-entry.js
src/main/java/com/example/procure/service/PurchaseOrderService.java
src/main/resources/mapper/PurchaseOrderMapper.xml
'@
# ExecutionPolicy で直接実行できない場合は「$nominated | Set-Clipboard」後に -UseClipboard 経由で実行可
.\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot $projectRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-ProjectRoot`（別名 `-SolutionRoot`）：**自分のSpring Bootリポジトリのルート**（`pom.xml` / `build.gradle` があるフォルダ、例：`"C:\Work\my-spring-app"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **S1-1 で Copilot が返した指名リストを `Ctrl + C` でコピーして `-UseClipboard` で実行**するのが最速です（番号・日本語補足が付いたまま自動解析。MyBatis 案件では `*Mapper.xml` が入っているか5秒確認してください）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**（個別出力したいときは `-SplitFiles` を追加）：
> ```powershell
> $nominated | Set-Clipboard
> powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -ProjectRoot "C:\Work\my-spring-app" -UseClipboard
> ```

**実際の実行ログ（実測値）**：
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] src/main/java/com/example/procure/controller/PurchaseOrderController.java | 元コード: UTF-8 (No BOM) | 行数: 71 | 3.3 KB
  [02] src/main/java/com/example/procure/form/PurchaseOrderForm.java | 元コード: UTF-8 (No BOM) | 行数: 51 | 2.1 KB
  [03] src/main/resources/templates/purchase/entry.html | 元コード: UTF-8 (No BOM) | 行数: 41 | 2.0 KB
  [04] src/main/resources/static/js/purchase-entry.js | 元コード: UTF-8 (No BOM) | 行数: 26 | 1.3 KB
  [05] src/main/java/com/example/procure/service/PurchaseOrderService.java | 元コード: Shift-JIS (CP932) | 行数: 73 | 3.8 KB
  [06] src/main/resources/mapper/PurchaseOrderMapper.xml | 元コード: UTF-8 (No BOM) | 行数: 46 | 2.1 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 15.5 KB (15,894 bytes)
```

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code>（15.5 KB）の抜粋と行番号</summary>

```text
==== FILE: src/main/java/com/example/procure/form/PurchaseOrderForm.java (Encoding: UTF-8 (No BOM), Lines: 51) ====
L13:     private String orderNo;
...
L21:     @NotBlank(message = "{MSG_PO_E003}")
L22:     @Pattern(regexp = "^\\d+$", message = "{MSG_PO_E003}")
L23:     private String unitPriceInput;

==== FILE: src/main/resources/templates/purchase/entry.html (Encoding: UTF-8 (No BOM), Lines: 41) ====
L15:             <label>発注番号</label>
L16:             <input type="text" th:field="*{orderNo}" maxlength="20" />
...
L24:             <select id="orderType" th:field="*{orderType}">
L25:                 <option value="">-- 選択してください --</option>
L26:                 <option th:each="item : ${orderTypes}" th:value="${item.key}" th:text="${item.value}"></option>
L27:             </select>

==== FILE: src/main/resources/static/js/purchase-entry.js (Encoding: UTF-8 (No BOM), Lines: 26) ====
L16:     var priceRegex = /^\d+$/;
L17:     if (!priceRegex.test(unitPrice)) {

==== FILE: src/main/java/com/example/procure/service/PurchaseOrderService.java (Encoding: Shift-JIS (CP932), Lines: 73) ====
L40:         // 仕様：小計 100,000円以上はボリューム割引（5%引）
L41:         if (subtotal.compareTo(DISCOUNT_THRESHOLD) > 0) {
L42:             subtotal = subtotal.multiply(DISCOUNT_RATE).setScale(0, RoundingMode.DOWN);
L43:         }
L44: 
L45:         // Q&A-15合意：小計 1,000,000円超は ROLE_APPROVER のみ即時確定(CONFIRMED)、一般は承認待ち(PENDING)
L46:         String status = "CONFIRMED";
L47:         if (subtotal.compareTo(APPROVAL_THRESHOLD) > 0 && !"ROLE_APPROVER".equals(userRole)) {
L48:             status = "PENDING";
L49:         }
```
</details>

---

## 4. Step 3：プロンプト S1-2 で 3区分仕分け＆PM回答案を一括生成

Step 1 と **同じチャット欄** に **`nominated_sources_utf8.txt`** を添付し、**プロンプト S1-2**（[第4章](../docs/04_reverse-design-verification.md) 確定文言）を送信します。

**【シナリオ1】プロンプト2（S1-2）（添付：`nominated_sources_utf8.txt`）**
~~~text
指名されたソースファイルを添付しました。
先ほどの画面設計書・Q&A合意抜粋・精査対象ドキュメント（逆引き詳細設計書／不整合チェックシート）と実コードを突き合わせ、全項目を以下の3区分に仕分けて表形式で出力してください。

【仕分け区分】
・区分A：実不整合（要対応）
  実コードのバグ・考慮漏れ、または業務上放置できない設計矛盾
・区分B：Q&A合意の設計書未反映（コード修正不要）
  実コードとQ&A合意は一致しており、本体設計書側の更新のみが漏れている状態
・区分C：表記ブレ・過剰品質・AI逆引きハルシネーション疑い（一括却下／確認返却）
  [C-1: 表記ブレ] 半角/全角や名称の軽微な揺れ・廃止取消線の誤読など実害なし
  [C-2: 過剰品質] 社内イントラ前提・UI入力制限・既存共通基盤の作法を超える過剰指摘
  [C-3: AI逆引きハルシネーション疑い] 実コードにも原本設計書にも根拠が存在しないAIの推測補完記述

【出力テーブルの列】
・項番 / 対象箇所
・仕分け区分（区分A / 区分B / 区分C［C-1〜C-3］）
・突合した根拠（Q&A番号、設計書シート・項番、ソースのファイル名・行番号・実装内容）
・PM／レビュー担当者へそのまま返せる回答案（却下根拠・設計書反映先メモ・仕様確認質問）

※ストアド（.sql）や別ファイルの追加確認が必要な箇所は、推測で断定せず追加指名してください。
~~~

### Copilot から返ってくる 3区分仕分け＆PM回答案テーブル

| 項番 / 対象箇所 | 仕分け区分 | 突合した根拠（Q&A / 設計書 / ソース・行番号） | PM／レビュー担当者へそのまま返せる回答案 |
| :--- | :--- | :--- | :--- |
| **SB-CHK-01**<br>発注No vs 発注番号の表記揺れ | **区分C**<br>`[C-1: 表記ブレ]` | ・`PurchaseOrderForm.java` L13 `private String orderNo;`<br>・`entry.html` L15 `<label>発注番号</label>`、L16 `th:field="*{orderNo}"`<br>・`PurchaseOrderMapper.xml` L29 `ORDER_NO`<br>→ 表記の揺れのみで処理・DB格納に影響なし | 指摘 SB-CHK-01 について現行ソース（`PurchaseOrderForm.java` L13、`entry.html` L15-L16）と照合しました。`発注No` と `発注番号` の軽微な表記揺れのみで処理・DBデータへの影響はないため、事前合意基準に基づき **対応対象外（表記ブレ・実害なし）** としてクローズ提案いたします。 |
| **SB-CHK-02**<br>旧FAX送信フラグ（`oldFaxSendFlg`）未実装 | **区分C**<br>`[C-1: 表記ブレ]` | ・`画面設計書_購買発注登録_v2.txt` 項番6に `[赤字取消線・廃止済み]` 記載<br>・`qa_agreed_excerpt.txt` **Q&A-12** で「完全廃止・実装不要」と合意済み<br>・`entry.html` および `PurchaseOrderMapper.xml` ともに実装なしで正常 | 指摘 SB-CHK-02 について原本設計書項番6および Q&A-12 を確認したところ、該当項目は**電子EDI移行に伴い廃止済み**でした（テキスト抽出時の取消線消失による誤検出と推測されます）。現行実装が正のため **対応対象外** としてクローズいたします。 |
| **SB-CHK-03**<br>`orderType` 過剰サニタイズ＆WebFlux化要求 | **区分C**<br>`[C-2: 過剰品質]` | ・`entry.html` L24-L27 `<select id="orderType" th:field="*{orderType}">`（`PurchaseOrderController.java` L64-L70 で `"1"`/`"2"`/`"3"` 固定）<br>・`PurchaseOrderMapper.xml` L31 `#{orderType}` でMyBatisバインド変数使用（SQLi対策済み）<br>・**Q&A-18** にて「Spring MVC 踏襲・WebFlux 化や過剰サニタイズ不要」と合意済み | 指摘 SB-CHK-03 について現行ソース（`entry.html` L24-L27、`PurchaseOrderMapper.xml` L31）および Q&A-18 を確認しました。本システムは社内イントラ認証済み前提であり、ドロップダウン固定＋MyBatis `#{...}` によるパラメータバインド済みで、アーキテクチャ変更（WebFlux化）も不要方針のため、事前合意基準に基づき **対応対象外（過剰品質）** としてクローズ提案いたします。 |
| **SB-CHK-04**<br>架空外部連携メソッド `ApprovalWorkflowClient.requestExternalApprove()` | **区分C**<br>`[C-3: AI逆引きハルシネーション疑い]` | ・`00_ソース解析レポート.md` 全ファイルおよび `PurchaseOrderController.java`（L1-L71）、`PurchaseOrderService.java`（L1-L73）のどこにも `ApprovalWorkflowClient` や `requestExternalApprove()` は存在しない<br>・原本設計書・Q&Aにも外部承認基盤連携の記載なし | 逆引き詳細設計書 §4.1 の「`ApprovalWorkflowClient.requestExternalApprove()` 呼び出し」について現行ソース全体・原本設計書・Q&Aを照合しましたが、該当クラスおよび仕様が存在しません（AI逆生成時の推測補完の可能性があります）。現行コード（`PurchaseOrderService.java` L45-L49 の内部ステータス判定）を正としてよいかご確認をお願いします。 |
| **SB-CHK-05**<br>100万円超 `ROLE_APPROVER` 即時確定の不整合 | **区分B**<br>（Q&A合意の設計書未反映） | ・有効Q&A抜粋 **Q&A-15**（2026-05-22合意）：「`ROLE_APPROVER` のみ 100万円超でも即時確定（`CONFIRMED`）」<br>・`PurchaseOrderController.java` L44 で `LOGIN_ROLE` を取得し、`PurchaseOrderService.java` L45-L49 で `!"ROLE_APPROVER".equals(userRole)` 時のみ `PENDING` にする実装が合意通り実装済み<br>・原本設計書 第2版の記述のみ旧仕様のまま | 指摘 SB-CHK-05 について確認しました。現行ソース（`PurchaseOrderService.java` L45-L49）の実装は **Q&A-15 の合意内容と完全一致** しており、本体設計書側への転記漏れが原因です。プログラム修正は不要のため、設計書改訂バックログへの記録のみお願いいたします。 |
| **SB-CHK-06**<br>100,000円割引境界値＆小数単価非対応 | **区分A**<br>（実不整合・要対応） | ・設計書業務ルールでは「**100,000円以上**で5%割引」だが、`PurchaseOrderService.java` L41 が `subtotal.compareTo(DISCOUNT_THRESHOLD) > 0`（`>= 0` ではなく `> 0`）のため `100,000` ちょうどで割引されない<br>・さらに設計書項番4・DB `DECIMAL(12,2)` は小数2桁許可だが、`PurchaseOrderForm.java` L22 `@Pattern(regexp = "^\\d+$")` と `purchase-entry.js` L16 `var priceRegex = /^\d+$/;` が整数限定で `1250.50` 等が登録不可 | 指摘 SB-CHK-06 は **実コードの実装不整合（要対応）** であることを確認しました（`PurchaseOrderService.java` L41 の境界条件、および `PurchaseOrderForm.java` L22 / `purchase-entry.js` L16 の正規表現）。既存の Spring MVC + Thymeleaf + MyBatis 作法に沿って最小差分修正を実施します。 |

---

## 5. 精査結果のまとめと次のステップ

6件の指摘のうち、開発者が実際にコードを直す必要があるのは **わずか1件（`SB-CHK-06` の区分A）** だけでした。残り **5件（約83%）** は行番号・Q&A番号・取消線の根拠付きでそのままPMへ返却できます。

- **単体テスト工程の4点突合も続けて体験したい場合**：[32：シナリオ2 単体テスト4点突合へ](32_springboot_scenario2_unit_test_4way.md)
- **区分Aの最小差分修正と、MyBatis / `@Transactional` 固有の不具合調査を体験したい場合**：[33：シナリオ3 不具合調査・最小修正へ](33_springboot_scenario3_bug_investigation.md)

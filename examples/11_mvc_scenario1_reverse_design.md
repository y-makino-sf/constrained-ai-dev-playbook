# 【ASP.NET MVC シナリオ1】`OrderFlow.Web` 逆引き詳細設計書・不整合チェックシート一括精査ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [10：MVC オンボーディング（練習キット生成）](10_mvc_onboarding.md) ｜ [第4章（シナリオ1本編）](../docs/04_reverse-design-verification.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md)
>
> **同スタックの他シナリオ**：[12：シナリオ2（単体テスト4点突合）](12_mvc_scenario2_unit_test_4way.md) ｜ [13：シナリオ3（不具合調査・最小修正）](13_mvc_scenario3_bug_investigation.md)

---

## 0. 前提サマリ（Step 0 完了済みからスタート）

本ページは、[10：MVC オンボーディング](10_mvc_onboarding.md) で作成した **`OrderFlow.Web` 練習キット** と、初回に作成した **`00_ソース解析レポート.md`** を使って、上流から降ってきた **不整合チェックシート（`CHK-01`〜`CHK-06`）** を **区分A（実不整合）／区分B（Q&A合意の設計書未反映）／区分C（表記ブレ・過剰品質・AIハルシネーション疑い）** へ根拠付きで一括仕分けする実践ウォークスルーです（読むだけでも完結します）。

### 今回精査するチェックシート抜粋（`s1_reverse_check_sheet.txt`）

| 項番 | 上流AIからの指摘内容（要約） | 突合後に判明する正体 |
| :--- | :--- | :--- |
| **`CHK-01`** | 設計書「受注No」とViewModelのDisplay属性「受注番号」が不一致 | **区分C `[C-1: 表記ブレ]`**（実害ゼロ） |
| **`CHK-02`** | 設計書 No.14「旧配送ルートコード」が画面・DBに実装されていない | **区分C `[C-1: 表記ブレ]`**（廃止取消線の誤読） |
| **`CHK-03`** | `ShipType` に3文字超過やSQL記号をPOSTされた際の多段サニタイズが欠如 | **区分C `[C-2: 過剰品質]`**（`DropDownListFor` 固定＋パラメータ化SQL済） |
| **`CHK-04`** | 逆引き設計書の自動採番 `GenerateAutoShipmentSeq()` が `ShipmentLogic.cs` に未実装 | **区分C `[C-3: AI逆引きハルシネーション疑い]`**（架空メソッド） |
| **`CHK-05`** | 設計書第2版では出荷確定後変更不可なのに、管理者ロールの当日変更が許可されている | **区分B**（`Q&A-23` 合意済・設計書未反映） |
| **`CHK-06`** | DBは `DECIMAL(10,2)` なのに JS・ViewModel・Logic が整数限定で `12.5` が登録できない | **区分A**（実不整合・要修正） |

---

## 1. Step 1：ドキュメント間トリアージとソース指名（プロンプト S1-1）

### あなたがやること
1. Web版 Microsoft 365 Copilot Chat（**Think Deeper** ON）で**新しいチャット**を開きます。
2. 練習キット内の以下の **5ファイル** を添付して、下の **プロンプト S1-1**（[第4章](../docs/04_reverse-design-verification.md) と一言一句同一）を送信します（**まだソースコード本体は添付しません**）。
   - `00_ソース解析レポート.md`（[10：MVC オンボーディング](10_mvc_onboarding.md) で保存したもの）
   - `画面設計書_出荷指示登録_v2.txt`（※実務では対象シート限定PDF）
   - `qa_agreed_excerpt.txt`
   - `db_and_messages_excerpt.txt`
   - `s1_reverse_check_sheet.txt`

### コピペするプロンプト（プロンプト S1-1）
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

### Copilot（Think Deeper）からの回答例

> **1. ドキュメント間の照合だけで一次判定できる候補**
> - **`CHK-01`（表記ブレ候補 `[C-1]`）**：`00_ソース解析レポート.md` の `Models/ShipmentEntryViewModel.cs` にも `[Display(Name = "受注番号")]` が記録されており、設計書「受注No」との軽微な表記揺れの可能性が高いです。
> - **`CHK-02`（廃止取消線の誤読候補 `[C-1]`）**：原本設計書 No.14 に `【廃止・取消線】旧配送ルートコード（2026-10 廃止済）` と明記されており、上流AIのテキスト抽出による取消線誤読の疑いが濃厚です。
> - **`CHK-05`（Q&A合意の設計書未反映候補 `区分B`）**：有効な `Q&A-23`（2026-11-28）に「管理者ロール（`ROLE_ADMIN`）に限り出荷当日中であれば変更可（未反映・次版反映予定）」と明記されています。実コードが `Q&A-23` 通りか確認します。
> - **`CHK-04`（AIハルシネーション疑い `[C-3]`）**：`00_ソース解析レポート.md` に `GenerateAutoShipmentSeq()` の記載は見当たらず、`T_SHIPMENT.SHIPMENT_ID` は DB 定義上 `IDENTITY` 採番です。実コード全文で存在有無を裏取りします。
>
> **2. 裏取りのため全文を読み込むべきソースコード一覧（優先度順・6ファイル）**
> 1. `Controllers/ShipmentController.cs`（`Entry` アクションのロール判定呼び出し・採番処理有無）
> 2. `Models/ShipmentEntryViewModel.cs`（`OrderNo` の `Display` 属性、`ShipType`、`ShipQtyInput` の正規表現定義）
> 3. `Views/Shipment/Entry.cshtml`（`DropDownListFor` 制御・旧配送ルートコード項目の有無）
> 4. `Scripts/app/shipment-entry.js`（`validateShipmentForm()` の小数許可有無）
> 5. `Logics/ShipmentLogic.cs`（`Q&A-23` 実装、数量パース、`GenerateAutoShipmentSeq` 有無）
> 6. `Dao/ShipmentDao.cs`（パラメータ化SQL実装、`SHIPMENT_ID` 採番方式、`SHIP_QTY` 更新型）

---

## 2. Step 2：指名6ファイルを UTF-8 `.txt` 化（`Convert-SourceToUtf8Text.ps1`）

Copilot が指名した6ファイルを [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で行番号付き・BOMなしUTF-8 の `nominated_sources_utf8.txt` へ変換します（Shift-JIS の 3ファイルも自動で綺麗な UTF-8 に変換されます）。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web'
$nominated = @'
Controllers/ShipmentController.cs
Models/ShipmentEntryViewModel.cs
Views/Shipment/Entry.cshtml
Scripts/app/shipment-entry.js
Logics/ShipmentLogic.cs
Dao/ShipmentDao.cs
'@
.\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のPJのソリューション／プロジェクトルート**（例：`"C:\Work\MyOrderSystem"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **プロンプト S1-1 で Copilot が返した指名リストをブラウザから `Ctrl + C` でそのままコピー**し、`$nominated` を手入力せず `-UseClipboard` で実行するのが最速です（番号・日本語コメントが付いたまま自動抽出されます）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**：`$nominated | Set-Clipboard` 後に `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\MyOrderSystem" -UseClipboard` で確実に動作します（個別ファイル出力したい場合は末尾に `-SplitFiles` を追加）。

**実際の実行ログ（実測結果）：**
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Controllers/ShipmentController.cs | 元コード: Shift-JIS (CP932) | 行数: 74 | 3.2 KB
  [02] Models/ShipmentEntryViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 25 | 1.0 KB
  [03] Views/Shipment/Entry.cshtml | 元コード: UTF-8 (No BOM) | 行数: 29 | 1.6 KB
  [04] Scripts/app/shipment-entry.js | 元コード: UTF-8 (No BOM) | 行数: 19 | 0.8 KB
  [05] Logics/ShipmentLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 98 | 4.4 KB
  [06] Dao/ShipmentDao.cs | 元コード: Shift-JIS (CP932) | 行数: 86 | 4.4 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 16.3 KB (16,643 bytes)
```

<details>
<summary>👀 <code>nominated_sources_utf8.txt</code> 内の根拠行抜粋（実測行番号 Lxx）</summary>

```text
==== FILE: Models/ShipmentEntryViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 25) ====
L10:         [Display(Name = "受注番号")]
L11:         public string OrderNo { get; set; }
L19:         [Required(ErrorMessage = "出荷数量は必須です。")]
L20:         [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
L21:         public string ShipQtyInput { get; set; }

==== FILE: Views/Shipment/Entry.cshtml (Encoding: UTF-8 (No BOM), Lines: 29) ====
L20:         <label>出荷区分</label>
L21:         @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })

==== FILE: Scripts/app/shipment-entry.js (Encoding: UTF-8 (No BOM), Lines: 19) ====
L4:     if (!/^\d+$/.test(qtyText)) {

==== FILE: Logics/ShipmentLogic.cs (Encoding: Shift-JIS (CP932), Lines: 98) ====
L61:             if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
L71:                 // Q&A-23: 確定済み('02')は一般不可、管理者ロールに限り出荷当日中のみ変更可
L72:                 if (status == "02" && !(isAdmin && shipDate.Date == DateTime.Today))

==== FILE: Dao/ShipmentDao.cs (Encoding: Shift-JIS (CP932), Lines: 86) ====
L60:         public long InsertShipment(long orderId, string warehouseCode, string shipType, decimal shipQty, string createUser)
L62:             string sql = "INSERT INTO T_SHIPMENT (ORDER_ID, WAREHOUSE_CD, SHIP_TYPE, SHIP_QTY, SHIP_STATUS, SHIP_DATE, CREATE_USER) OUTPUT INSERTED.SHIPMENT_ID VALUES (@OrderId, @WarehouseCd, @ShipType, @ShipQty, '01', GETDATE(), @CreateUser)";
```

</details>

---

## 3. Step 3：3区分（A / B / C）一括仕分け＆PM回答案出力（プロンプト S1-2）

Step 1 と**同じチャット**に `nominated_sources_utf8.txt`（16.3 KB）を添付し、下の **プロンプト S1-2**（[第4章](../docs/04_reverse-design-verification.md) と一言一句同一）を送信します。

### コピペするプロンプト（プロンプト S1-2）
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

### Copilot（Think Deeper）の出力結果（6件一括仕分け＋PM回答案）

| 項番 / 対象箇所 | 仕分け区分 | 突合した根拠（Q&A / 設計書 / ソース・行番号） | PM／レビュー担当者へそのまま返せる回答案 |
| :--- | :--- | :--- | :--- |
| **`CHK-01`**<br>受注No表記 | **区分C**<br>`[C-1: 表記ブレ]` | ・`Models/ShipmentEntryViewModel.cs` **L10-L11** `[Display(Name = "受注番号")]` / `OrderNo`<br>・`Entry.cshtml` **L12-L13** も表示専用ラベル「受注番号」で、処理・DB影響なし | 指摘CHK-01について現行ソース（`ShipmentEntryViewModel.cs` L10-L11）と照合しました。「受注No」と「受注番号」の軽微な表記揺れのみで処理・データへの実害はないため、事前合意基準に基づき **対応対象外（表記ブレ）** としてクローズ提案いたします。 |
| **`CHK-02`**<br>旧配送ルートコード | **区分C**<br>`[C-1: 表記ブレ]` | ・原本設計書 No.14「旧配送ルートコード」に `【廃止・取消線】`（2026-10廃止済）記載あり<br>・`Entry.cshtml`・`ShipmentDao.cs` ともに廃止済みで正常 | 指摘CHK-02について原本設計書（No.14）を確認したところ、該当項目は**取消線による廃止済み仕様**でした（テキスト抽出時の取消線消失による誤検出と考えられます）。現行実装が正のため **対応対象外** としてクローズいたします。 |
| **`CHK-03`**<br>`ShipType` 過剰検証 | **区分C**<br>`[C-2: 過剰品質]` | ・`Views/Shipment/Entry.cshtml` **L21** にて `Html.DropDownListFor(m => m.ShipType, ...)` で選択固定<br>・`Dao/ShipmentDao.cs` **L62-L68** は `@ShipType` のパラメータ化SQLで防御済み | 指摘CHK-03について現行ソース（`Entry.cshtml` L21, `ShipmentDao.cs` L62-L68）を確認しました。社内イントラ認証前提の画面であり、UI上ドロップダウン固定かつDB層もパラメータ化SQLで防御済みのため、事前合意基準に基づき **対応対象外（過剰品質）** としてクローズ提案いたします。 |
| **`CHK-04`**<br>`GenerateAutoShipmentSeq()` | **区分C**<br>`[C-3: AI逆引きハルシネーション疑い]` | ・`Logics/ShipmentLogic.cs`（L1-L98）・`ShipmentController.cs` に該当メソッドなし<br>・`db_and_messages_excerpt.txt` および `ShipmentDao.cs` **L62** の通り `T_SHIPMENT.SHIPMENT_ID` は DB の `IDENTITY`（`OUTPUT INSERTED.SHIPMENT_ID`）採番 | 逆引き詳細設計書 §3.2 の「`GenerateAutoShipmentSeq()` による YYYYMM＋連番5桁採番」について現行ソース全体および設計書・DB定義を照合しましたが、該当メソッド・仕様が存在しません（AI逆生成時の推測補完の可能性があります）。現行のDB `IDENTITY` 採番（`ShipmentDao.cs` L62）を正としてよいかご確認ください。 |
| **`CHK-05`**<br>出荷確定後の変更可否 | **区分B**<br>（Q&A合意の設計書未反映） | ・有効Q&A抜粋 **Q&A-23**（2026-11-28合意）：「管理者ロール（`ROLE_ADMIN`）に限り出荷当日中のみ変更可」<br>・`Logics/ShipmentLogic.cs` **L71-L75** に合意通り実装済、設計書第2版 No.12 のみ未反映 | 指摘CHK-05について確認しました。現行ソース（`ShipmentLogic.cs` L71-L75）の実装は **Q&A管理表 Q&A-23 の合意内容と完全一致** しており、本体画面設計書（第2版 No.12）側への転記漏れが原因です。コード修正は不要のため、設計書改訂バックログへの記録のみお願いいたします。 |
| **`CHK-06`**<br>出荷数量の小数入力不可 | **区分A**<br>（実不整合・要対応） | ・設計書 No.8・`Q&A-21`・DB定義 `DECIMAL(10,2)` は小数第2位まで許可<br>・しかし `shipment-entry.js` **L4**（`/^\d+$/`）、`ShipmentEntryViewModel.cs` **L20**（`^\d+$`）、`ShipmentLogic.cs` **L61**（`int.TryParse`）の3層が整数限定で取り残されている | 指摘CHK-06は **実コードの実装不整合（要対応）** であることを確認しました（`shipment-entry.js` L4、`ShipmentEntryViewModel.cs` L20、`ShipmentLogic.cs` L61 の3箇所が整数限定）。`ShipmentDao.cs` L60/L72 は既に `decimal` 対応済みのため、上記3箇所を小数2桁対応へ最小修正いたします。 |

---

## 4. まとめ：次のアクション
6件のうち **5件（`CHK-01`〜`CHK-05`）はコード修正不要** として根拠行番号・Q&A番号付きで即時にPMへ返却でき、本当に直す必要がある **1件（`CHK-06`）だけ** に集中できます。`CHK-06` の具体的な最小差分コード（`decimal.TryParse` 化等）は、続く **[12：シナリオ2（単体テスト4点突合）の `UT-021`](12_mvc_scenario2_unit_test_4way.md)** または **[13：シナリオ3](13_mvc_scenario3_bug_investigation.md)** の手順で出力できます。

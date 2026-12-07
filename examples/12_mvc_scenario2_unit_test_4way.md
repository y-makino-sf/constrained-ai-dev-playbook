# 【ASP.NET MVC シナリオ2】`OrderFlow.Web` 単体テスト「すべてを疑う4点突合」＆ 最小修正ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [10：MVC オンボーディング（練習キット生成）](10_mvc_onboarding.md) ｜ [第5章（シナリオ2本編）](../docs/05_unit-test-4way-verification.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md)
>
> **同スタックの他シナリオ**：[11：シナリオ1（逆引き設計書精査）](11_mvc_scenario1_reverse_design.md) ｜ [13：シナリオ3（不具合調査・最小修正）](13_mvc_scenario3_bug_investigation.md)

---

## 0. 前提サマリ（Step 0 完了済みからスタート）

本ページは、[10：MVC オンボーディング](10_mvc_onboarding.md) で作成した **`OrderFlow.Web` 練習キット** と **`00_ソース解析レポート.md`**（`raw_index.txt` 9.4 KB から初回生成済み）をベースに、[第5章](../docs/05_unit-test-4way-verification.md) の「すべてを疑う4点突合」を最初から最後まで実行する実践サンプルです（読むだけでも全体像が完結します）。

### 今回の検証対象（`s2_ut_target_cases.txt`：NG・未確認 6ケース）

| ケースNo | 観点 | 実施結果 | 実施者メモの要約 | 突合後に判明する5区分 |
| :--- | :--- | :---: | :--- | :--- |
| **`UT-010`** | 正常系登録 | 未確認 | 完了画面表示済。`T_SHIPMENT` SELECT: `SHIP_QTY=25.00, SHIP_STATUS='01'` | **① 妥当（問題なし）** |
| **`UT-012`** | 異常系桁数(AI生成) | NG | 出荷区分に「012」（3文字）を入力するケースだが手入力不可 | **② テストケース・前提自体の誤り・過剰** |
| **`UT-015`** | 正常系引当 | NG | 倉庫=`WH02` で `MSG_E004`（STG-DBの `M_WAREHOUSE` に `WH02` 未投入） | **③ テスト実施ミス・エビデンス不備** |
| **`UT-018`** | 権限分岐更新 | NG | 管理者(`ROLE_ADMIN`)で確定済(`02`)を当日変更したら更新できてしまった | **④ 設計書間の矛盾・仕様要確認** |
| **`UT-021`** | 境界値小数 | NG | 数量=`12.5` 入力時にJSアラート「正の整数で入力してください。」で弾かれる | **⑤ ソースの不具合（要修正）** |
| **`UT-024`** | エラー再描画後更新 | NG | 引当超過エラー時に500画面で落ちる。再描画後の再送信でも更新失敗する | **⑤ ソースの不具合（要修正）** |

---

## 1. Step 1：前処理済み資料の投入とソース指名（プロンプト1）

### あなたがやること
1. Web版 Microsoft 365 Copilot Chat（**Think Deeper** ON）で**新しいチャット**を開きます。
2. 練習キット内の以下の **5ファイル** を添付して、下の **プロンプト1**（[第5章](../docs/05_unit-test-4way-verification.md) と一言一句同一）を送信します（**まだソースコード本体は添付しません**）。
   - `00_ソース解析レポート.md`（[10：MVC オンボーディング](10_mvc_onboarding.md) で保存したもの）
   - `画面設計書_出荷指示登録_v2.txt`（※実務では対象シート限定PDF）
   - `qa_agreed_excerpt.txt`
   - `db_and_messages_excerpt.txt`
   - `s2_ut_target_cases.txt`

### コピペするプロンプト（プロンプト1）
~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Logic / Service / DAO / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### Copilot（Think Deeper）からの回答例

> **1. ドキュメント間の食い違い・曖昧な箇所の一覧**
> - **食い違い①（`UT-018` 出荷確定後の変更可否）**：`画面設計書_出荷指示登録_v2.txt` No.12 では「出荷ステータス `'02'` 後は変更不可」と記載されていますが、`qa_agreed_excerpt.txt`（`Q&A-23`, 2026-11-28）では「管理者ロール（`ROLE_ADMIN`）に限り出荷当日中であれば変更可（未反映・次版反映予定）」と合意されています。テスト期待値が第2版のままになっている可能性が高いです。
> - **前提矛盾②（`UT-012` 出荷区分の3文字入力）**：設計書 No.6 で出荷区分はドロップダウン選択固定（`01:通常` / `02:急送`）とされており、画面UI上3文字手入力できない過剰・前提誤りケースの可能性があります。
> - **要確認③（`UT-024` 業務エラー再描画＆排他制御）**：業務エラー再描画時の500クラッシュ（`ViewBag` 再設定漏れ疑い）と再送信時の更新失敗（`RowVersion` 保持漏れ疑い）を Controller・View・ViewModel で確認します。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・計7ファイル）**
> 1. `Controllers/ShipmentController.cs`（POST時の `ModelState` 検証、業務エラー再描画時の `ViewBag` 再設定、`IsAdminUser()` 受け渡し）
> 2. `Models/ShipmentEntryViewModel.cs`（`ShipQtyInput` の正規表現属性、`RowVersion` 定義）
> 3. `Views/Shipment/Entry.cshtml`（`DropDownListFor` 実装、`HiddenFor(m => m.RowVersion)` 有無）
> 4. `Scripts/app/shipment-entry.js`（`validateShipmentForm()` の小数入力チェック有無）
> 5. `Logics/ShipmentLogic.cs`（倉庫チェック `MSG_E004`、数量パース処理、`Q&A-23` 分岐、引当超過 `MSG_E012`）
> 6. `Common/BaseController.cs`（`IsAdminUser()` と `CurrentUser` 判定）
> 7. `Resources/Messages.resx`（`MSG_E004`, `MSG_E012`, `MSG_I001` の定義文言一致確認）

---

## 2. Step 2：指名7ファイルの UTF-8 `.txt` 化 ＋ 直貼り証跡で4点突合（プロンプト2）

### 2-1. `Convert-SourceToUtf8Text.ps1` で指名7ファイルを変換する

Copilot が指名した7ファイルに ASP.NET MVC の基本4点セット（Controller + ViewModel + `.cshtml` + 画面固有 `.js`）が揃っていることを確認し、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を実行します。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\10_mvc_OrderFlow\OrderFlow.Web'
$nominated = @'
Controllers/ShipmentController.cs
Models/ShipmentEntryViewModel.cs
Views/Shipment/Entry.cshtml
Scripts/app/shipment-entry.js
Logics/ShipmentLogic.cs
Common/BaseController.cs
Resources/Messages.resx
'@
.\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -Paths $nominated
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のPJのソリューション／プロジェクトルート**（例：`"C:\Work\MyOrderSystem"`）へ書き換えます。
> - `-Paths $nominated`（または `-UseClipboard`）：実務では **プロンプト1で Copilot が返した指名リストを `Ctrl + C` でそのままコピー**し、`-UseClipboard` を指定すると手入力不要で変換できます（個別ファイルにしたい場合は `-SplitFiles`、出力先を変えたい場合は `-OutputDirectory` を追加）。
> - **ExecutionPolicy 制限環境（VDI等）の場合**：`$nominated | Set-Clipboard` 後に `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\MyOrderSystem" -UseClipboard` を実行してください。

**実際の実行ログ（実測結果）：**
```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Controllers/ShipmentController.cs | 元コード: Shift-JIS (CP932) | 行数: 74 | 3.2 KB
  [02] Models/ShipmentEntryViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 25 | 1.0 KB
  [03] Views/Shipment/Entry.cshtml | 元コード: UTF-8 (No BOM) | 行数: 29 | 1.6 KB
  [04] Scripts/app/shipment-entry.js | 元コード: UTF-8 (No BOM) | 行数: 19 | 0.8 KB
  [05] Logics/ShipmentLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 98 | 4.4 KB
  [06] Common/BaseController.cs | 元コード: UTF-8 (No BOM) | 行数: 49 | 2.1 KB
  [07] Resources/Messages.resx | 元コード: UTF-8 (No BOM) | 行数: 18 | 0.9 KB
----------------------------------------
[完了] 結合ファイル出力先: C:\Users\<user>\Desktop\nominated_sources_utf8.txt
       合計出力サイズ    : 14.9 KB (15,211 bytes)
```

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code> 抜粋（実測行番号 Lxx）</summary>

```text
==== FILE: Controllers/ShipmentController.cs (Encoding: Shift-JIS (CP932), Lines: 74) ====
L35:         public ActionResult Entry(ShipmentEntryViewModel model)
L37:             if (!ModelState.IsValid)
L38:             {
L39:                 var logicForList = new ShipmentLogic(Db);
L40:                 ViewBag.WarehouseList = logicForList.GetActiveWarehouseSelectList();
L41:                 ViewBag.ShipTypeList = logicForList.GetShipTypeSelectList();
L42:                 return View(model);
L43:             }
L45:             var logic = new ShipmentLogic(Db);
L46:             var result = logic.ValidateAndRegister(model, IsAdminUser(), CurrentUser.UserId);
L47:             if (!result.IsSuccess)
L48:             {
L49:                 ModelState.AddModelError(string.Empty, result.ErrorMessage);
L50:                 // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
L51:                 return View(model);
L52:             }

==== FILE: Models/ShipmentEntryViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 25) ====
L19:         [Required(ErrorMessage = "出荷数量は必須です。")]
L20:         [RegularExpression(@"^\d+$", ErrorMessage = "出荷数量は正の整数で入力してください。")]
L21:         public string ShipQtyInput { get; set; }
L23:         public byte[] RowVersion { get; set; }

==== FILE: Views/Shipment/Entry.cshtml (Encoding: UTF-8 (No BOM), Lines: 29) ====
L8:     @Html.HiddenFor(m => m.OrderId)
L9:     @Html.HiddenFor(m => m.ShipmentId)
L10:     @* 【バグ箇所】m.RowVersion の HiddenFor が欠落しており POST 再送信時に null になる *@
L17:         @Html.DropDownListFor(m => m.WarehouseCode, (IEnumerable<SelectListItem>)ViewBag.WarehouseList, "-- 選択 --", new { @class = "form-control" })
L21:         @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { @class = "form-control" })
L25:         @Html.TextBoxFor(m => m.ShipQtyInput, new { @class = "form-control", id = "txtShipQty" })

==== FILE: Scripts/app/shipment-entry.js (Encoding: UTF-8 (No BOM), Lines: 19) ====
L4:     if (!/^\d+$/.test(qtyText)) {

==== FILE: Logics/ShipmentLogic.cs (Encoding: Shift-JIS (CP932), Lines: 98) ====
L56:             if (!_dao.ExistsActiveWarehouse(model.WarehouseCode))
L58:                 return ValidationResultInfo.Fail(Resources.Messages.MSG_E004);
L61:             if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
L71:                 // Q&A-23: 確定済み('02')は一般不可、管理者ロールに限り出荷当日中のみ変更可
L72:                 if (status == "02" && !(isAdmin && shipDate.Date == DateTime.Today))
L78:             decimal available = _dao.GetAvailableStockByProc(model.WarehouseCode, model.OrderId);
L79:             if (parsedQty > available)
L81:                 return ValidationResultInfo.Fail(Resources.Messages.MSG_E012);
```

</details>

### 2-2. 実務でのエビデンス渡し方（直貼り画面 ＋ DB証跡TSV）

1. **画面スクショは Excel に貼らず `Win + Shift + S` → チャット欄へ `Ctrl + V` 直貼り**
   - Web版 M365 Copilot は、Excelファイル（`.xlsx`）内に貼られた画像オブジェクトをテキスト抽出時に無視します。
   - 実務では検証対象ケースの画面（入力値・メッセージ文言が読める範囲）を **`Win + Shift + S`** で切り取り、チャット入力欄へ直接 **`Ctrl + V`** で貼り付けます（1回 **3〜5枚** が目安）。
2. **DB更新系ケースは「SELECT結果TSV」を添える**
   - `UT-010` のように「登録完了メッセージが出たが裏側のテーブル更新値が正しいか確認したい」ケースは、SSMS 等からコピーした更新前後 `SELECT` 結果（TSVテキスト）をチャット欄へ併せて貼り付けます。
   - （※本練習キットでは画面やDBを起動しないため、`s2_ut_target_cases.txt` の「画面エラー表示・実施者メモ」列にそれらの証跡テキストを模擬収録しています。）

### 2-3. プロンプト2を実行して5区分（①〜⑤）に仕分ける

Step 1 と**同じチャット**に `nominated_sources_utf8.txt`（14.9 KB）を添付し（実務では画面キャプチャを `Ctrl + V` 直貼りし）、下の **プロンプト2**（[第5章](../docs/05_unit-test-4way-verification.md) と一言一句同一）を送信します。

#### コピペするプロンプト（プロンプト2）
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

### Copilot（Think Deeper）の5区分判定結果（全6件）

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **`UT-010`** | **① 問題なし** | 設計書 No.8、`ShipmentController.cs` **L54**（`MSG_I001`）、`Messages.resx` **L15**、メモの完了表示および `T_SHIPMENT` SELECT結果（`SHIP_QTY=25.00, SHIP_STATUS='01'`）がすべて整合。 | **【確認完了】** 画面表示および `T_SHIPMENT` のDB更新結果ともに仕様・コードと一致しており問題ありません。本ケースはOKとしてクローズ可能です。 |
| **`UT-012`** | **② テストケース・前提自体の誤り・過剰** | 設計書 No.6 および `Entry.cshtml` **L21**（`Html.DropDownListFor(m => m.ShipType, ...)`）により、出荷区分は画面上で `01:通常` / `02:急送` のプルダウン固定。3文字の手入力自体が不可能なAI生成過剰ケース。 | **【テストケース修正・対象外化依頼】** `UT-012` は画面上でドロップダウン固定（`Entry.cshtml` L21）となっている出荷区分への3文字入力テストであり、UI仕様上発生しない条件です。単体テストからは対象外化をご検討ください。 |
| **`UT-015`** | **③ テスト実施ミス・エビデンス不備** | `ShipmentLogic.cs` **L56-L59** および `Messages.resx` **L6-L8**（`MSG_E004`）は、`M_WAREHOUSE`（`ACTIVE_FLG='1'`）未登録時にエラーを返す正常仕様。メモ通り STG-DB への `WH02` マスタ未投入が原因。 | **【再テスト依頼（前提データ不備）】** `UT-015` で表示された `MSG_E004` はコードの正常なマスタ存在チェック動作です。STG-DB の `M_WAREHOUSE` に倉庫 `WH02`（`ACTIVE_FLG='1'`）を投入したうえで再テストをお願いいたします。 |
| **`UT-018`** | **④ 設計書間の矛盾・仕様要確認** | 設計書第2版 No.12 は「出荷確定（`'02'`）後変更不可」とある一方、`Q&A-23` では「`ROLE_ADMIN` に限り出荷当日中のみ変更可」と合意済。`ShipmentLogic.cs` **L71-L75** は `Q&A-23` 準拠で実装済みのため、テスト期待値が旧仕様のままになっている。 | **【PM・リーダー仕様確認依頼】** `UT-018` について、`ShipmentLogic.cs` L71-L75 は `Q&A-23`（管理者のみ当日変更可）通りに実装されていますが、画面設計書第2版への転記が漏れており期待値が旧仕様のままです。`Q&A-23` を正として設計書・期待値を「正常更新」へ修正してよいかご確認ください。 |
| **`UT-021`** | **⑤ ソースの不具合** | 設計書 No.8・`Q&A-21`・DB定義 `DECIMAL(10,2)` は小数2桁許可だが、以下の3箇所が整数限定のまま残存：<br>1. `shipment-entry.js` **L4**（`/^\d+$/`）<br>2. `ShipmentEntryViewModel.cs` **L20**（`^\d+$`）<br>3. `ShipmentLogic.cs` **L61**（`int.TryParse`） | **【ソース修正対応中】** `UT-021` は小数2桁対応漏れ（JS・ViewModelの正規表現および `ShipmentLogic.cs` L61 の `int.TryParse`）を確認しました。なおDB更新側の引数型確認のため `Dao/ShipmentDao.cs` を追加確認のうえ最小修正を行います。 |
| **`UT-024`** | **⑤ ソースの不具合** | 1. `ShipmentController.cs` **L47-L52** の業務エラー再描画時に `ViewBag.WarehouseList` / `ShipTypeList` が再設定されず、`Entry.cshtml` **L17/L21** で `InvalidOperationException`（500画面）が発生。<br>2. `Entry.cshtml` **L8-L9** に `OrderId`/`ShipmentId` はあるが `RowVersion` の `HiddenFor` が欠落し、再送信時に `null` となる。 | **【ソース修正対応中】** `UT-024` はMVC固有の2点の不具合（①業務エラー再描画時の `ViewBag` 再設定漏れ、②`Entry.cshtml` の `RowVersion` Hidden欠落）を確認しました。既存 `BaseController` の作法に沿って最小修正を行います。 |

> **追加指名の活用ポイント**：`UT-021` のコメント通り、AIが `ShipmentDao.UpdateShipment` の引数型（`decimal shipQty` か `int` か）を推測せず `Dao/ShipmentDao.cs` の追加提出を求めてきた場合は、`Convert-SourceToUtf8Text.ps1` で `Dao/ShipmentDao.cs` だけを追加変換して渡します（本練習キットでは `Dao/ShipmentDao.cs` **L72** で既に `decimal shipQty` であることを確認できます）。

---

## 3. Step 3：⑤ソースの不具合（`UT-021`, `UT-024`）の最小差分＆デグレ点検（プロンプト3）

`UT-010`〜`UT-018` はフィードバックコメントを返すだけで完了です。本当に直す必要がある **`UT-021` と `UT-024` だけ** について、同じチャット欄で **プロンプト3**（[第5章](../docs/05_unit-test-4way-verification.md) 準拠）を送信します。

### コピペするプロンプト（プロンプト3）
~~~text
判定で「⑤ソースの不具合」となったケースNo.[UT-021, UT-024]について、既存の実装方針（C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5 / BaseController + DbManager）の作法を崩さずに修正する手順と、修正後のC#コード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

### Copilot（Think Deeper）からの修正差分＆デグレ点検結果

#### 3-1. `UT-021`（小数2桁対応）最小差分

**① `Models/ShipmentEntryViewModel.cs`（L19-L21）**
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

**② `Scripts/app/shipment-entry.js`（L4-L7）**
```javascript
// 【変更前】
if (!/^\d+$/.test(qtyText)) {
    alert("出荷数量は正の整数で入力してください。");
    return false;
}

// 【変更後】ViewModelの正規表現・0超過チェックと一致させる
if (!/^\d{1,8}(\.\d{1,2})?$/.test(qtyText) || parseFloat(qtyText) <= 0) {
    alert("出荷数量は0より大きい数値（小数第2位まで）で入力してください。");
    return false;
}
```

**③ `Logics/ShipmentLogic.cs`（L61-L64）**
```csharp
// 【変更前】
if (!int.TryParse(model.ShipQtyInput, out int parsedQty) || parsedQty <= 0)
{
    return ValidationResultInfo.Fail("出荷数量は正の数値で入力してください。");
}

// 【変更後】CultureInfo.InvariantCulture で decimal(10,2) 範囲としてパース
decimal parsedQty;
if (!decimal.TryParse(model.ShipQtyInput, System.Globalization.NumberStyles.AllowDecimalPoint, System.Globalization.CultureInfo.InvariantCulture, out parsedQty)
    || parsedQty <= 0m
    || parsedQty > 99999999.99m)
{
    return ValidationResultInfo.Fail("出荷数量は0より大きい数値（小数第2位まで）で入力してください。");
}
```

#### 3-2. `UT-024`（業務エラー再描画 `ViewBag` 漏れ＆`RowVersion` Hidden 欠落）最小差分

**① `Controllers/ShipmentController.cs`（L37-L52）**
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
    // 【バグ箇所】業務エラー再描画時に ViewBag.WarehouseList / ShipTypeList の再設定が抜けている
    return View(model);
}

// 【変更後】業務エラー再描画パスでも必ず ViewBag を再設定する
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
（※`ShipmentController` 内に `private void SetDropdownViewBags(ShipmentLogic logic)` を追加し、`[HttpGet] Entry` からも共用します。）

**② `Views/Shipment/Entry.cshtml`（L8-L10）**
```html
<!-- 【変更前】 -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)

<!-- 【変更後】更新時の楽観排他トークンをPOST引き継ぎするため RowVersion を追加 -->
@Html.HiddenFor(m => m.OrderId)
@Html.HiddenFor(m => m.ShipmentId)
@Html.HiddenFor(m => m.RowVersion)
```

#### 3-3. デグレ防止・横展開チェックリスト
1. **JS・ViewModel・Logic の境界値一致確認**：`0`、`0.00`、`0.01`、`12.5`、`12.555`（小数3桁で弾かれること）、`99999999.99` をクライアント側・サーバー側の双方で確認する。
2. **新規登録時（`ShipmentId == null`）の `RowVersion` 挙動確認**：`RowVersion` が `null` でも `ShipmentLogic.cs` **L84 / L94** で新規 `InsertShipment` ルートを通るため問題ないことを確認する。
3. **他の `return View(model)` パスと類似画面の横展開点検**：`ShipmentController.cs` 内に他の再描画パスが増えても `SetDropdownViewBags` が漏れていないか、また `00_ソース解析レポート.md` 上の他画面で `/^\d+$/` を流用している箇所がないか確認する。

# 第6章（シナリオ3）：ファイル指名型の不具合原因調査と既存アーキテクチャを崩さない最小差分修正

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [← 前章：第5章（シナリオ2）](05_unit-test-4way-verification.md) ｜ [次章：第7章 PM・ステークホルダー向け解説ガイド →](07_pm-stakeholder-assurance-guide.md)
>
> **関連リファレンス**：[第1章：設計思想とPM合意](01_concept-and-pm-alignment.md) ｜ [第2章：コンテキスト圧縮・前処理](02_context-optimization.md) ｜ [第3章：MVC / WPF / Spring Boot 重点検証観点](03_architecture-playbook.md) ｜ [13: MVC実践](../examples/13_mvc_scenario3_bug_investigation.md) ｜ [23: WPF実践](../examples/23_wpf_scenario3_bug_investigation.md) ｜ [33: Spring Boot実践](../examples/33_springboot_scenario3_bug_investigation.md)

---

## 1. 想定シーンと解決する3つの課題

結合テスト・総合テスト・運用保守フェーズでは、単体テスト仕様書が整っていない状態で**「特定操作でエラー画面が出た」「画面項目が保存されていない」「特定条件だけ検索が落ちる」**といった不具合報告が飛び込んできます。

Web版 Microsoft 365 Copilot Chat（職場アカウント / **Think Deeper**モード）のみが使える制約環境で、この不具合調査と修正を素早く安全に完了させるには、次の3つの壁を乗り越える必要があります。

1. **巨大レガシー資産からの「読むべき5〜8ファイル」の即座な特定**：
   - 数千行のFat Controller（`OrderController.cs` 等）やコードビハインド＋MVVM混在WPF、社内独自DB基盤（`DbManager` / `DbExecutor`）にまたがる処理経路から、内部RAGチャンク落ち（100〜150KB超過）を起こさずに真犯人ファイル群だけを**指名読み（Targeted Read）**する。
2. **非コード要因（環境・マスタ・設定・古い資材）の早期切り分け**：
   - いきなりソースを書き換え始める前に、「マスタデータ不備」「`Web.config` / `App.config` の環境設定差異」「古いDLL／EXEキャッシュ」「操作手順違い」といった非コード要因を先に切り分け、存在しないバグを追う空振り調査を断ち切る。
3. **「AIによるお節介リファクタリング事故」の構造的防止**：
   - 既存の .NET Framework 4.8 環境に対して、AIが勝手に最新C#構文（`record` 等）、EF Core / Dapper、新規DIコンテナ、MVVM純化（`IDialogService` / `EventToCommand`）、全面的な `async/await` 化を提案して**コンパイル不能・レビュー全差し戻しループ**に陥る事故を、プロンプト制約で完全に封じる。

---

## 2. 全体フロー図と投入データの揃え方

### 2-1. シナリオ3 全体フロー（Mermaid）

```mermaid
flowchart TD
    S0["事前準備 (初回のみ作成済みを再利用)\n00_ソース解析レポート.md"]
    S1["Step 1: 事象整理とファイル指名 (S3-1)\n解析レポート + 再現手順/スタックトレース.txt\n+ エラー画面 Win+Shift+S 直貼り\n→ 仮説4区分 & 調査対象5〜8ファイルを指名"]
    CONV["Step 1.5: 指名ソース変換\nConvert-SourceToUtf8Text.ps1\n(Shift-JIS自動判別 / 行番号L1:付与 /\n.config機密自動マスク / Fat Controller行スライス)"]
    S2["Step 2: 根本原因の特定 (S3-2)\n指名ソース.txt (+ 必要時 DBデータTSV / マスク済.config)\n→ 行単位実行トレースで原因3区分を判定"]

    R_ENV["② 非コード要因\n(マスタ不備 / .config差異 / 旧資材)\n→ データ投入・環境設定確認で解決"]
    R_SPEC["③ 設計仕様の未定義・矛盾\n→ PM/業務担当者へ仕様確認エスカレーション"]
    S3["Step 3: 最小差分修正 (S3-3)\n① ソースコード不具合のみ実行\n→ 既存アーキテクチャ厳守の Before/After 差分\n+ デグレ防止・横展開チェックリスト出力"]
    REG["Step 4: 呼び出し元横展開チェック\n00_ソース解析レポート.md / raw_index.txt で\n共通メソッド利用画面を全抽出し再テスト"]

    S0 --> S1 --> CONV --> S2
    S2 --> R_ENV
    S2 --> R_SPEC
    S2 --> S3 --> REG
```

### 2-2. 投入データの揃え方（1回 100〜150KB 以内を厳守）

不具合調査では「現象の正確な入力」と「余計なノイズの排除」が原因特定スピードを決めます。以下のセットを揃えて新規スレッドを開始してください。

| 投入データ | 揃え方・加工のコツ | 狙い・注意点 |
| :--- | :--- | :--- |
| **`00_ソース解析レポート.md`** | 初回に [`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) → プロンプト0 で作成したものをそのまま再利用 | AIが継承元の `BaseController` / `BaseViewModel` や共通 `DbManager` / `DbExecutor` / `@Transactional` / `*Mapper.xml` を含めて即座にファイル指名できるようにする |
| **再現手順・発生条件・例外ログ抜粋（`.txt`）** | ・**操作文脈を省略しない**：遷移元画面、ボタン押下か `F5` キーか、フォーカス移動前か、二重押下か、入力値を箇条書きで明記<br>・例外スタックトレースは **エラー発生時刻の前後30〜50行のみ** を抜粋（数MBのログ丸投げ厳禁） | WPFの `LostFocus` やMVCの `TempData` 消失は「操作順の1行メモ」がないと原因特定できない |
| **エラー画面キャプチャ** | Excel等へ貼らず、**`Win + Shift + S` → チャット欄へ直接 `Ctrl + V` 貼付**（1回3〜5枚目安） | エラー文言（`MSG_E004` 等）、入力中の値、画面URL／タイトルを視覚的に読ませる |
| **指名ソース一式（`nominated_sources_utf8.txt`）** | S3-1の指名リストを [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で行番号付き **BOMなしUTF-8 `.txt`** へ変換（Shift-JIS自動判別対応） | 100KB超のFat Controllerは `path:start-end` で行スライスして内部RAGチャンク落ちを防ぐ |
| **DB実データ抜粋（必要時）** | 不具合再現に使った伝票ID・倉庫コード・在庫ロットの `SELECT` 結果をTSVテキストで10〜20行だけ抜粋 | マスタ未登録・`NULL`（`DBNull.Value`）・`ACTIVE_FLG` 違い等の非コード要因を即切り分け |
| **`.config` / ストアド `.sql`（必要時）** | `Convert-SourceToUtf8Text.ps1` に渡して変換（**`-MaskSecrets $true` が既定で有効**のため、接続文字列のパスワードやシークレット値は自動マスクされる） | 機密漏洩を防ぎつつ `<appSettings>` 閾値やストアド内部の丸め仕様を突合する |

#### 指名ソース変換コマンド（Fat Controller 行範囲スライス＆クリップボード対応）

```powershell
# パターンA：S3-1の指名リストをそのまま貼り付けて変換（Fat Controller は :開始行-終了行 で抜粋可能）
$nominated = @'
OrderFlow.Web/Controllers/ShipmentController.cs
OrderFlow.Web/Controllers/OrderController.cs:120-280
OrderFlow.Web/Models/ShipmentEntryViewModel.cs
OrderFlow.Web/Views/Shipment/Entry.cshtml
OrderFlow.Web/Scripts/app/shipment-entry.js
OrderFlow.Web/Common/BaseController.cs
OrderFlow.Web/Web.config
'@
Set-Clipboard -Value $nominated
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard

# パターンB：S3-1の回答にあるファイル一覧をコピー（Ctrl+C）してクリップボードから直接変換
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard
```

> **VDI制約環境（`.ps1` 実行制限時）**：PowerShellコンソール上で `& { <Convert-SourceToUtf8Text.ps1 の全文> } -SolutionRoot "C:\Work\OrderFlow" -UseClipboard` として直接貼り付け実行できます（詳細は [チートシート](../CHEATSHEET.md) 参照）。

---

## 3. コピペ用コアプロンプト3点セット（S3-1 / S3-2 / S3-3）

以下の3つのプロンプトを、**Web版 M365 Copilot Chat（Think Deeperモード）** の同一スレッドで順番に実行します。初回準備の `00_ソース解析レポート.md` がまだない場合は、先に [第5章 Step 0](05_unit-test-4way-verification.md) のプロンプト0を実行してください。

---

### Step 1：【シナリオ3】プロンプト1（S3-1）：不具合事象の整理と「調査対象ソース」の指名

（添付：`00_ソース解析レポート.md`、不具合事象・再現手順・エラーログ抜粋 `.txt`、関連設計書・DB定義抜粋［ある場合］＋ エラー画面キャプチャを `Win + Shift + S` → `Ctrl + V` で直貼り）

~~~text
発生している不具合の原因調査を行います。
添付した『00_ソース解析レポート.md』、事象・再現手順メモ、エラー画面キャプチャを読み込み、以下の2点を出力してください。

1. 現時点で想定される原因仮説の切り分け（①画面UI・JS・XAMLバインディング層 / ②業務ロジック・状態引き継ぎ層 / ③共通基盤・DB・文字コード層 / ④マスタデータ・環境設定・古い資材などの非コード要因）
2. 原因を特定するために全文を読み込むべきソースコードのファイルパス一覧（対象画面一式に加え、継承元の BaseController / BaseViewModel、共通DB基盤 DbManager / DbExecutor、画面固有 .js / Converter / *Mapper.xml / .resx・messages.properties も含め、優先度順で最大5〜8ファイル程度）

※ASP.NET MVCの場合は「Controller + ViewModel + .cshtml + 画面固有.js」、WPFの場合は「.xaml + .xaml.cs（省略禁止） + ViewModel + 関連Converter」、Spring Bootの場合は「Controller + Form + Thymeleaf .html + 画面固有.js + Service + *Mapper.xml（省略禁止）」をセットで候補に含めてください。
※この時点では推測で原因や修正コードを断定せず、指名ファイルごとの確認観点のみを出してください。
~~~

> **実行時のチェックポイント**：
> - 仮説に **④非コード要因**（マスタ不備・設定差異・古い資材）が挙がっているか確認し、心当たりがあればコード変換より先にテストDBや `.config` を30秒チェックするだけでも無駄な調査を削減できます。
> - WPF調査でAIが `.xaml.cs` を外してしまった場合は、必ず手動で指名リストへ追加してから `Convert-SourceToUtf8Text.ps1` を実行してください。

---

### Step 2：【シナリオ3】プロンプト2（S3-2）：指名ソース投入による根本原因の特定

（添付：指名されたソース実ファイル一式［`Convert-SourceToUtf8Text.ps1` で行番号付きUTF-8 `.txt` に変換したもの］＋ 必要に応じて対象テーブルのデータ抜粋や `.config` 設定抜粋）

~~~text
指名されたソースファイルを添付しました。
再現手順・エラー画面の状態とソースコードの実行経路を行単位でトレースし、以下の3点を出力してください。

1. 根本原因の判定（①ソースコードの不具合 / ②前提マスタデータ・環境設定・資材差異 / ③設計仕様自体の未定義・矛盾）
2. 原因箇所の実行トレースと根拠（該当ファイル名、行番号 Lxx、変数の値・状態遷移、なぜ特定操作で不具合が起きるかのメカニズム）
3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無

※ストアドプロシージャ（.sql）や呼び出し元クラスなど追加で読むべきファイルがあれば、推測で補完せずファイルパスを追加指名してください。
~~~

> **実行時のチェックポイント**：
> - 判定が **②前提マスタデータ・環境設定・資材差異** であれば、コードは触らずデータ・環境対処へ進みます。
> - 判定が **①ソースコードの不具合** の場合、行番号（`Lxx`）のトレース内容を手元のIDEで10秒だけ目視裏取りしてから Step 3（S3-3）へ進みます。
> - 出力項目3（類似バグ・波及箇所）に別メソッドや別アクションが挙がった場合は、まとめて最小修正対象に含めるか判断します。

---

### Step 3：【シナリオ3】プロンプト3（S3-3）：既存アーキテクチャ厳守の最小差分修正コード＆デグレ影響チェックリスト

**①ソースコードの不具合** と確定したケースについて、同一スレッドで以下を送信します。`[例：...]` の箇所だけ実際のターゲットフレームワーク（例：`C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5`、`C# 7.3 / .NET Framework 4.8 / WPF`、または `Java 17 / Spring Boot 3.x / Thymeleaf + MyBatis`）へ書き換えてください。

~~~text
特定されたソース不具合について、以下の【既存アーキテクチャ厳守ルール】に従って最小差分の修正案を作成してください。

【既存アーキテクチャ厳守ルール（絶対遵守）】
1. 現行ターゲットフレームワーク（[例：C# / .NET Framework 4.8 / ASP.NET MVC 5・WPF、または Java 17 / Spring Boot 3.x / Thymeleaf + MyBatis]）でそのままコンパイル可能な構文のみを使用すること（勝手に最新構文や全面的な非同期/リアクティブ化を持ち込まない）。
2. 新規パッケージ・ライブラリ（EF Core / Dapper / JPA / WebFlux / 新規DIコンテナ / MVVMライブラリ等）の追加、クラス分割、デザインパターン変更などのリファクタリングは一切行わないこと。
3. 既存の実装作法（DI有無、BaseController / BaseViewModel の継承規約、DbManager / DbExecutor・MyBatis Mapper・@Transactional のトランザクション/例外処理、WPFのコードビハインド混在構造、StringBuilder パラメータ化SQL・XML動的SQL、DataTable / DataRow の DBNull ガード、.resx / messages.properties 参照）を100%踏襲し、変更行数を最小限に抑えること。

【出力項目】
1. 修正方針サマリ（既存構造を壊さず最小リスクで直すポイント）
2. ファイル別の修正コード差分（該当行番号の目安と「変更前」「変更後」が明確に比較できる形式）
3. デグレ防止・横展開影響チェックリスト
   ・ASP.NET MVCの場合：エラー再描画時の ViewBag/ViewData 再設定、HiddenFor 保持、disabled/[Bind] 影響、画面JSとModelStateの二重検証整合
   ・WPFの場合：Bindingパス一致、UpdateSourceTrigger の反映タイミング、.xaml.cs イベントハンドラとの二重発火・競合、DataGrid SelectedItem の未選択（null）ガード
   ・Spring Bootの場合：BindingResult・業務エラー再描画時の Model 選択肢再設定、th:field hidden（version等）保持、@Transactional(rollbackFor) 範囲、MyBatis XML <if test> のOGNL型比較
   ・共通メソッド／DAO／Mapperを変更した場合：呼び出し元の他画面・バッチへの影響と再テストすべき観点
~~~

---

## 4. 「AIによるお節介リファクタリング事故」の実例と抑止テクニック（NG例 vs OK最小差分例）

S3-3の【既存アーキテクチャ厳守ルール】を省いて単に「このバグを直して」と頼むと、AIは「教科書的なモダンC#の正解」を出そうとして現場のプロジェクトを破壊します。以下、**ASP.NET MVC・WPF・共通バックエンド**の3パターンで典型的な **NG事故例** と **S3-3によるOK最小差分例** を対比します。

---

### 4-1. 実例1：ASP.NET MVC（`OrderFlow.Web`）— `ViewBag` 再設定漏れ ＋ `HiddenFor(RowVersion)` 欠落バグ

#### 発生事象
出荷指示登録画面（`OrderFlow.Web`）で、入力エラー（例：出荷数量未入力）後に再入力して登録ボタンを押すと、以下の2つの障害が連鎖発生する。
1. `!ModelState.IsValid` で `return View(model)` した直後、`Views/Shipment/Entry.cshtml` の倉庫ドロップダウン描画で `ViewBag.WarehouseList` が `null` になり **`InvalidOperationException`（500エラー）** で落ちる。
2. 仮に再描画できても、`<form>` 内に `@Html.HiddenFor(m => m.RowVersion)` が欠落しているため、再送信時に `model.RowVersion` が `null` となり楽観排他チェックが常に失敗する。

#### ❌ NG修正例（制約なしで頼んだ場合の「お節介リファクタリング事故」）
```csharp
// ❌ 現場の .NET Framework 4.8 / DIなし構成を無視した破壊的提案
// ・存在しない IShipmentService とコンストラクタDIを勝手に新設（コンパイル不能）
// ・全面的な async/await 化で BaseController の同期 DbManager トランザクションと不整合
// ・ViewModel 構造を勝手に全面変更して他の View / テストコードまで波及
public class ShipmentController : BaseController
{
    private readonly IShipmentService _shipmentService;

    public ShipmentController(IShipmentService shipmentService)
    {
        _shipmentService = shipmentService ?? throw new ArgumentNullException(nameof(shipmentService));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<ActionResult> Entry(ShipmentEntryViewModel model)
    {
        if (!ModelState.IsValid)
        {
            model.WarehouseOptions = await _shipmentService.GetWarehousesAsync();
            return View(model);
        }
        // ...
    }
}
```
> **なぜ事故になるか**：`OrderFlow.Web` にはDIコンテナが導入されておらず、`BaseController` が同期的に `DbManager` のライフサイクルを管理している。上記コードはそのままビルドすら通らず、レビューで即差し戻しになる。

#### ✅ OK最小差分修正例（S3-3適用：`BaseController`・`DbManager`・C# 7.3 厳守）

**1. `OrderFlow.Web/Controllers/ShipmentController.cs`（L54 付近）**
```csharp
// 【変更前】
[HttpPost]
[ValidateAntiForgeryToken]
public ActionResult Entry(ShipmentEntryViewModel model)
{
    if (!ModelState.IsValid)
    {
        return View(model);
    }

    var logic = new ShipmentLogic(Db);
    // ...
}

// 【変更後】既存の private ヘルパー SetDropdownViewBags() を1行呼ぶだけ（最小差分）
[HttpPost]
[ValidateAntiForgeryToken]
public ActionResult Entry(ShipmentEntryViewModel model)
{
    if (!ModelState.IsValid)
    {
        SetDropdownViewBags(); // GET時と同じ ViewBag.WarehouseList / ShipTypeList を再設定
        return View(model);
    }

    var logic = new ShipmentLogic(Db);
    // ...
}
```

**2. `OrderFlow.Web/Views/Shipment/Entry.cshtml`（L18 付近）**
```html
<!-- 【変更前】 -->
@using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
{
    @Html.AntiForgeryToken()
    @Html.HiddenFor(m => m.OrderId)
    <!-- RowVersion の HiddenFor が欠落していた -->

<!-- 【変更後】1行追加のみ -->
@using (Html.BeginForm("Entry", "Shipment", FormMethod.Post, new { id = "shipmentForm" }))
{
    @Html.AntiForgeryToken()
    @Html.HiddenFor(m => m.OrderId)
    @Html.HiddenFor(m => m.RowVersion)
```

> **S3-3 デグレ点検ポイント**：`ShipmentController.cs` 内で `return View(model)` している**業務エラー分岐**（`MSG_E004` / `MSG_E012` 等）にも同様に `SetDropdownViewBags()` が入っているか、また `[Bind(Include = "...")]` が付いていれば `RowVersion` が除外されていないかをセットで確認する。

---

### 4-2. 実例2：WPF（`WarehouseClient.Wpf`）— `UpdateSourceTrigger=LostFocus` 未反映 ＋ `.xaml.cs` `SelectionChanged` 競合バグ

#### 発生事象
在庫引当・出荷検品画面（`WarehouseClient.Wpf`）で、倉庫作業者が数量 `TextBox` に `15` を入力した直後にフォーカスを移さず **`F5` キー**（`ExecuteAllocateCommand`）を押すと、前回値 `0` のまま引当処理が走り `ERR_INVALID_QTY` になる。さらに `DataGrid` の行を切り替えた際、`StockAllocationWindow.xaml.cs` の `AllocationGrid_SelectionChanged` が ViewModel の状態と競合して入力欄を上書きし、未選択時（`SelectedItem == null`）に `NullReferenceException` で落ちる。

#### ❌ NG修正例（制約なしで頼んだ場合の「MVVM純化お節介事故」）
```xml
<!-- ❌ 新規NuGet禁止ルールを破り Microsoft.Xaml.Behaviors.Wpf の導入を前提化 -->
<!-- さらに .xaml.cs を全廃して既存 BtnPrintSlip_Click (ShowDialog) まで大規模改修を提案 -->
<DataGrid ItemsSource="{Binding AllocationItems}" SelectedItem="{Binding SelectedAllocation}">
    <i:Interaction.Triggers>
        <i:EventTrigger EventName="SelectionChanged">
            <i:InvokeCommandAction Command="{Binding SelectionChangedCommand}" />
        </i:EventTrigger>
    </i:Interaction.Triggers>
</DataGrid>
```
> **なぜ事故になるか**：客先VDI・オフラインビルド環境では新規NuGetパッケージ（`Microsoft.Xaml.Behaviors.Wpf` や Prism 等）の勝手な追加は厳禁。既存のハイブリッド構造（`.xaml.cs` の `BtnPrintSlip_Click` や `Window_Loaded`）を壊して不要な広範囲テストが発生する。

#### ✅ OK最小差分修正例（S3-3適用：既存ハイブリッド構造と `BaseViewModel` 厳守）

**1. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml`（L68 付近）**
```xml
<!-- 【変更前】既定の UpdateSourceTrigger=LostFocus のため F5 押下時に未反映 -->
<TextBox x:Name="TxtAllocateQty"
         Text="{Binding InputAllocateQty}" />

<!-- 【変更後】UpdateSourceTrigger=PropertyChanged を明示追加するのみ -->
<TextBox x:Name="TxtAllocateQty"
         Text="{Binding InputAllocateQty, UpdateSourceTrigger=PropertyChanged}" />
```

**2. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs`（L42 付近）**
```csharp
// 【変更前】SelectedItem が null のときに例外になり、かつ ViewModel 管理中の数量欄を直接上書きしていた
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var row = (StockLotRowViewModel)AllocationGrid.SelectedItem;
    TxtStatusMemo.Text = "選択ロット: " + row.LotNo;
    TxtAllocateQty.Text = "0"; // ← ViewModel の Binding 値と競合！
}

// 【変更後】null ガードを追加し、ViewModel バインディングと競合する直接上書き1行のみ削除
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var row = AllocationGrid.SelectedItem as StockLotRowViewModel;
    if (row == null)
    {
        TxtStatusMemo.Text = string.Empty;
        return;
    }

    TxtStatusMemo.Text = "選択ロット: " + row.LotNo;
    // 数量初期化は ViewModel 側 SelectedAllocation セッターに一元化（Binding競合を解消）
}
```

> **S3-3 デグレ点検ポイント**：`UpdateSourceTrigger=PropertyChanged` 変更により小数点入力途中（例：`12.`）で `decimal` 変換が走って入力しづらくならないか（`StringFormat` / 文字列プロパティ経由か数値型直バインドか）、また `DataGrid` 再検索による全件クリア時に `SelectedItem == null` が安全に通過するかを必ず確認する。

---

### 4-3. 実例3：共通バックエンド — `StringBuilder` 動的SQL・`DataRow` `DBNull.Value` 例外と「呼び出し元横展開デグレ点検」

#### 発生事象
`WarehouseClient.Wpf/Dao/StockDao.cs`（または `OrderFlow.Web/Dao/ShipmentDao.cs`）で、以下のレガシーADO.NET典型バグが発生。
1. `StringBuilder` の動的SQL連結で `AND` の前にスペースが抜け、`WHERE 1=1AND ITEM_CD = @ItemCd` となり特定条件指定時のみ **SQL構文エラー**。また `LIKE` 検索で `%` や `_` を入力すると意図しない全件ヒットになる。
2. 型なし `DataTable` / `DataRow` 読み取りで `Convert.ToDecimal(row["AVAILABLE_QTY"])` が `DBNull.Value` 時に **`InvalidCastException`** を送出する。

#### ❌ NG修正例（お節介リファクタ事故）
- 既存の `DbExecutor` / `DbManager` を無視して `Dapper` や `EF Core` への書き換えを提案する。
- または `using (var conn = new SqlConnection(...))` をDAO内で勝手に `new` してしまい、`BaseController` / `DbExecutor` が管理している**共通トランザクションの外側で別接続を開いてしまう（ロールバック不能・デッドロック誘発）**。

#### ✅ OK最小差分修正例（S3-3適用：`DbExecutor` 厳守・数行の最小修正）

**`WarehouseClient.Wpf/Dao/StockDao.cs`（L34〜L62 付近）**
```csharp
// 【変更前】先頭スペース欠落・LIKE未エスケープ・DBNull未ガード
var sql = new StringBuilder();
sql.Append("SELECT LOT_NO, ITEM_CD, AVAILABLE_QTY FROM T_STOCK_LOT WHERE 1=1");
if (!string.IsNullOrEmpty(itemCd))
{
    sql.Append("AND ITEM_CD LIKE @ItemCd"); // ← "1=1AND" 連結バグ！
    parameters.Add(_executor.CreateParameter("@ItemCd", "%" + itemCd + "%"));
}
// ...
decimal qty = Convert.ToDecimal(row["AVAILABLE_QTY"]); // ← DBNull時に例外！

// 【変更後】既存 _executor 作法のままスペース・LIKEエスケープ・DBNullガードを最小追加
var sql = new StringBuilder();
sql.AppendLine("SELECT LOT_NO, ITEM_CD, AVAILABLE_QTY FROM T_STOCK_LOT WHERE 1=1");
if (!string.IsNullOrEmpty(itemCd))
{
    string escaped = itemCd.Replace("[", "[[]").Replace("%", "[%]").Replace("_", "[_]");
    sql.AppendLine("  AND ITEM_CD LIKE @ItemCd");
    parameters.Add(_executor.CreateParameter("@ItemCd", "%" + escaped + "%"));
}
// ...
decimal qty = row.IsNull("AVAILABLE_QTY") ? 0m : Convert.ToDecimal(row["AVAILABLE_QTY"]);
```

---

### 4-4. 実例4：Spring Boot（`ProcureFlow.Boot`）— MyBatis OGNL 1文字比較罠・`@Transactional` ロールバック漏れ・再描画 `Model` 欠落

#### 発生事象
購買・発注登録／検索画面（`ProcureFlow.Boot`）で、①発注区分 `'1'`（通常発注）で絞り込み検索しても条件が無視され全件返ってくる、②業務エラー再描画時にプルダウンが空になり再送信時に `version` が `null` になる、③外部連携の検査例外発生時に途中のDB更新がコミットされてしまう。

#### ❌ NG修正例（制約なしで頼んだ場合の「JPA/WebFlux お節介リファクタ事故」）
- 既存の MyBatis XML（`PurchaseOrderMapper.xml`）を破棄して Spring Data JPA（`@Entity` + `JpaRepository`）へ全面書き換えを提案する。
- または従来の Thymeleaf SSR 画面を REST API（`@RestController` + JSON）へ勝手に設計変更する。

#### ✅ OK最小差分修正例（S3-3適用：Spring MVC + Thymeleaf + MyBatis 厳守）

1. **`src/main/resources/mapper/PurchaseOrderMapper.xml`**：`<if test="orderType != null and orderType == '1'">` を `<if test="orderType != null and orderType == '1'.toString()">` へ1行修正（OGNL `char` 評価を回避）。
2. **`PurchaseOrderService.java`**：`@Transactional` に `(rollbackFor = Exception.class)` を明示追加。
3. **`PurchaseOrderController.java` / `entry.html`**：エラー分岐へ `populateSelectLists(model);` を1行追加し、`<input type="hidden" th:field="*{version}" />` を1行追加。

---

### 4-5. 共通メソッド・DAO・Mapper修正時の「呼び出し元横展開（デグレ影響）」確認手順

`Logic` / `Dao` / `Converter` / `BaseController` / `DbManager` / `DbExecutor` のような共通部品を1行でも修正した場合、**不具合が出た1画面・1ケースだけ再テストしてクローズするのは厳禁**です。以下の3ステップで横展開影響を確認してから修正を確定させてください。

1. **呼び出し元の全洗い出し（10秒）**：
   - `00_ソース解析レポート.md` のマッピング表、または PowerShell 5.1 の読み取り専用検索で、修正対象メソッド名・クラス名の全参照箇所を抽出します。
   ```powershell
   # 例：StockDao の検索メソッドや QuantityWarningBrushConverter の呼び出し元をソリューション全体から検索
   Get-ChildItem -Path "C:\Work\WarehouseClient" -Recurse -Include *.cs,*.xaml,*.cshtml |
       Where-Object { $_.FullName -notmatch '\\(bin|obj|packages|\.git|\.vs)\\' } |
       Select-String -Pattern "FindAvailableLots|QuantityWarningBrushConverter" |
       Format-Table Path, LineNumber, Line -AutoSize
   ```
2. **S3-3出力の「デグレ防止・横展開影響チェックリスト」と突き合わせる**：
   - 検索で見つかった「他の利用画面・バッチ」の名称をそのまま Copilot のスレッドへ伝え、**「これら他画面からの呼び出しで、戻り値型（`0m` 返却 vs `null`）、空文字条件、トランザクション境界に副作用がないか」**を追加点検させます。
3. **最小再テストセットの実行**：
   - ①不具合再現ケース（NG→OK確認）
   - ②同一画面の正常系・境界値（例：エラー再描画後の正常登録、`F5` 登録とボタン押下登録、検索条件0件／複合指定）
   - ③共通メソッドを共有する代表画面1〜2画面のスモークテスト

---

## 5. 現場での使い分けガイド（シナリオ1・2・3の連携）

本プレイブックの3つのシナリオは、すべて初回の **`00_ソース解析レポート.md`** を共通の土台として連携します。

| 局面 | 使うシナリオ | 参照ドキュメント |
| :--- | :--- | :--- |
| 逆引き詳細設計書やAI生成の大量チェックシートを精査したい | **シナリオ1**（A/B/C 一括仕分け） | [第4章（シナリオ1）](04_reverse-design-verification.md) |
| 単体テストNG・未確認ケースを設計書・証跡・ソースの4点で検証したい | **シナリオ2**（4点突合・5区分判定） | [第5章（シナリオ2）](05_unit-test-4way-verification.md) |
| 結合テスト・運用保守の不具合原因を特定し既存作法のまま最小修正したい | **シナリオ3**（ファイル指名型調査＆最小差分修正） | **本章（第6章）** |
| PM・品質管理・顧客へ本手法の安全性・品質担保・生産性を説明し導入合意を取りたい | **関係者向け解説＆説明テンプレ** | [第7章：PM・ステークホルダー向け「品質担保・安全性・生産性」解説ガイド](07_pm-stakeholder-assurance-guide.md) |
| 実作業中にコマンドとプロンプトだけを1秒でコピペしたい | **全シナリオ統合チートシート** | [CHEATSHEET.md](../CHEATSHEET.md) |

> **次章＆技術スタック別エンドツーエンド実践サンプル**：
> - 次章：[第7章：PM・ステークホルダー向け「品質担保・安全性・生産性」解説ガイド](07_pm-stakeholder-assurance-guide.md)
> - シナリオ3 実践ハンズオン（3スタック別）：
>   - [13: ASP.NET MVC（OrderFlow.Web）](../examples/13_mvc_scenario3_bug_investigation.md)
>   - [23: WPF（WarehouseClient.Wpf）](../examples/23_wpf_scenario3_bug_investigation.md)
>   - [33: Spring Boot（ProcureFlow.Boot）](../examples/33_springboot_scenario3_bug_investigation.md)

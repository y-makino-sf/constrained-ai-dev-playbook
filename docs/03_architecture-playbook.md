# 第3章：アーキテクチャ別プレイブック（ASP.NET MVC / WPF / Spring Boot / 共通DB基盤のファイル指名パターンと重点検証観点）

> **本章のゴール**
> 制約環境（Web版 Microsoft 365 Copilot Chat［職場アカウント / Think Deeperモード］のみ利用可）において、国内SI現場に多い **ASP.NET MVC（.NET Framework 4.x / ASP.NET Core MVC 混在）**、**WPF（コードビハインド主体レガシー〜MVVM混在）**、**Java / Spring Boot（Spring MVC + Thymeleaf + MyBatis）**、および **共通DB基盤** のコードから「AIが誤判定せず原因・不整合を正確に突き止められる **5〜8ファイルの指名パターン** と **アーキテクチャ別の重点検証観点**」を習得する。

---

## 1. なぜレガシー／ハイブリッド現場では「画面ファイル単体添付」で誤判定が起きるのか

Web版 M365 Copilot Chat を使って設計書精査・単体テスト検証・不具合調査を行う際、最も多く起きる失敗が **「`ShipmentController.cs` だけ」「`StockAllocationViewModel.cs` だけ」「`PurchaseOrderController.java` だけ」といった画面ファイル単体での添付** である。

日本のエンタープライズ・SI開発の業務システム資産は、教科書的なクリーンアーキテクチャや純粋なMVVMになっているケースの方が稀であり、実態は以下のような**暗黙の配線（Implicit Wiring）**が複数ファイルにまたがって絡み合っている。

```mermaid
flowchart LR
    subgraph MVC["ASP.NET MVC（OrderFlow.Web 構成例）"]
        M_VIEW["Views/Shipment/Entry.cshtml\n(Form / HiddenFor / disabled / ViewBag)"]
        M_JS["Scripts/app/shipment-entry.js\n(独自jQuery検証 / Ajax URL)"]
        M_VM["Models/ShipmentEntryViewModel.cs\n(DataAnnotations / Bind / ReadOnly)"]
        M_CTRL["Controllers/ShipmentController.cs\n(ModelState / ViewBag再設定 / new Logic)"]
        M_BASE["Common/BaseController.cs\n(Session認可 / 暗黙Transaction / 例外ログ)"]
        M_VIEW --> M_JS
        M_VIEW --> M_CTRL
        M_VM --> M_CTRL
        M_CTRL -.継承.-> M_BASE
    end

    subgraph WPF["WPF ハイブリッド（WarehouseClient.Wpf 構成例）"]
        W_XAML["Views/StockAllocationWindow.xaml\n(Binding / UpdateSourceTrigger / Converter / Event)"]
        W_CB["Views/StockAllocationWindow.xaml.cs\n(Loaded / SelectionChanged / Click / ShowDialog)"]
        W_VM["ViewModels/StockAllocationViewModel.cs\n(RelayCommand / OnPropertyChanged / new Logic)"]
        W_CONV["Converters/QuantityWarningBrushConverter.cs\n(IValueConverter / 閾値判定 / ConvertBack未実装)"]
        W_BASE["Common/BaseViewModel.cs\n(SetProperty / RelayCommand共通実装)"]
        W_XAML --> W_CB
        W_XAML --> W_VM
        W_XAML --> W_CONV
        W_VM -.継承.-> W_BASE
    end

    subgraph BOOT["Spring Boot（ProcureFlow.Boot 構成例）"]
        S_HTML["templates/purchase/entry.html\n(Thymeleaf th:field / hidden / disabled)"]
        S_JS["static/js/purchase-entry.js\n(独自JS検証 / Ajax通信)"]
        S_FORM["form/PurchaseOrderForm.java\n(Bean Validation / BigDecimal変換前入力)"]
        S_CTRL["controller/PurchaseOrderController.java\n(BindingResult / Model再設定)"]
        S_SVC["service/PurchaseOrderService.java\n(@Transactional / 業務ルール)"]
        S_MAP["mapper/PurchaseOrderMapper.java\n＋ PurchaseOrderMapper.xml (OGNL動的SQL)"]
        S_HTML --> S_JS
        S_HTML --> S_CTRL
        S_FORM --> S_CTRL
        S_CTRL --> S_SVC --> S_MAP
    end

    subgraph COMMON["共通バックエンド・設定層（全スタック共通の罠）"]
        C_LOGIC["Logic / Service\n(業務計算・境界値・Shift-JIS混在)"]
        C_DAO["Dao / Mapper.xml\n(動的SQL / DataRow DBNull / OGNL)"]
        C_DB["DbManager / DbExecutor / @Transactional\n(暗黙トランザクション / ロールバック漏れ)"]
        C_RES["Messages.resx / messages.properties / .config / .yml\n(文言ID / 閾値 / DBパスワードマスク対象)"]
        C_LOGIC --> C_DAO --> C_DB
        C_DAO -.参照.-> C_RES
    end

    M_CTRL --> C_LOGIC
    W_VM --> C_LOGIC
    W_CB -.直接呼出の罠.-> C_LOGIC
    S_MAP --> C_DAO
```

単体ファイルだけをCopilotに渡すと、次の5つの構造的誤判定が必ず発生する。

1. **DIなしの `new Logic` / `new Dao` や `@Mapper` XML の配線が見えない**：C#ではコンストラクタ引数に依存先が出ず、Spring Boot＋MyBatisでは `.java` インターフェース側にSQLが書かれていないため、画面ファイルやJavaインターフェースだけ読んだAIが処理の全体像を推測補完（ハルシネーション）する。
2. **基底クラス（`BaseController` / `BaseViewModel`）・独自DB基盤（`DbManager` / `DbExecutor`）・`@Transactional` の暗黙制御が見えない**：「トランザクション開始がない」「ログイン認証チェックがない」と誤指摘し、さらに標準の `SqlConnection` や EF Core / JPA を勝手に持ち込む破壊的修正案を出してしまう。
3. **Web画面（ASP.NET MVC / Spring MVC + Thymeleaf）の二重実装（JS vs サーバー検証）と View 状態欠落が見えない**：Controller と Form / ViewModel だけ見れば正常に見えても、画面固有 `.js` の古い正規表現が入力を弾いていたり、`.cshtml` / `.html` の `HiddenFor` / `th:field` hidden 漏れや `disabled` 属性でPOST時に `RowVersion` / `version` 等が消えていたりする。
4. **WPF の三重混在（`.xaml` ＋ `.xaml.cs` ＋ `*ViewModel.cs`）が見えない**：AIは「WPF＝純粋なMVVM」と先入観を持ちやすく、コードビハインド（`.xaml.cs`）を指名しないまま ViewModel だけを読んで判定し、ビハインド側の `SelectionChanged` による状態上書きや `ShowDialog()` 競合を完全に見落とす。
5. **MyBatis XML の動的SQL罠が見えない**：`PurchaseOrderMapper.xml` を外して `PurchaseOrderService.java` と `PurchaseOrderMapper.java` だけを見ると、`<if test="orderType == '1'">` のような OGNL 1文字比較バグや `${...}` 展開を見抜けない。

> [!IMPORTANT]
> 制約環境でCopilotの精度を引き上げる鉄則は、**「全ファイルを丸投げする（内部RAGチャンク落ち）」でも「1ファイルだけ渡す（暗黙配線の見落とし）」でもなく、アーキテクチャごとに定石の『5〜8ファイルセット』を指名読み（Targeted Read）で同時投入すること**である。

---

## 2. `Extract-SourceIndex.ps1` が何を抽出し、どう『00_ソース解析レポート.md』に効くのか

初回の Repo Map 生成を担う [`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) は、単にファイル一覧を出すだけのスクリプトではない。上記の「レガシー／ハイブリッド特有の暗黙配線」を、Copilotが `00_ソース解析レポート.md` を作る段階で確実に認識できるよう、拡張子別の専用パターンで `L{行番号}:` 付き抽出を行う設計になっている。

### 2-1. 拡張子別の抽出ターゲットと除外フィルタ

| 対象種別 | `Extract-SourceIndex.ps1` が抽出する主な情報 | `00_ソース解析レポート.md`・ファイル指名に効く理由 |
| :--- | :--- | :--- |
| **C# 共通（`.cs`）** | `namespace`、`<summary>` XMLコメント、先頭25行コメント、型宣言（次行の `: BaseClass` 継承も結合）、コンストラクタ（複数行DI引数も1行結合）、`private readonly` DIフィールド、`new ...Logic/Dao/Service/Window/ViewModel` 配線行、DB関連（`StringBuilder`/`CommandType.StoredProcedure`/`DataTable`/`DbManager`/`DbExecutor`/`usp_*`）、文字コード（`Encoding.GetEncoding`/`RegisterProvider`） | DIあり・なし双方の依存グラフと継承元基底クラス（`BaseController` / `BaseViewModel`）、独自DB基盤、ストアド呼び出しを一目で把握でき、プロンプト1で呼び出し先ファイルを取りこぼさない。 |
| **ASP.NET MVC（`.cs` / `.cshtml` / `.js`）** | Controller属性（`[Route]`/`[HttpGet]`/`[HttpPost]`/`[Authorize]`/`[ValidateAntiForgeryToken]`/`[Bind]`）、ViewModelのDataAnnotations（`[Required]`/`[StringLength]`/`[RegularExpression]`/`[ReadOnly]`）、`ModelState`/`ViewBag.`/`ViewData[`/`TempData[`/`Session[`、`.cshtml` の `@model`/`BeginForm`/`asp-action`/`HiddenFor`/`DropDownListFor`/`disabled`/`<script src=...>`、画面固有 `.js` の関数・`$.ajax`/`fetch`/URL/`.validate` | 「Controller ＋ ViewModel ＋ `.cshtml` ＋ 画面固有 `.js`」の対応関係が `raw_index.txt` にそのまま現れるため、AIが画面固有 `.js` を指名漏れするのを防げる。 |
| **WPF（`.xaml` / `.xaml.cs` / `.cs`）** | `.xaml` の `x:Class`/`Title`/`Header`/`DataContext`/`x:Name`/`{Binding}`/`UpdateSourceTrigger`/`Converter`/`StaticResource`/`Command=`/イベント属性（`Click`/`Loaded`/`SelectionChanged`/`Closing` 等）/`<DataGrid`/`SelectedItem`、`.cs` の `ICommand`/`RelayCommand`/`INotifyPropertyChanged`/`IValueConverter`/`OnPropertyChanged`/`SetProperty`/`ShowDialog`/`MessageBox.Show`/`VisualTreeHelper`、イベントハンドラ（`object sender, ...EventArgs`） | `.xaml` に `Command=` と `SelectionChanged=`/`Click=` が同居している事実と `.xaml.cs` のハンドラ実装が索引に現れるため、AIが「純MVVM」と誤認して `.xaml.cs` や `*Converter.cs` を読み落とすのを構造的に防止できる。 |
| **Spring Boot（`.java` / `.html` / `.jsp` / `.xml`）** | `.java` の `package`、Javadoc、`@Controller`/`@Service`/`@Mapper`/`@GetMapping`/`@PostMapping`/`@Transactional`/`@Valid`/`@Pattern` 等、クラス・メソッド宣言、`private final` DIフィールド、`model.addAttribute`/`bindingResult`；Thymeleaf `.html` / `.jsp` の `th:action`/`th:object`/`th:field`/`hidden`/`<select`/`disabled`/`<script src=`；`*Mapper.xml` の `<mapper`/`<select`/`<update`/`<if test=`/`${...}`；`pom.xml` | Java の Controller・Form・Service・Mapper と、HTML テンプレート・画面JS・`*Mapper.xml`（動的SQL）の対応関係が一目で分かり、`*Mapper.xml` や画面 `.js` の指名漏れを防ぐ。 |
| **リソース・設定・SQL（`.resx` / `.config` / `.properties` / `.yml` / `.sql`）** | `.resx` の `<data name>`＋`<value>` プレビュー、`Web.config`/`App.config`/`application.properties`/`application.yml` の設定キー（**パスワード・シークレット値は `***MASKED***` へ自動マスク**）、`.sql` の `CREATE/ALTER PROCEDURE/VIEW/FUNCTION` | エラーメッセージキー（`MSG_E004` / `MSG_PO_E004` 等）の実文言やストアド定義ファイルの存在が地図に載るため、文言突合・ストアド追従の追加指名が的確になる。 |
| **自動除外（枝刈り対象）** | `bin`/`obj`/`packages`/`target`/`build`/`.gradle`/`.mvn`/`.idea`/`.git`/`.vs`/`node_modules`/`TestResults`、`*.Designer.cs`/`*.g.cs`/`*.g.i.cs`/`AssemblyInfo.cs`、`*.min.js`/`lib/`/`vendor/`/`webjars/`/`jquery*`/`bootstrap*`/`modernizr*` 等の外部JS、`packages.config`、`logback*.xml` | ノイズを徹底削減し、中規模ソリューション／プロジェクトでも `raw_index.txt` を 100KB 前後の高密度な地図に収める。 |

> [!TIP]
> **巨大ソリューション／マルチモジュールで `raw_index.txt` が 120KB を超えた場合**
> `Extract-SourceIndex.ps1` は出力が 120KB を超えると自動で警告を表示する。その場合は `-TargetSubFolder` で対象プロジェクト単位に分割抽出する。
> ```powershell
> powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"
> ```

### 2-2. 巨大 Fat Controller（100KB超）に対する行範囲スライス（`:開始行-終了行`）活用法

SI現場のレガシー案件では、`OrderFlow.Web/Controllers/OrderController.cs`（や巨大 Spring Boot Controller）のように1ファイルだけで 3,000〜5,000行（100KB〜200KB超）に達する **Fat Controller** が珍しくない。これを丸ごと添付すると、たった1ファイルで Web版 M365 Copilot の **内部RAGチャンク落ち（Lost in the Middle）** の閾値（100〜150KB）を突き破り、中盤の条件分岐が読み落とされる。

この対策として、`raw_index.txt` に出力された各メソッドの `L{行番号}:` を確認し、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) の **`:開始行-終了行` スライス指定** を使って「対象アクション周辺＋クラス先頭（フィールド・コンストラクタ）」だけを抜粋投入する。

```powershell
# Fat Controller（OrderController.cs）の全体は入れず、クラス宣言部（1-60行）と対象アクション（420-610行）だけを行番号維持で抜粋する例
$nominated = @'
OrderFlow.Web/Controllers/OrderController.cs:1-60
OrderFlow.Web/Controllers/OrderController.cs:420-610
OrderFlow.Web/Models/ShipmentEntryViewModel.cs
OrderFlow.Web/Logics/ShipmentLogic.cs
OrderFlow.Web/Common/BaseController.cs
'@
Set-Clipboard -Value $nominated
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard
```

出力される `nominated_sources_utf8.txt` は、`==== FILE: OrderFlow.Web/Controllers/OrderController.cs [L420-L610] (Encoding: ..., Lines: 191/2450) ====` の境界ヘッダとともに元ファイル通りの行番号（`L420:`〜`L610:`）を保持するため、プロンプト2・3での行番号指摘が一切ズレない。

---

## 3. ASP.NET MVC（.NET Framework 4.x / ASP.NET Core MVC 混在）編

リファレンスシステムとして、社内基幹「受発注・出荷指示管理システム」 **`OrderFlow.Web`**（C# 7.3 / .NET Framework 4.8 / ASP.NET MVC 5 + jQuery 3.x + 社内独自 `DbManager`、DIコンテナなし、一部 Shift-JIS 混在）を用いる。

### 3-1. 必須同時指名「4＋2点セット」（5〜8ファイル枠の定石）

ASP.NET MVC の画面不具合・単体テスト・逆引き設計書精査では、プロンプト1の指名結果に以下の **「基本4点セット＋バックエンド2点セット」** が揃っているかを人間が必ず目視チェックする（不足していればプロンプト2投入前に手元で補って変換する）。

| 枠 | 分類 | `OrderFlow.Web`（出荷指示登録画面）の指名例 | ここで見抜くべき核心 |
| :--- | :--- | :--- | :--- |
| **必須1** | **Controller** | `OrderFlow.Web/Controllers/ShipmentController.cs` | `[HttpGet]`/`[HttpPost]`、`ModelState`、エラー再描画時の `ViewBag` 再設定、`TempData`/`Session`、ロール判定（Q&A反映） |
| **必須2** | **ViewModel** | `OrderFlow.Web/Models/ShipmentEntryViewModel.cs` | `[Required]`/`[StringLength]`/`[RegularExpression]`/`[Bind]`/`[ReadOnly]`、プロパティ型（`int` vs `decimal`） |
| **必須3** | **Razor View** | `OrderFlow.Web/Views/Shipment/Entry.cshtml` | `@model`、`Html.BeginForm`、`Html.HiddenFor`、`disabled`/`readonly`、`Html.DropDownListFor`、`ViewBag` 参照、読込JS |
| **必須4** | **画面固有 JS** | `OrderFlow.Web/Scripts/app/shipment-entry.js` | クライアント側独自バリデーション正規表現、`$.ajax` 送信URL・パラメータ、ボタン活性制御 |
| **＋1** | **業務Logic / DAO** | `OrderFlow.Web/Logics/ShipmentLogic.cs`<br>`OrderFlow.Web/Dao/ShipmentDao.cs` | 業務計算・数量パース、`StringBuilder` 動的SQL、ストアド呼び出し、`DataRow` の `DBNull` 処理 |
| **＋2** | **共通基盤 / リソース** | `OrderFlow.Web/Common/BaseController.cs`<br>`OrderFlow.Web/Resources/Messages.resx` | 暗黙トランザクション・認可・例外ログ、`MSG_E004` 等の実メッセージ文言 |

> [!NOTE]
> **ASP.NET Core MVC 混在・移行案件での読み替えポイント**
> - Razor View：HtmlHelper（`Html.BeginForm` / `Html.HiddenFor`）に加えて TagHelper（`<form asp-action="...">` / `<input type="hidden" asp-for="RowVersion" />`）を突合対象にする。
> - バインディング制御：`[Bind(Include = "...")]` に加え、`[BindNever]` や `[FromBody]`/`[FromForm]` の不一致を確認する。
> - DI・共通基盤：`BaseController` での `new DbManager()` の代わりに、コンストラクタDIのサービス登録（`Program.cs` / `Startup.cs`）や ActionFilter を指名候補に含める。

### 3-2. ASP.NET MVC の5大重点検証ポイント（罠と突合観点）

#### ポイント M-1：Fat Controller 内のトランザクション・例外処理と分割提案の抑止
- **現場の罠**：`OrderFlow.Web/Controllers/OrderController.cs` のような数千行の Fat Controller では、1アクション内にバリデーション・業務計算・トランザクション制御・画面ドロップダウン再構築がベタ書きされている。丸ごと添付すると内部RAGチャンク落ちで中盤の分岐を読み飛ばし、さらに修正プロンプトでAIが勝手に「Service層分離」「DIコンテナ新設」を提案して既存構造を壊す。
- **突合・運用ルール**：
  1. `Convert-SourceToUtf8Text.ps1` の `:開始行-終了行` で対象アクション周辺を抽出し、呼び出し先の `Logic`/`Dao` と `Common/BaseController.cs` を同時指名する。
  2. トランザクション境界が `BaseController` 側にあるのか、アクション内で `Db.BeginTransaction()` しているのかを確認し、**実不具合** の修正時は「Controller分割・DI導入禁止、対象アクション内の既存作法踏襲」を徹底する。

#### ポイント M-2：`ModelState` / DataAnnotations と画面固有 jQuery/JS バリデーションの二重実装・乖離
- **現場の罠**：DB列 `T_SHIPMENT.SHIP_QTY` は `DECIMAL(10,2)`（小数2桁まで許可）かつ ViewModel でも `decimal ShipQty` なのに、画面固有 JS（`shipment-entry.js`）や `ShipmentLogic.cs` の一部が旧仕様のまま整数前提でチェックしており、`12.5` を入力すると画面側で弾かれる（または逆にJSが緩すぎてPOST後に例外が出る）。

```csharp
// OrderFlow.Web/Models/ShipmentEntryViewModel.cs（抜粋）
[Display(Name = "出荷数量")]
[Required(ErrorMessageResourceType = typeof(Messages), ErrorMessageResourceName = "MSG_E001")]
[Range(typeof(decimal), "0.01", "99999999.99")]
public decimal ShipQty { get; set; }
```
```javascript
// OrderFlow.Web/Scripts/app/shipment-entry.js（抜粋：二重検証の乖離バグ例）
function validateEntry() {
    var qty = $("#ShipQty").val();
    // 罠：旧仕様の整数チェックが残存し、小数 "12.5" をクライアント側で弾いてしまう
    if (!/^\d+$/.test(qty)) {
        alert("出荷数量は半角数字で入力してください。");
        return false;
    }
    return true;
}
```
- **突合観点**：「画面固有 `.js`」「ViewModel（DataAnnotations）」「Controller（`ModelState.AddModelError`）」「Logic/DB定義（`DECIMAL(10,2)` 等）」の**4層で、必須条件・桁数・小数可否・相関チェックが一致しているか**を必ず並べて突合する。Controller＋ViewModel だけ見て「①問題なし」と誤判定するのが典型的な事故である。

#### ポイント M-3：`!ModelState.IsValid` エラー再描画時の `ViewBag` / `ViewData` 再設定漏れと `TempData` / `Session` 消失罠
- **現場の罠**：強型付けViewModelに選択肢リストを入れず `ViewBag.WarehouseList` 等で渡している画面で、`[HttpGet]` 時にはセットしているが `[HttpPost]` の `!ModelState.IsValid`（または業務エラー）で `return View(model)` する経路に再設定を書き忘れ、**バリデーションエラーが起きた瞬間だけ Razor の `DropDownListFor` が `NullReferenceException` で落ちる**。また、`TempData["SearchCond"]` は1回読むと消えるため、画面内の Ajax 通信（`/Shipment/GetStockSummary`）やブラウザ二重操作で消失する。

```csharp
// OrderFlow.Web/Controllers/ShipmentController.cs（抜粋：典型的な再設定漏れ）
[HttpPost]
[ValidateAntiForgeryToken]
public ActionResult Entry(ShipmentEntryViewModel model)
{
    if (!ModelState.IsValid)
    {
        // 罠：ここで ViewBag.WarehouseList = _logic.GetWarehouseSelectList(); を再設定していない！
        // 正常系GETしか見ないと見逃すが、入力エラー再描画時に Entry.cshtml で Null 例外が発生する。
        return View(model);
    }
    ...
}
```
- **突合観点**：`[HttpPost]` 内のすべての `return View(...)` パスにおいて、`[HttpGet]` と同等の `ViewBag`/`ViewData` 再設定が行われているかを確認する。再設定漏れは **⑤ソースの不具合**、テスト時のセッションタイムアウトや多重タブ操作による `Session`/`TempData` 消失は **③テスト実施ミス** と明確に切り分ける。

#### ポイント M-4：`<input type="hidden">`（`Html.HiddenFor`）欠落、`disabled` 属性、`[Bind]` / `[ReadOnly]` によるPOST時プロパティ・`RowVersion` 消失
- **現場の罠**：編集画面で表示専用にしたい項目に `disabled="disabled"` を付けると HTML 仕様上フォーム送信されない。さらに主キー `OrderId` や楽観排他制御用の `RowVersion` に `@Html.HiddenFor` を書き忘れたり、Controller の `[Bind(Include = "...")]` に新規追加項目を入れ忘れたりすると、**POST受領時にプロパティが `null` / `0` に巻き戻り、楽観排他エラーやDBの0上書きデグレ**を起こす。

```html
@* OrderFlow.Web/Views/Shipment/Entry.cshtml（抜粋：POST時値消失の典型例） *@
@using (Html.BeginForm("Entry", "Shipment", FormMethod.Post))
{
    @Html.AntiForgeryToken()
    @Html.HiddenFor(m => m.OrderId)
    @* 罠1：RowVersion の @Html.HiddenFor(m => m.RowVersion) が欠落しており排他チェック時に常に null になる *@

    @* 罠2：編集不可にするつもりで disabled を付けたため、POST時に ShipType が送信されず null になる *@
    @Html.DropDownListFor(m => m.ShipType, (IEnumerable<SelectListItem>)ViewBag.ShipTypeList, new { disabled = "disabled" })
}
```
- **突合観点**：ViewModel にプロパティがあるだけで安心せず、**POST先アクションの引数ViewModelの全プロパティが、`.cshtml` の `<form>` 内に送信可能な形で存在するか**（`disabled` の場合は `readonly` または対応 `HiddenFor` 併設があるか、`[Bind]` ホワイトリストから漏れていないか）を1項目ずつ突合する。

#### ポイント M-5：Shift-JIS（CP932）混在と .NET Core 移行時の `CodePagesEncodingProvider` 罠
- **現場の罠**：長寿システムでは一部 `.cs`/`.cshtml`/`.js`/`.resx` が Shift-JIS（CP932）のまま残存し、M365 Copilot に直接添付すると日本語コメントやメッセージ定義が文字化けしてAIのハルシネーションを誘発する。また、CSV/固定長外部連携で `Encoding.GetEncoding("Shift_JIS")`（または `932`）を使うコードを .NET Framework 4.x から ASP.NET Core（.NET 6/8）へ移行した際、起動時の `Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);` が抜けて実行時 `ArgumentException` / `NotSupportedException` で落ちる。
- **突合・運用ルール**：
  1. ソース添付時は必ず [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を通し、自動文字コード判別済みの **BOMなしUTF-8 `.txt`** として投入する。
  2. CSV/ファイル連携の不具合調査時は、`raw_index.txt` で抽出された `Encoding.GetEncoding` / `RegisterProvider` 行を起点に文字コードと改行コード（CRLF/LF）・外字扱いを確認する。

---

## 4. WPF（コードビハインド主体レガシー〜MVVM混在）編

リファレンスシステムとして、物流拠点向け「在庫引当・出荷検品クライアント」 **`WarehouseClient.Wpf`**（C# 7.3 / .NET Framework 4.8 / WPF、初期コードビハインド実装に後から MVVM［ViewModel + `RelayCommand`］を継ぎ足したハイブリッド構成、社内独自 `DbExecutor`、一部 Shift-JIS 混在）を用いる。

### 4-1. 必須同時指名「3＋2点セット」と **`.xaml.cs` 除外厳禁ルール**

国内SI現場の WPF アプリで最も危険な落とし穴は、**Copilot が「WPF＝純粋なMVVMアーキテクチャ」と思い込み、`.xaml.cs`（コードビハインド）を指名ファイルリストから勝手に省いてしまう現象**である。

実際の現場コードでは、「初期画面は `.xaml.cs` の `Click`/`SelectionChanged`/`Window_Loaded` で組み、後から追加された機能だけ `StockAllocationViewModel.cs`＋`RelayCommand` で実装した」ハイブリッド構造が大半を占める。`.xaml.cs` を読まずに ViewModel だけ見て「実装不備なし（①）」と判定すると、ビハインド側で行われている画面値の直接上書きや `DataContext` 再生成を100%見落とす。

したがって WPF 調査時は、**「基本3点セット（`.xaml.cs` 省略厳禁）＋拡張2点セット」** の同時指名を絶対ルールとする。

| 枠 | 分類 | `WarehouseClient.Wpf`（在庫引当・出荷検品画面）の指名例 | ここで見抜くべき核心 |
| :--- | :--- | :--- | :--- |
| **必須1** | **XAML View** | `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml` | `x:Class`、`DataContext`、`{Binding}` パス、`UpdateSourceTrigger`、`Converter`、`Command=` とイベント属性（`SelectionChanged=`/`Click=`）の同居、`KeyBinding` |
| **必須2** | **コードビハインド（省略厳禁）** | `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs` | `Window_Loaded` での `DataContext` 初期化、`SelectionChanged`/`Click` でのUI直接操作・ViewModel上書き、`ShowDialog()`/`MessageBox.Show()` の `Owner` 指定有無 |
| **必須3** | **ViewModel（明細行VM含む）** | `WarehouseClient.Wpf/ViewModels/StockAllocationViewModel.cs` | 公開プロパティ名・型、`OnPropertyChanged`/`SetProperty` 発火有無、`ObservableCollection`、`SelectedAllocation`、`RelayCommand` の `CanExecute` |
| **＋1** | **Converter（XAML参照時必須）** | `WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs` | 色変化・表示切替の業務閾値ロジック、`null`/`DependencyProperty.UnsetValue` 処理、`TwoWay` 時の `ConvertBack` 有無 |
| **＋2** | **Logic / DAO / 基盤 / リソース** | `WarehouseClient.Wpf/Logics/StockAllocationLogic.cs`<br>`WarehouseClient.Wpf/Dao/StockDao.cs`<br>`WarehouseClient.Wpf/Common/BaseViewModel.cs`<br>`WarehouseClient.Wpf/Properties/Resources.resx` | ロット引当計算、ストアド `usp_AllocateLotStock` 呼び出し、`DataRow` の `DBNull` ガード、エラー文言キー（`ERR_LOT_SHORTAGE` 等） |

### 4-2. WPF の4大重点検証ポイント（罠と突合観点）

#### ポイント W-1：`.xaml.cs` イベントハンドラと ViewModel `ICommand` の二重発火・状態上書き競合
- **現場の罠**：`<DataGrid SelectedItem="{Binding SelectedAllocation}" SelectionChanged="AllocationGrid_SelectionChanged">` のように、**同一コントロールに MVVM バインディングとコードビハインドのイベントハンドラが同居**している。行切替時に ViewModel の `SelectedAllocation` setter で入力欄を初期化した直後、`.xaml.cs` の `AllocationGrid_SelectionChanged` がテキストボックスや別プロパティを上書きして値が狂う（または `BtnPrintSlip_Click` と `Command` が競合して二重処理される）。

```xml
<!-- WarehouseClient.Wpf/Views/StockAllocationWindow.xaml（抜粋：混在実装の例） -->
<DataGrid x:Name="AllocationGrid"
          ItemsSource="{Binding AllocationItems}"
          SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}"
          SelectionChanged="AllocationGrid_SelectionChanged"
          AutoGenerateColumns="False" />
```
```csharp
// WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs（抜粋：ビハインド側の上書き罠）
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    // 罠：ViewModel の SelectedAllocation setter が最新残数をセットした直後に、
    // 旧来コードビハインドが残存しており TextBox.Text を直接書き換えてバインディング値を上書きする
    if (AllocationGrid.SelectedItem != null)
    {
        TxtStatusMemo.Text = "選択中";
    }
}
```
- **突合観点**：`.xaml` に書かれたイベント属性（`SelectionChanged=` / `Click=` / `Loaded=` / `TextChanged=`）と、対応する `.xaml.cs` ハンドラの処理順・対象プロパティを ViewModel の setter / `ICommand` と突き合わせる。なお修正時は、**`.xaml.cs` の全廃や外部MVVMライブラリ導入は禁止し、既存ハイブリッド構成のまま最小差分で競合を解消する**。

#### ポイント W-2：`{Binding}` パス誤り・`DataTemplate` 内の `DataContext` 切り替わりによるサイレント失敗と `OnPropertyChanged` 漏れ
- **現場の罠**：WPF のバインディングは、プロパティ名を1文字間違えても（例：`AvailableQty` を `AvalableQty` と誤記）、`DataGridTemplateColumn` 内の `DataContext` が画面全体VM（`StockAllocationViewModel`）から行アイテムVM（`StockLotRowViewModel`）へ切り替わって親コマンド（`ExecuteAllocateCommand`）に届かなくなっても、**実行時例外を投げず画面が空欄／無反応になるだけ（サイレント失敗）**である。Visual Studio の出力ウィンドウに `System.Windows.Data Error: 40 : BindingExpression path error` が出るだけで終わる。また、ViewModel 側でフィールドを直接書き換えて `OnPropertyChanged`（`SetProperty`）を呼ばず画面表示が更新されないバグも頻発する。
- **突合観点**：
  1. XAML の全 `{Binding ...}` パスを、**どの階層の `DataContext`（Window直下VMか、行アイテムVMか、`RelativeSource AncestorType=Window` が必要か）** に属するかまで含めて、C#の公開プロパティ名と1文字単位で突合する。
  2. 値変更後に画面へ反映されない事象では、対象プロパティの setter および関連計算プロパティに対する `OnPropertyChanged(nameof(...))` 呼び出し有無を必ず確認する。

#### ポイント W-3：`TextBox` 既定 `UpdateSourceTrigger=LostFocus` 起因の Fキー／ツールバー押下時未反映と `IValueConverter` の罠
- **現場の罠**：WPF の `TextBox.Text` バインディングは既定値が `UpdateSourceTrigger=LostFocus` である。倉庫端末のようにキーボード操作主体（数量入力直後にフォーカスを外さず `F5` キーで `KeyBinding` 経由の `ExecuteAllocateCommand` を発火、あるいはフォーカスを奪わない `ToolBar` ボタンを押下）の画面では、**画面上は新しい数量が表示されているのに ViewModel の `InputAllocateQty` には古い値（または `0`）のまま登録処理が走る**という典型バグが起きる。
  また、`QuantityWarningBrushConverter.cs` のような `IValueConverter` に業務上の警告判定閾値が隠れており、XAML と ViewModel だけ見ても色変化バグの原因に辿り着けない。`TwoWay` バインディングに `ConvertBack` が `throw new NotImplementedException()` のままの Converter を当てて入力時に落ちるケースもある。

```xml
<!-- WarehouseClient.Wpf/Views/StockAllocationWindow.xaml（抜粋：LostFocus 罠） -->
<Window.InputBindings>
    <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
</Window.InputBindings>

<!-- 罠：UpdateSourceTrigger=PropertyChanged が無いため、入力直後の F5 押下時に古い値が登録される -->
<TextBox x:Name="TxtAllocateQty"
         Text="{Binding InputAllocateQty}" />
```
- **突合観点**：
  1. 数値・検索条件を入力する `TextBox` で、ショートカットキー（`KeyBinding`）やツールバーからコマンド実行する画面では、`UpdateSourceTrigger=PropertyChanged`（またはコマンド実行前のフォーカスコミット）があるか必ずチェックする。
  2. XAML に `Converter={StaticResource ...}` が出てきたら、該当 `*Converter.cs` を必ず指名枠に含め、閾値・`null`/`UnsetValue` ガード・`TwoWay` 時の `ConvertBack` 実装を確認する。

#### ポイント W-4：`DataGrid` の `SelectedItem` null ガード・テンプレート列チェックボックス・`ShowDialog()` / `MessageBox.Show()` 直呼びの判定線引き
- **現場の罠**：`DataGrid` 未選択状態で登録・詳細ボタンを押した際の `SelectedAllocation == null` による `NullReferenceException`、`DataGridTemplateColumn` 内の `<CheckBox>` が既定でセル編集確定までバインド反映されない問題、`VisualTreeHelper` で無理やりセルを探すコードの脆弱性、さらに `.xaml.cs` や ViewModel からの `new SubWindow().ShowDialog()` / `MessageBox.Show()` 直呼びが絡み合う。
- **重要な判定線引き（過剰品質の切り捨て vs 実害バグの修正）**：
  上流AIレビューやAI生成テストケースは、「`MessageBox.Show()` や `ShowDialog()` を直呼びしているのはMVVM違反なので `IDialogService` を導入せよ」と指摘しがちだが、レガシー保守現場でこれを真に受けると大規模リファクタ地獄に陥る。以下の基準で明確に切り分ける。

| 事象 | 判定区分（シナリオ2 / シナリオ1） | 対応方針 |
| :--- | :--- | :--- |
| 実害のない `MessageBox.Show()` / `ShowDialog()` 直呼びへの「純MVVM化・`IDialogService` 導入・テスタビリティ改善」指摘 | **② 過剰品質** / **区分C（C-2: 過剰品質）** | 既存ハイブリッド構成の標準作法として対象外化・却下する。 |
| `SelectedAllocation == null` チェック欠落による `NullReferenceException` | **⑤ ソースの不具合** / **区分A（実不整合）** | コマンド先頭または `CanExecute` に最小差分の null ガードを追加する。 |
| `ShowDialog()` 時の `Owner = this` 未指定（モーダル子画面が親ウィンドウの裏に隠れて操作不能になる実害） | **⑤ ソースの不具合** / **区分A（実不整合）** | `dialog.Owner = this;` の1行追加など最小差分で修正する。 |
| `DataGridTemplateColumn` 内チェックボックスの `UpdateSourceTrigger=PropertyChanged` 漏れによる即時未反映 | **⑤ ソースの不具合** / **区分A（実不整合）** | XAMLのチェックボックスバインディング属性を最小差分で修正する。 |

---

## 5. Java / Spring Boot（Spring MVC + Thymeleaf + MyBatis）編

リファレンスシステムとして、社内購買管理システム **`ProcureFlow.Boot`**（Java 17 / Spring Boot 3.x / Spring MVC + Thymeleaf + MyBatis、従来型SSR画面＋一部画面固有JS＋一部Shift-JISレガシーファイル混在）を用いる。

### 5-1. 必須同時指名「4＋2点セット」と **`*Mapper.xml` 省略厳禁ルール**

Spring Boot + MyBatis の業務システムで最も多い調査ミスは、**`PurchaseOrderMapper.java`（インターフェース）だけを読んで、実際の動的SQLが書かれている `PurchaseOrderMapper.xml` を指名漏れする** パターン、および **Thymeleaf テンプレート（`entry.html`）と画面固有 JS（`purchase-entry.js`）を外して Java 側だけで判定する** パターンである。

| 枠 | 分類 | `ProcureFlow.Boot`（購買・発注登録画面）の指名例 | ここで見抜くべき核心 |
| :--- | :--- | :--- | :--- |
| **必須1** | **Controller** | `src/main/java/com/example/procure/controller/PurchaseOrderController.java` | `@GetMapping`/`@PostMapping`、`@Valid`/`BindingResult`、エラー再描画時の `Model`（選択肢）再設定漏れ、ロール判定 |
| **必須2** | **Form / DTO** | `src/main/java/com/example/procure/form/PurchaseOrderForm.java` | Bean Validation（`@NotBlank`, `@Pattern`, `@Digits`）、`String` 入力と `BigDecimal` 変換の整合、`version` |
| **必須3** | **Thymeleaf HTML** | `src/main/resources/templates/purchase/entry.html` | `th:action`、`th:object`、`th:field`、`type="hidden"`（`orderId`/`version`）、`disabled` vs `readonly`、読込JS |
| **必須4** | **画面固有 JS** | `src/main/resources/static/js/purchase-entry.js` | クライアント側正規表現の二重バリデーション乖離、Ajax 送信URL・エラー表示 |
| **＋1** | **Service / Mapper.java** | `src/main/java/com/example/procure/service/PurchaseOrderService.java`<br>`src/main/java/com/example/procure/mapper/PurchaseOrderMapper.java` | `@Transactional(rollbackFor = ...)`、金額計算・`BigDecimal.compareTo` 境界値、例外処理 |
| **＋2** | **Mapper.xml / リソース / 設定** | `src/main/resources/mapper/PurchaseOrderMapper.xml`（**省略厳禁**）<br>`src/main/resources/messages.properties`<br>`src/main/resources/application.yml` | `<if test="...">` のOGNL罠、`${...}` SQLインジェクション／構文エラー、楽観排他更新件数、`MSG_PO_*` 文言 |

### 5-2. Spring Boot の5大重点検証ポイント（罠と突合観点）

#### ポイント SB-1：`BindingResult`・業務エラー再描画時の `Model`（プルダウン選択肢）再設定漏れ
- **現場の罠**：`@GetMapping` では `populateSelectLists(model)` で `orderTypes` / `discountTypes` を `Model` に詰めているのに、`@PostMapping` の `bindingResult.hasErrors()` や `try { ... } catch (BusinessException e)` 側の `return "purchase/entry";` で `populateSelectLists(model)` を呼び忘れ、**エラー再描画時に Thymeleaf の `th:each="opt : ${orderTypes}"` が空や例外になる**。
- **突合観点**：Controller 内の **すべての `return "purchase/entry";` 経路** に `populateSelectLists(model)` が入っているかを全分岐で確認する。

#### ポイント SB-2：Bean Validation / 画面固有JS の二重検証乖離と `BigDecimal.compareTo` 境界値罠
- **現場の罠**：DB定義 `UNIT_PRICE DECIMAL(10,2)` は小数2桁まで許可しているのに、`PurchaseOrderForm.java` の `@Pattern(regexp = "^\\d+$")` や `purchase-entry.js` の `/^\d+$/` が整数のまま残存し小数単価が登録できない。また、`BigDecimal` の金額判定で **`>= 100,000`（`subtotal.compareTo(THRESHOLD) >= 0`）にすべき箇所を `> 0` と誤記し、`100,000円` ちょうどが境界値バグになる**。
- **突合観点**：`purchase-entry.js`・`PurchaseOrderForm.java`・`PurchaseOrderService.java`・DB定義の4層で正規表現・範囲境界（`>= 0` vs `> 0`）を並べて突合する。

#### ポイント SB-3：Thymeleaf `th:field` hidden（楽観排他 `version`）欠落・`disabled` 属性による POST 値 `null` 消失
- **現場の罠**：`<form th:object="${form}">` 内に `<input type="hidden" th:field="*{version}" />` が漏れていると、編集POST時やエラー再送信時に `form.version` が `null` になり楽観排他更新が失敗する。また、`<select disabled="disabled" th:field="*{orderType}">` にするとブラウザから値が送信されず `@NotBlank` エラーや `null` 上書きが起きる。
- **突合観点**：`PurchaseOrderForm` の全フィールドと `entry.html` の `th:field` / `hidden` / `disabled` を1対1で突合する。

#### ポイント SB-4：`@Transactional` 既定挙動（検査例外でロールバックされない）と共通例外ハンドラ
- **現場の罠**：Spring の `@Transactional` は既定では **非検査例外（`RuntimeException` / `Error`）のみロールバック** し、`throws IOException` や独自検査例外 `BusinessCheckedException` では**コミットされてしまう**（DB不整合の温床）。
- **突合観点**：外部I/Oや独自検査例外を投げるServiceメソッドに `@Transactional(rollbackFor = Exception.class)` が付いているか、および Service 内で `try-catch` して例外を握りつぶしていないかを確認する。

#### ポイント SB-5：MyBatis `*Mapper.xml` の OGNL 1文字比較罠（`orderType == '1'`）と `${}` 罠
- **現場の罠**：MyBatis XML の動的SQLで `<if test="orderType == '1'">` と書くと、OGNL式は `'1'` を `String` ではなく **`char` 型（文字コード49）** として評価するため、`String` 型の `"1"` と型不一致になり条件が常に `false` になる（検索条件が効かない）。正しくは `<if test="orderType == '1'.toString()">` または `<if test='orderType == "1"'>` である。また、`ORDER BY ${sortColumn}` のように `${}` を使っている箇所はSQLインジェクション・構文エラーリスクが高い。

```xml
<!-- src/main/resources/mapper/PurchaseOrderMapper.xml（典型バグ例） -->
<!-- 罠：OGNLではシングルクォート1文字 '1' が char と解釈され、String "1" と一致しない -->
<if test="orderType != null and orderType == '1'">
    AND ORDER_TYPE = '1'
</if>
```
- **突合観点**：検索不具合やSQL異常の調査時は必ず `*Mapper.xml` を指名枠に含め、`<if test="...">` のクォート（1文字比較）と `${...}` vs `#{...}` の使い分け、`<update>` の `WHERE VERSION = #{version}` 更新件数（`0` なら排他例外）を確認する。

---

## 6. 共通バックエンド編（全スタック共通の4大重点検証ポイント）

画面層（ASP.NET MVC / WPF / Spring Boot）の奥にある業務ロジック・DAO・Mapper・共通基盤層には、全スタックに共通する4つの典型的な罠（`B-1`〜`B-4`）が存在する。

### 6-1. B-1：独自DBラッパー（`DbManager` / `DbExecutor`）や基底クラス・`@Transactional` の暗黙挙動
- **現場の罠**：`OrderFlow.Web/Common/BaseController.cs` ＋ `Common/DbManager.cs`、`WarehouseClient.Wpf/Common/BaseViewModel.cs` ＋ `Common/DbExecutor.cs`、あるいは Spring Boot の共通 `@ControllerAdvice` / `@Transactional` に、**暗黙のトランザクション境界・例外ログ出力・独自例外の握りつぶし**が実装されている。
- **検証・修正ルール**：
  - 初回作成する `00_ソース解析レポート.md` のセクション3に、必ずこれら共通基盤のファイルパスと役割を記録させる。
  - DB更新・例外発生系の調査では、業務クラスだけでなく共通基盤・設定ファイルも指名枠（5〜8ファイル）に含め、**「独自ラッパー内で例外が握りつぶされていないか」「ロールバック漏れがないか」**を確認する。
  - 修正差分生成時にAIが C# で `using (var conn = new SqlConnection(...))` を独自に書き始めたり、Spring Boot で勝手に JPA/Hibernate へ書き換えたりしたら即却下し、既存作法を100%踏襲させる。

### 6-2. B-2：`StringBuilder` / XML による動的SQL組み立て
- **現場の罠**：検索条件や更新SQLを `StringBuilder` や MyBatis XML の `if` 分岐で連結しており、特定条件の組み合わせ時だけ **先頭スペース欠落（`WHERE 1=1AND ...`）**、`WHERE 1=1` 漏れによる構文エラー、`LIKE` 検索でのワイルドカード記号（`%` / `_`）未エスケープ、OGNL 1文字比較不一致が顕在化する。

```csharp
// OrderFlow.Web/Dao/ShipmentDao.cs（抜粋：動的SQLの典型バグ例）
var sql = new StringBuilder();
sql.Append("SELECT SHIPMENT_ID, ORDER_ID, WAREHOUSE_CD, SHIP_QTY FROM T_SHIPMENT WHERE 1=1");
if (!string.IsNullOrEmpty(warehouseCd))
{
    // 罠：先頭スペースが抜けており、実行時SQLが "...WHERE 1=1AND WAREHOUSE_CD = @WarehouseCd" で構文エラーになる
    sql.Append("AND WAREHOUSE_CD = @WarehouseCd");
    parameters.Add(_db.CreateParameter("@WarehouseCd", warehouseCd));
}
```
- **検証・修正ルール**：複合条件検索や記号入力でエラーになるケースでは、`Dao` または `*Mapper.xml` を指名して全分岐の生成SQLとバインドパラメータ名をトレースさせる。修正時は **EF Core / Dapper / JPA への書き換えを厳禁** とし、既存作法のまま最小修正する。

### 6-3. B-3：ストアドプロシージャと型なし `DataTable` / `DataRow` の `DBNull.Value` ガード＆ `.sql` 追加指名ルール
- **現場の罠**：`CommandType.StoredProcedure`（例：`usp_GetAvailableStock` / `usp_AllocateLotStock`）で取得した型なし `DataTable` / `DataRow` をそのまま画面・ロジックへ回しているため、**列名タイポ（`row["ALLOC_QTY"]` vs `row["ALLOCATED_QTY"]`）** や **`DBNull.Value` に対する直接キャスト例外（`InvalidCastException`）** がコンパイル時に検知できない。また、端数丸めや引当優先順がストアド内部に書かれている場合、C# / Java コードだけ読んでもAIは計算仕様を推測（捏造）することしかできない。

```csharp
// WarehouseClient.Wpf/Dao/StockDao.cs（抜粋：DBNull ガード漏れ例）
foreach (DataRow row in dt.Rows)
{
    // 罠：DB列が NULL（DBNull.Value）のレコードで Convert.ToDecimal(row["ALLOCATED_QTY"]) が InvalidCastException を投げる
    var allocated = Convert.ToDecimal(row["ALLOCATED_QTY"]);
    // 正しくは row.IsNull("ALLOCATED_QTY") ? 0m : Convert.ToDecimal(row["ALLOCATED_QTY"]) のようにガードする
}
```
- **検証・指名ルール**：
  1. 指名した `Dao` / `Mapper` に `CommandType.StoredProcedure` や `usp_*` / ストアド呼び出しが含まれていた場合、推測で判定させず **必ず対応する `.sql` ファイル（またはストアド定義抜粋 `.txt`）を追加指名** し、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で変換して追加投入する。
  2. `DataTable`/`DataRow` 参照箇所は、**①ストアド／SELECT句の返却列名との完全一致**、**②`row.IsNull(...)` または `!= DBNull.Value` ガードの有無** を必須観点として突合する。

### 6-4. B-4：定数クラス・メッセージリソース（`.resx` / `.properties`）・設定（`.config` / `.yml`）の散在対策
- **現場の罠**：画面表示文言や業務上限値・区分コードが `*Const.cs`/`*Const.java`、`Messages.resx` / `Properties/Resources.resx`、`messages.properties`、`Web.config`/`App.config`/`application.yml` に散在しており、メッセージキー名だけでは設計書の期待文言と一致しているか判定できない。また、設定ファイルを生のままチャットに貼るとDB接続パスワード等の機密情報漏洩事故につながる。
- **検証・前処理ルール**：
  - `Extract-SourceIndex.ps1` および `Convert-SourceToUtf8Text.ps1` は、`.resx`・`.properties`・`.yml` の内容抽出と、**`.config` / `.properties` / `.yml` 内のパスワード・シークレット値自動マスク（`***MASKED***`）** に標準対応している。
  - 文言・閾値・設定キーに関わる検証では、必ず該当メッセージ定義やマスク済み設定ファイルを5〜8ファイル枠に含め、設計書側の文言揺れは **仕様要確認**、コード側の誤キー参照は **ソースの不具合** として厳密に仕分ける。

---

## 7. まとめ：アーキテクチャ別チェックリスト＆次章への導線

プロンプト1で Copilot が返したファイル指名リストを見たら、[`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を回す前に以下の5秒チェックを行うだけで、手戻りと誤判定を劇的に減らせる。

- [ ] **ASP.NET MVC か？** → `Controller` ＋ `ViewModel` ＋ `.cshtml` ＋ **画面固有 `.js`** の4点セット＋`Logic/Dao/BaseController/.resx` が揃っているか（100KB超の Fat Controller は `:開始行-終了行` でスライスしたか）。
- [ ] **WPF か？** → `.xaml` ＋ **`.xaml.cs`（省略厳禁）** ＋ `*ViewModel.cs` の3点セット＋使用中の `*Converter.cs`＋`Logic/Dao/BaseViewModel/.resx` が揃っているか。
- [ ] **Spring Boot か？** → `Controller` ＋ `Form` ＋ Thymeleaf `.html`（または `.jsp`）＋ **画面固有 `.js`** ＋ `Service` ＋ **`*Mapper.java`＋`*Mapper.xml`（省略厳禁）** ＋ `messages.properties` が揃っているか。
- [ ] **ストアド・文言・設定が絡むか？** → `.sql` / `.resx` / `.properties` / マスク済み `.config`・`.yml` が漏れていないか。
- [ ] **合計サイズは適正か？** → `Convert-SourceToUtf8Text.ps1` 実行後の `nominated_sources_utf8.txt`（＋設計書・抜粋テキスト合計）が **100〜150KB以内** に収まっているか。

---

### 関連ドキュメント・実践ワークフロー
- **前章**：[第2章：トークン制約と投入データ前処理ルール](02_context-optimization.md)
- **シナリオ1**：[第4章：逆引き詳細設計書・要確認チェックシートの一括精査](04_reverse-design-verification.md)
- **シナリオ2**：[第5章：解析レポート起点のファイル指名＋単体テスト4点突合](05_unit-test-4way-verification.md)
- **シナリオ3**：[第6章：ファイル指名型の原因調査と既存作法厳守の最小差分修正](06_targeted-bug-investigation.md)
- **実践サンプル（10系 MVC / 20系 WPF / 30系 Spring Boot）**：
  - MVC：[10 オンボーディング](../examples/10_mvc_onboarding.md) ｜ [11 シナリオ1](../examples/11_mvc_scenario1_reverse_design.md) ｜ [12 シナリオ2](../examples/12_mvc_scenario2_unit_test_4way.md) ｜ [13 シナリオ3](../examples/13_mvc_scenario3_bug_investigation.md)
  - WPF：[20 オンボーディング](../examples/20_wpf_onboarding.md) ｜ [21 シナリオ1](../examples/21_wpf_scenario1_reverse_design.md) ｜ [22 シナリオ2](../examples/22_wpf_scenario2_unit_test_4way.md) ｜ [23 シナリオ3](../examples/23_wpf_scenario3_bug_investigation.md)
  - Spring Boot：[30 オンボーディング](../examples/30_springboot_onboarding.md) ｜ [31 シナリオ1](../examples/31_springboot_scenario1_reverse_design.md) ｜ [32 シナリオ2](../examples/32_springboot_scenario2_unit_test_4way.md) ｜ [33 シナリオ3](../examples/33_springboot_scenario3_bug_investigation.md)
- **実作業用チートシート**：[`CHEATSHEET.md`](../CHEATSHEET.md) / [トップへ戻る（`README.md`）](../README.md)

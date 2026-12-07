# 【超入門ハンズオン】たった3ファイル・3ケースで体験する「はじめてのAI突合」完全ウォークスルー（10分お試し練習キット付き）

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第5章（シナリオ2本編）](../docs/05_unit-test-4way-verification.md)
>
> **実戦フルスペック版サンプル（慣れてから辞書代わりに）**：[ASP.NET MVC 実戦版（OrderFlow.Web）](sample_mvc_analysis_and_4way.md) ｜ [WPF 実戦版（WarehouseClient.Wpf）](sample_wpf_analysis_and_4way.md)

---

> [!TIP]
> **まずは「読むだけ（5分）」でも大歓迎です！**
> このページは、AI駆動開発や PowerShell にまだ慣れていない方が **「なんだ、これだけのことだったのか！」** と一発で仕組みを掴めるように、専門用語や複雑な業務処理を徹底的に削ぎ落とした超入門ハンズオンです。
> 1. まずはそのまま上から**紙芝居を読む感覚**で眺めるだけでも全体の流れが100%わかります。
> 2. 実際に手を動かしてみたい方は、すぐ下の **「10分お試し練習キット」** をコピペすると、自分の案件コードに一切触れずにデスクトップ上で安全に練習できます。

---

## 1. 今回のミニ題材：『商品マスタ 単価登録画面（MiniCatalog）』

難しい業務知識やレガシー特有のややこしい仕組みはいったん全部お休みして、**10秒でルールがわかる超シンプルなミニ画面**を使います。

### 業務ルール（たった2つだけ）
1. **仕入先チェック**：入力された仕入先コードがマスタ（テストDB想定：`SUP-01`, `SUP-02`）に存在しなければ、**「仕入先が未登録です。」** とエラーにする。
2. **セール割引計算**：割引区分プルダウン（`通常` / `セール10%引`）で **`セール10%引`** を選び、かつ単価が **1,000円以上** なら **10%割引** した最終単価を登録する（1,000円未満は割引なし）。

### 登場するソースファイル（たった3つだけ）

| # | ファイルパス | 行数 | 役割（ひとこと） | ちょっとした仕掛け |
| :---: | :--- | :---: | :--- | :--- |
| 1 | `Controllers/ProductController.cs` | 32行 | 画面の表示と「登録」ボタン押下を受け取る | UTF-8 保存 |
| 2 | `Views/Product/Entry.cshtml` | 22行 | 入力欄と割引区分プルダウン（**L14**）を描く | UTF-8 保存 |
| 3 | `Logics/ProductLogic.cs` | 34行 | 仕入先チェック（**L18**）と割引計算（**L26**）をする | **あえて Shift-JIS 保存**（文字化け解消も体験！） |

> **ポイント**：このページで使うプロンプトは「練習用の簡易版」ではなく、実際の現場で使う **[チートシート](../CHEATSHEET.md) と一言一句まったく同じ本番プロンプト（プロンプト0〜3）** です。ここで1回体験すれば、そのまま明日からの実務に使えます！

---

## 2. 【任意】10分お試し練習キット（デスクトップに安全な練習フォルダを1発作成）

「いきなり自分の案件フォルダで PowerShell を動かすのは少し緊張する…」という方は、下のブロックを **Windows PowerShell** にそのまま貼り付けて Enter を押してください。

デスクトップに **`ai_playbook_practice`** という練習専用フォルダが作られ、上記の3ファイル（うち1つは本当に Shift-JIS 保存）＋ミニ画面設計書＋3件の単体テスト表が自動で揃います。

> **安心ポイント**：このコマンドはデスクトップに新しい練習フォルダを1つ作るだけで、既存のファイルには一切触りません。終わったら下の「お片付けコマンド」1行で跡形もなく消せます。

```powershell
# ============================================================
# 10分お試し練習キット作成コマンド（Windows PowerShell 5.1 対応）
# デスクトップに ai_playbook_practice フォルダを安全に作成します
# ============================================================
$baseDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$sjis = [System.Text.Encoding]::GetEncoding(932)

foreach ($sub in @('MiniCatalog\Controllers', 'MiniCatalog\Views\Product', 'MiniCatalog\Logics')) {
    New-Item -ItemType Directory -Path (Join-Path $baseDir $sub) -Force | Out-Null
}

# 1. Controllers/ProductController.cs (32行・UTF-8)
$controllerCode = @'
using System.Collections.Generic;
using System.Web.Mvc;
using MiniCatalog.Logics;

namespace MiniCatalog.Controllers
{
    /// <summary>商品マスタ 単価登録画面コントローラ</summary>
    public class ProductController : Controller
    {
        [HttpGet]
        public ActionResult Entry()
        {
            ViewBag.DiscountList = new List<string> { "通常", "セール10%引" };
            return View();
        }

        [HttpPost]
        public ActionResult Entry(string productCode, string supplierCode, int price, string discountType)
        {
            ViewBag.DiscountList = new List<string> { "通常", "セール10%引" };
            var logic = new ProductLogic();
            var errorMessage = logic.ValidateAndRegister(productCode, supplierCode, price, discountType, out int finalPrice);
            if (!string.IsNullOrEmpty(errorMessage))
            {
                ViewBag.ErrorMessage = errorMessage;
                return View();
            }
            ViewBag.ResultMessage = string.Format("登録完了（最終単価: {0}円）", finalPrice);
            return View();
        }
    }
}
'@

# 2. Views/Product/Entry.cshtml (22行・UTF-8)
$viewCode = @'
@* 商品マスタ 単価登録画面 *@
@{ ViewBag.Title = "商品マスタ 単価登録"; }
<h2>商品マスタ 単価登録</h2>
@if (ViewBag.ErrorMessage != null)
{
    <p class="error">@ViewBag.ErrorMessage</p>
}
@using (Html.BeginForm("Entry", "Product", FormMethod.Post))
{
    <label>商品コード</label>
    <input type="text" name="productCode" maxlength="10" />
    <label>仕入先コード</label>
    <input type="text" name="supplierCode" maxlength="10" />
    <label>割引区分</label>@Html.DropDownList("discountType", new SelectList((System.Collections.IEnumerable)ViewBag.DiscountList))
    <label>単価（円）</label>
    <input type="number" name="price" />
    <button type="submit">登録</button>
}
@if (ViewBag.ResultMessage != null)
{
    <p class="success">@ViewBag.ResultMessage</p>
}
'@

# 3. Logics/ProductLogic.cs (34行・あえて Shift-JIS で保存！)
$logicCode = @'
using System.Collections.Generic;

namespace MiniCatalog.Logics
{
    /// <summary>商品単価チェック・割引計算ロジック（あえてShift-JIS保存）</summary>
    public class ProductLogic
    {
        // 練習用：登録済み仕入先マスタ（テストDB想定）
        private static readonly HashSet<string> ValidSuppliers = new HashSet<string> { "SUP-01", "SUP-02" };

        public string ValidateAndRegister(string productCode, string supplierCode, int price, string discountType, out int finalPrice)
        {
            finalPrice = price;
            if (string.IsNullOrWhiteSpace(productCode))
            {
                return "商品コードは必須です。";
            }
            if (!ValidSuppliers.Contains(supplierCode))
            {
                return "仕入先が未登録です。";
            }

            // 仕様：割引区分が「セール10%引」かつ単価1,000円以上なら10%割引
            if (discountType == "セール10%引")
            {
                if (price > 1000)
                {
                    finalPrice = (int)(price * 0.9);
                }
            }
            return string.Empty;
        }
    }
}
'@

# 4. ミニ画面設計書.txt
$specText = @'
# ミニ画面設計書：商品マスタ 単価登録画面（MiniCatalog）

1. 画面項目
   - 商品コード：テキスト入力（必須・最大10桁）
   - 仕入先コード：テキスト入力（必須・仕入先マスタに存在するコードのみ登録可）
   - 割引区分：プルダウン選択（「通常」または「セール10%引」の2択のみ）
   - 単価（円）：数値入力

2. 業務ルール
   - 仕入先コードが仕入先マスタに存在しない場合、エラーメッセージ「仕入先が未登録です。」を表示して登録しない。
   - 割引区分が「セール10%引」かつ単価が **1,000円以上** の場合、10%割引後の金額（整数切り捨て）を最終単価として登録する。
   - 単価が1,000円未満の場合は割引しない。
'@

# 5. ut_target_cases.txt (たった3件の単体テスト結果表・TSV形式)
$utText = @"
ケースNo`tテスト項目`t入力値`t期待結果`t実施結果`t画面エラー表示・補足メモ
TEST-01`t正常登録（通常）`t商品=P001 / 仕入先=SUP-99 / 単価=800 / 割引=通常`t「登録完了（最終単価: 800円）」が表示されること`tNG`t画面に赤字で「仕入先が未登録です。」と表示された（テストDBにはSUP-01, SUP-02のみ登録済み）
TEST-02`t割引区分 桁数超過エラー（AI生成ケース）`t商品=P001 / 仕入先=SUP-01 / 単価=800 / 割引=あいう...(100文字入力)`t桁数超過エラーが表示されること`t未確認`tAIが生成したテスト項目。画面上から入力しようとしたがプルダウンで手入力できない
TEST-03`tセール割引 境界値（ちょうど1,000円）`t商品=P002 / 仕入先=SUP-01 / 単価=1000 / 割引=セール10%引`t「登録完了（最終単価: 900円）」が表示されること`tNG`t画面に「登録完了（最終単価: 1000円）」と表示され、10%割引されなかった
"@

[System.IO.File]::WriteAllText((Join-Path $baseDir 'MiniCatalog\Controllers\ProductController.cs'), $controllerCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'MiniCatalog\Views\Product\Entry.cshtml'), $viewCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'MiniCatalog\Logics\ProductLogic.cs'), $logicCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ミニ画面設計書.txt'), $specText, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'ut_target_cases.txt'), $utText, $utf8NoBom)

Write-Host "練習キットを作成しました！ -> $baseDir" -ForegroundColor Green
```

#### 練習が終わったら綺麗に消す1行コマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice') -Recurse -Force
```

---

## 3. 4ステップ体験ウォークスルー（紙芝居ガイド）

ここからは、**Web版 Microsoft 365 Copilot Chat（職場アカウント）** をブラウザで開き、チャット欄の **「Think Deeper（深く考える）」** スイッチを ON にした状態で、4つのステップを順番に進めてみましょう。

```mermaid
flowchart LR
    S0["Step 0\n目次メモを作って\nAIに地図を書いてもらう\n(初回だけ)"]
    S1["Step 1\nテストNG 3件を見せて\n見るべきファイルを\nAIに指名してもらう"]
    S2["Step 2\n指名されたファイルだけ渡し\nすべてを疑って\n原因を仕分けてもらう"]
    S3["Step 3\n本当にバグだった1件だけ\n修正コードを出してもらう"]

    S0 --> S1 --> S2 --> S3
```

---

### Step 0：目次ファイル（`raw_index.txt`）を作ってAIに『地図（`00_ソース解析レポート.md`）』を書いてもらう

#### 🖥️ あなたがやること
1. PowerShell で [`scripts/Extract-CSharpSourceIndex.ps1`](../scripts/Extract-CSharpSourceIndex.ps1) を実行し、デスクトップに **`raw_index.txt`** を作ります（ソースコードの改変は一切行われません）。
2. Web版 M365 Copilot Chat（Think Deeper ON）に **`raw_index.txt`** を添付して、下の **プロンプト0** を送信します。
3. 返ってきた回答をメモ帳等にコピペして **`00_ソース解析レポート.md`** という名前で保存しておきます（この Step 0 は**プロジェクト初回に1回やるだけ**でOKです！）。

#### 📋 コピペするもの

**① PowerShell で目次ファイル（`raw_index.txt`）を作るコマンド**
```powershell
# 練習フォルダに対して Extract-CSharpSourceIndex.ps1 を実行（デスクトップに raw_index.txt を出力）
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\MiniCatalog'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-CSharpSourceIndex.ps1 -SolutionRoot $practiceRoot
```
> **VDI環境で `.ps1` ファイルの実行が禁止されている場合**：`& { <scripts/Extract-CSharpSourceIndex.ps1 の中身を貼り付け> } -SolutionRoot $practiceRoot` でそのまま実行できます。

<details>
<summary>👀 実際に作られる <code>raw_index.txt</code> の中身を見てみよう（たった2.5KB！ブラックボックスではありません）</summary>

スクリプトがやっているのは、このように **「各ファイルのクラス名・メソッド名・画面のフォームやコメントの行だけを抜き出して目次にする」** だけです。`Logics/ProductLogic.cs` が **Shift-JIS（CP932）** であることも自動で判別して、文字化けせずに読み取ってくれています。

```text
# C# Solution Source Structure Index (raw_index.txt)
# Scanned Files   : 3 files (Excluded auto-gen/library files: 0)
# By Extension    : .cs: 2, .cshtml: 1
# By Encoding     : Shift-JIS (CP932): 1, UTF-8 (No BOM): 2
# Total Size      : 2.5 KB (UTF-8 without BOM)

### [CS] Controllers/ProductController.cs (Encoding: UTF-8 (No BOM), Lines: 32)
  L5: namespace MiniCatalog.Controllers
  L7: /// 商品マスタ 単価登録画面コントローラ
  L8: public class ProductController : Controller
  L10: [HttpGet]
  L11: public ActionResult Entry()
  L13: ViewBag.DiscountList = new List<string> { "通常", "セール10%引" };
  L17: [HttpPost]
  L18: public ActionResult Entry(string productCode, string supplierCode, int price, string discountType)
  L21: var logic = new ProductLogic();

### [CS] Logics/ProductLogic.cs (Encoding: Shift-JIS (CP932), Lines: 34)
  L3: namespace MiniCatalog.Logics
  L5: /// 商品単価チェック・割引計算ロジック（あえてShift-JIS保存）
  L6: public class ProductLogic
  L11: public string ValidateAndRegister(string productCode, string supplierCode, int price, string discountType, out int finalPrice)
  L23: // 仕様：割引区分が「セール10%引」かつ単価1,000円以上なら10%割引

### [CSHTML] Views/Product/Entry.cshtml (Encoding: UTF-8 (No BOM), Lines: 22)
  L1: @* 商品マスタ 単価登録画面 *@
  L2: @{ ViewBag.Title = "商品マスタ 単価登録"; }
  L8: @using (Html.BeginForm("Entry", "Product", FormMethod.Post))
  L14: <label>割引区分</label>@Html.DropDownList("discountType", new SelectList((System.Collections.IEnumerable)ViewBag.DiscountList))
```
</details>

**② Copilot へ送るプロンプト（プロンプト0：添付 `raw_index.txt`）**
~~~text
添付したソース構造リストを読み込み、今後の単体テスト検証や不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View または XAML+CodeBehind/ViewModel]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.cs/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス（ViewModel / Service / Logic / DAO / Repository / Entity / 共通クラス）
3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
~~~

#### 🤖 Copilotから返ってくる回答（やさしい解説つき）

Copilot は `raw_index.txt` を読み、次のような綺麗な「プロジェクトの地図」を返してくれます。これを **`00_ソース解析レポート.md`** として保存します。

> **1. アーキテクチャ概要**
> - ASP.NET MVC 構成（Controller + Razor View + Logic クラス）。DIコンテナは使わず、`ProductController` から `new ProductLogic()` で直接呼び出すシンプル構造。
> - `Logics/ProductLogic.cs` は **Shift-JIS（CP932）** で保存されているため、実コード添付時は UTF-8 変換が必要。
>
> **2. 画面・機能別のファイルマッピング表**
>
> | 機能/画面名 | メインファイルパス | 役割・主要アクション | 主な関連クラス |
> | :--- | :--- | :--- | :--- |
> | 商品マスタ 単価登録画面 | `Controllers/ProductController.cs`<br>`Views/Product/Entry.cshtml` | 初期表示（`[HttpGet] Entry`）、単価登録（`[HttpPost] Entry`）、割引区分ドロップダウン表示 | `Logics/ProductLogic.cs`（`ValidateAndRegister`） |
>
> **3. 共通基盤・バリデーション・重要ファイル一覧**
> - 業務チェック・割引計算：`Logics/ProductLogic.cs`（仕入先マスタ確認・セール割引計算）

#### 💡 ここがポイント！（人間の作業がどう減ったか）
- 実際の案件でファイルが 300 個あっても、この Step 0 を**最初に1回だけ**やっておけば、次回からは毎回ソースを探し回る必要がなくなります。
- しかも `Logics/ProductLogic.cs` が Shift-JIS であることも地図に記録されるので、文字化け事故を未然に防げます。

---

### Step 1：テストNG 3件を見せて「どのファイルを見ればいい？」とAIに指名させる（プロンプト1）

#### 🖥️ あなたがやること
1. Copilot で**新しいチャット**を開きます（Think Deeper ON）。
2. 以下の **3つのファイル** を添付して、下の **プロンプト1** を送信します（**まだソースコード本体は添付しません！**）。
   - `00_ソース解析レポート.md`（Step 0 で保存したもの）
   - `ミニ画面設計書.txt`（練習フォルダ内のもの）
   - `ut_target_cases.txt`（練習フォルダ内のテストNG 3件）

#### 📋 コピペするもの

**Copilot へ送るプロンプト（プロンプト1）**
~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Logic / Service / DAO / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

#### 🤖 Copilotから返ってくる回答（やさしい解説つき）

> **1. ドキュメント間の事前の気づき**
> - `TEST-02` は割引区分に「100文字入力」するテストですが、ミニ画面設計書では割引区分は「プルダウン選択（2択のみ）」と記載されており、テストケース自体が設計書と矛盾している可能性があります。
> - `TEST-01` はテストDBに `SUP-01`, `SUP-02` のみ登録済みとメモがある一方、入力値が `SUP-99` となっており、データ準備ミスの可能性があります。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順）**
> 1. `Logics/ProductLogic.cs`（確認観点：仕入先マスタ存在チェックの条件、`1,000円以上` の境界値判定ロジック）
> 2. `Views/Product/Entry.cshtml`（確認観点：割引区分が実際にプルダウンで手入力不可になっているか）
> 3. `Controllers/ProductController.cs`（確認観点：画面からロジックへの引数受け渡し・エラー／完了メッセージ表示）

#### 💡 ここがポイント！（人間の作業がどう減ったか）
- 「どのソースを見ればいいんだろう？」と自分でフォルダを掘り下げる必要がありません。**AI自身が地図を見て「この3ファイルを見せてください」と指名**してくれます。
- 実際の大きなシステム（300ファイル）でも、こうして **5〜8ファイルだけ** に絞ってから渡すことで、AIが途中を読み飛ばす現象（内部RAGチャンク落ち）を防げます。

---

### Step 2：指名されたファイルをUTF-8 `.txt` 化して渡し、「すべてを疑う突合」をしてもらう（プロンプト2）

#### 🖥️ あなたがやること
1. PowerShell で [`scripts/Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) を実行し、AIが指名した3ファイルを **「行番号付き・文字化けゼロ（BOMなしUTF-8）の1つのテキストファイル（`nominated_sources_utf8.txt`）」** に変換します。
2. Step 1 と**同じチャット欄**に `nominated_sources_utf8.txt` を添付して、下の **プロンプト2** を送信します。
   - **※実務でのワンポイント**：実際の現場でテスト結果の画面スクショがあるときは、Excelごと添付せず **`Win + Shift + S`** で画面を切り取ってチャット欄へ **`Ctrl + V` で直貼り**します（今回の練習キットでは画面を実行していないので、`ut_target_cases.txt` に入っている「画面エラー表示・補足メモ」をそのまま使って体験できます！）。

#### 📋 コピペするもの

**① 指名された3ファイルを BOMなしUTF-8 `.txt` にまとめる PowerShell コマンド**
```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\MiniCatalog'
$nominated = @'
Controllers/ProductController.cs
Views/Product/Entry.cshtml
Logics/ProductLogic.cs
'@
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -Paths $nominated
```
> **実行結果のイメージ**：デスクトップに **`nominated_sources_utf8.txt`**（たった 4.5 KB！）が作られます。Shift-JIS だった `Logics/ProductLogic.cs` も自動で綺麗な UTF-8 に直り、すべての行に `L1:` `L2:` … と行番号が付きます！

**② Copilot へ送るプロンプト（プロンプト2：添付 `nominated_sources_utf8.txt` ［＋実務では画面スクショ `Ctrl + V` 直貼り］）**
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

#### 🤖 Copilotから返ってくる回答（やさしい解説つき）

Copilot は設計書・テスト表・3ファイルのコード行番号をすべて突き合わせ、**たった1回の回答で3件の原因をズバッと仕分けてくれます**！

| ケースNo | 判定区分 | 突合した根拠 | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **TEST-01** | **③ テスト実施ミス・エビデンス不備** | ミニ画面設計書2では「仕入先コードがマスタに存在しない場合『仕入先が未登録です。』を表示」が仕様。`Logics/ProductLogic.cs` **L18-L21**（`if (!ValidSuppliers.Contains(supplierCode))`）も仕様通り実装されている。一方、補足メモによればテストDBには `SUP-01`, `SUP-02` しか登録されておらず、入力値 `SUP-99` の事前データ準備漏れが原因。 | TEST-01 のエラーはプログラムの不具合ではなく、テスト用DBの仕入先マスタに `SUP-99` が未登録であることが原因と確認できました。仕入先マスタへ `SUP-99` を登録（または登録済みの `SUP-01` を指定）した上で再テストをお願いいたします。 |
| **TEST-02** | **② テストケース・前提自体の誤り・過剰** | ミニ画面設計書1では割引区分は「プルダウン選択（2択のみ）」であり、`Views/Product/Entry.cshtml` **L14** でも `@Html.DropDownList("discountType", ...)` で固定選択肢に制御済み。画面から100文字を手入力することは不可能なため、AI生成による過剰・前提誤りケース。 | TEST-02 について画面コード（`Entry.cshtml` L14）を確認したところ、割引区分はプルダウン固定で自由入力できない仕様となっています。画面単体テストとしては発生し得ない条件のため、本ケースは「対象外」としてクローズさせていただいてよろしいでしょうか。 |
| **TEST-03** | **⑤ ソースの不具合** | ミニ画面設計書2では「割引区分が『セール10%引』かつ単価 **1,000円以上** で10%割引」と明記されているが、`Logics/ProductLogic.cs` **L26** が `if (price > 1000)`（`>=` ではなく `>`）となっているため、ちょうど `1,000円` のときに割引されず `1000円` のまま登録されている。 | TEST-03 はソースコード側の境界値判定バグ（`Logics/ProductLogic.cs` L26 が `>` になっており 1,000円ちょうどが含まれない）を確認しました。`>= 1000` へ修正のうえ、999円・1,000円・1,001円の境界値で再確認いたします。 |

#### 💡 ここがポイント！（人間の作業がどう減ったか）
ここがこのワークフロー最大の感動ポイントです。3つのケースを見てください！
1. **`TEST-01`（③テスト実施ミス）**：もしAIを使わず「NGだからバグだ！」と思い込んでいたら、ソースを隅々まで読んで1時間ムダにしたかもしれません。**「コードは仕様通り。テストDBに `SUP-99` を入れ忘れただけ」と即座に切り分けられます！**
2. **`TEST-02`（②過剰品質テスト）**：AIが大量生成した無理難題テストに悩む必要はありません。**角の立たない丁寧な「対象外のご相談文」まで書かれているので、確認してそのままコピペで返せます！**
3. **`TEST-03`（⑤ソースの不具合）**：AIが **`Logics/ProductLogic.cs` の 26行目（`L26`）を見てください** とピンポイントで指差してくれるので、人間はその1行だけ開いて **`if (price > 1000)` を見て「本当だ！」と頷くだけ** で裏取りが完了します！

---

### Step 3：本当にバグだった `TEST-03` だけ、修正コードを出してもらう（プロンプト3）

#### 🖥️ あなたがやること
`TEST-01` と `TEST-02` は返答コメントを返すだけで終わりです。本当に直す必要がある **`TEST-03`（⑤ソースの不具合）だけ** について、同じチャット欄で下の **プロンプト3** を送信します。

#### 📋 コピペするもの

**Copilot へ送るプロンプト（プロンプト3）**
~~~text
判定で「⑤ソースの不具合」となったケースNo.[TEST-03]について、既存の実装方針（C# / .NET Framework 4.8 / ASP.NET MVC）の作法を崩さずに修正する手順と、修正後のC#コード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

#### 🤖 Copilotから返ってくる回答（やさしい解説つき）

> **1. 修正手順**
> `Logics/ProductLogic.cs` L26 の比較演算子を `>` から `>=` に変更するだけの最小修正で対応します（クラス構成やメソッド引数は変更しません）。
>
> **2. 修正コード差分（`Logics/ProductLogic.cs` L24〜L30）**
> ```csharp
> // 【変更前】
> if (discountType == "セール10%引")
> {
>     if (price > 1000)
>     {
>         finalPrice = (int)(price * 0.9);
>     }
> }
>
> // 【変更後】
> if (discountType == "セール10%引")
> {
>     if (price >= 1000)
>     {
>         finalPrice = (int)(price * 0.9);
>     }
> }
> ```
>
> **3. デグレが起きやすい注意点・確認しておくと安心なポイント**
> - **境界値3点のセット確認**：修正した `1,000円`（→ `900円`）だけでなく、1つ下の **`999円`**（割引されず `999円` のまま）と、1つ上の **`1,001円`**（整数切り捨てで `900円`）をあわせて確認しておくと安心です。
> - **他画面への波及チェック**：もし `ValidateAndRegister` を呼んでいる別画面がある場合は、同じ割引条件の変更が意図通りか確認してください。

#### 💡 ここがポイント！（人間の作業がどう減ったか）
- 変更前・変更後の差分が1行レベルで分かりやすく出るので、安心して手元の Visual Studio に反映できます。
- 「つい忘れがちな 999円・1,000円・1,001円 のセット再テスト」まで思い出させてくれるので、うっかりミスも防げます。

---

## 4. お疲れさまでした！次のステップへ進もう

たったこれだけで、**「目次作成（Step 0）→ ファイル指名（Step 1）→ 4点突合（Step 2）→ 最小修正（Step 3）」** の基本サイクルを 100% マスターできました！

練習フォルダを作った方は、終わったら以下の1行で綺麗に削除できます。
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice') -Recurse -Force
```

### 次に開くおすすめページ

1. **さっそく自分の現場で「テストNG 1〜3件」だけ試してみたい方**
   → **[1ページ実作業チートシート（CHEATSHEET.md）](../CHEATSHEET.md)** をブラウザで開いて、今やったのと同じ順番でコピペするだけです！
2. **PowerShell や用語・画面スクショの貼り方をもう少しやさしく復習したい方**
   → **[第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md)** を読んでおくと、つまずきやすいポイントがすべて解消します。
3. **現場のリアルで複雑な案件（Fat Controller、Hidden欠落、二重バリデーション、WPFのBindingやF5キー未反映など）にぶつかったら**
   → 実戦フルスペック版の2つのサンプルを「辞書代わり」に覗いてみてください（全部を一度に覚える必要はありません。自分が困っている症状に近いケースだけ拾い読みすればOKです！）：
   - **[実戦フルスペック版：ASP.NET MVC サンプル（OrderFlow.Web）](sample_mvc_analysis_and_4way.md)**
   - **[実戦フルスペック版：WPF サンプル（WarehouseClient.Wpf）](sample_wpf_analysis_and_4way.md)**

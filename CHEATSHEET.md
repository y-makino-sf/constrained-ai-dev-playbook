# 【実作業用】1ページ完結 VDIコピペ対応 PowerShell 5.1 ＆ M365 Copilot 全プロンプト集（CHEATSHEET）

**このページの使い方（VDI・客先リモート環境向け）**：`.ps1` ファイルのダウンロードやスクリプト実行（`ExecutionPolicy`）が制限された開発端末でも、**この1ページをブラウザで開いて各コードブロック右上のコピーボタンを押すだけ**で、Windows PowerShell 5.1 コンソールと **Web版 Microsoft 365 Copilot Chat（職場アカウント / Think Deeperモード）** による全検証パイプラインを実行できます。背景思想や詳細な解説は [`README.md`](README.md) および各章ドキュメント（[ページ末尾のリンク表](#8-aspnet-mvc--wpf--spring-boot-指名漏れ防止チェック表--詳細ドキュメント一覧)）を参照してください。

> [!TIP]
> **🔰 はじめてこのチートシートを使う方へ**
> どのシナリオ（設計書精査・単体テスト突合・不具合調査）でも、やることは **「①初回だけ目次作成（`raw_index.txt` → プロンプト0） → ②プロンプト1で読むべきファイルを指名させる → ③プロンプト2で突合させる」** の同じ流れです！
> いきなり本番案件で試す前に、手元のPCで安全に10分体験したい方は、ご自身の担当技術に合わせたオンボーディングから始めてみてください。
> - 📘 **やさしい解説**：[`第0章：AI駆動開発の超入門ガイド`](docs/00_onboarding-for-beginners.md)
> - 🧪 **10分お試し体験（技術スタック別）**：[`10: ASP.NET MVC`](examples/10_mvc_onboarding.md) ｜ [`20: WPF`](examples/20_wpf_onboarding.md) ｜ [`30: Spring Boot`](examples/30_springboot_onboarding.md)

---

## 目次（クイックジャンプ）

1. [運用前に必ず守る「鉄則3ヶ条」](#1-運用前に必ず守る鉄則3ヶ条)
2. [投入データの前処理・トークン最適化テーブル（7項目）＆ Excel抜粋ワンライナー](#2-投入データの前処理トークン最適化テーブル7項目-excel抜粋ワンライナー)
3. [PowerShell 5.1 スクリプト集（CLI実行 ＆ VDIコンソール直貼り完全版）](#3-powershell-51-スクリプト集cli実行--vdiコンソール直貼り完全版)
   - [3-1. `.ps1` ファイルとして実行できる場合のCLIコマンド](#3-1-ps1-ファイルとして実行できる場合のcliコマンド)
   - [3-2. 【VDI直貼り①】Repo Map抽出（`raw_index.txt` 生成）スクリプトブロック](#3-2-vdi直貼り①repo-map抽出raw_indextxt-生成スクリプトブロック)
   - [3-3. 【VDI直貼り②】指名5〜8ファイルのBOMなしUTF-8変換（`nominated_sources_utf8.txt` 生成）スクリプトブロック](#3-3-vdi直貼り②指名58ファイルのbomなしutf-8変換nominated_sources_utf8txt-生成スクリプトブロック)
4. [【初回共通】プロンプト0：『`00_ソース解析レポート.md`』生成](#4-初回共通プロンプト000_ソース解析レポートmd生成)
5. [【シナリオ1】逆引き詳細設計書・不整合チェックシートの一括精査（プロンプト S1-1〜S1-2）](#5-シナリオ1逆引き詳細設計書不整合チェックシートの一括精査プロンプト-s1-1s1-2)
6. [【シナリオ2】単体テスト「すべてを疑う4点突合」（5区分判定 ＋ プロンプト1〜3）](#6-シナリオ2単体テストすべてを疑う4点突合5区分判定--プロンプト13)
7. [【シナリオ3】ファイル指名型の不具合原因調査と既存作法厳守の最小差分修正（プロンプト S3-1〜S3-3）](#7-シナリオ3ファイル指名型の不具合原因調査と既存作法厳守の最小差分修正プロンプト-s3-1s3-3)
8. [ASP.NET MVC / WPF / Spring Boot 指名漏れ防止チェック表 ＆ 詳細ドキュメント一覧](#8-aspnet-mvc--wpf--spring-boot-指名漏れ防止チェック表--詳細ドキュメント一覧)

---

## 1. 運用前に必ず守る「鉄則3ヶ条」

1. **Web版 M365 Copilot Chat は必ず `Think Deeper` をONにする**
   通常モード（高速応答）では複数ファイルの行番号突合や条件分岐トレースが浅くなります。毎回スレッド開始時に **Think Deeper** を有効化してください。
2. **1回の投入テキスト合計は `100〜150KB以内`・実ソースは指名 `5〜8ファイル` まで**
   数MBのExcelブックや全ソース一括テキストを丸投げすると、**内部RAGチャンク落ち（Lost in the Middle）** により中盤の条件分岐やNG行がサイレントに読み飛ばされます。必ず「`00_ソース解析レポート.md` で5〜8ファイルを指名させてから実コードを投入（指名読み / Targeted Read）」します。
3. **証跡画像はExcel添付せず `Win + Shift + S` → チャット欄へ `Ctrl + V` 直貼り（1回3〜5枚目安）**
   Excelシート上に貼り付けられたスクリーンショット画像はテキスト抽出時に無視されます。また、Excelの文字色・取消線・セル背景色も `.xlsx` 直接添付やTSV化では消滅するため、下表の前処理ルールを徹底してください。

---

## 2. 投入データの前処理・トークン最適化テーブル（7項目）＆ Excel抜粋ワンライナー

### 2-1. 投入データの前処理・トークン最適化テーブル

| 元データ | Copilot投入時の加工・渡し方 | 加工の狙い |
| :--- | :--- | :--- |
| **画面設計書・機能設計書**（Excel） | ・1機能1ブックならそのまま添付<br>・複数機能ブックや画面図に番号吹き出しがある場合は**対象シートのみPDF出力**して添付 | 他機能ノイズの除外・画面図と項目表の対応維持 |
| **詳細設計書**（AI逆生成含む） | 単一機能ならそのまま添付（全機能合算なら対象パートのみ `.txt` 抜粋） | 不要トークンの削減 |
| **仕様確認シート・Q&A表・議事録** | 件数が少なければそのまま添付。他機能混在や**取消線**が多い場合は、対象機能かつ有効な行のみフィルタして `.txt` 抜粋 | 設計書未反映の仕様補完・取消線データの誤読防止 |
| **DB定義・メッセージ定義** | 対象機能が参照するテーブル定義やメッセージ定数（`.resx` / `messages.properties` 等）のみ `.txt` 抜粋 | 型・桁制約および画面表示文言の正確な突合 |
| **ソースコード**（MVC / WPF / Spring Boot） | ・初回のみ『00_ソース解析レポート.md』を作成<br>・各調査時は**AIが指名した実ファイル（5〜8個）のみ添付**（※Shift-JIS文字化け・添付制限時はUTF-8 `.txt` 化） | チャンク落ち防止・探索負荷の削減 |
| **単体テスト仕様書**（結果入） | `.xlsx` 丸ごとは避け、**検証したいNG・未確認行（5〜15件単位）のみフィルタ**し、ヘッダ行ごと `.txt`（TSV）にコピペ保存（※文字色等で区別された確認済・対象外行は除外） | OK済み数百行によるトークン浪費（90%以上）と文字色情報の消失回避 |
| **テストエビデンス**（画面証跡） | Excel添付は避け、検証対象ケースの画面キャプチャを **`Win + Shift + S` で切り取りチャット欄へ直接 `Ctrl + V` 貼付**（1回3〜5枚目安） | Excelシート上の貼付画像がテキスト抽出時に無視される仕様の回避 |

### 2-2. 【30秒前処理】Excelのフィルタ済みNG行（5〜15件）をBOMなしUTF-8 `.txt` に保存するワンライナー

1. Excelで単体テスト仕様書の「結果」列を **`NG` / `未確認`（5〜15件単位）** にフィルタする（色フィルタでグレー等の対象外・取消線行も除外）。
2. ヘッダ行を含めて範囲選択し、**`Alt + ;`（可視セルのみ選択） → `Ctrl + C`（コピー）** を押す。
3. Windows PowerShell 5.1 コンソールへ以下を貼り付けて実行すると、デスクトップに **`ut_target_cases.txt`（BOMなしUTF-8）** が生成されます（※Q&A表や不整合チェックシートの抜粋もファイル名を変えるだけで同じ手順が使えます）。

```powershell
# クリップボードのExcel抜粋表（TSV）をデスクトップに BOMなしUTF-8 の ut_target_cases.txt として保存
$outPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ut_target_cases.txt'
$clipText = Get-Clipboard -Raw
if ([string]::IsNullOrWhiteSpace($clipText)) { throw 'クリップボードが空です。Excelで対象行をコピー(Ctrl+C)してから実行してください。' }
[System.IO.File]::WriteAllText($outPath, $clipText, (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("保存完了: {0} ({1:N1} KB [BOMなしUTF-8])" -f $outPath, ((Get-Item -LiteralPath $outPath).Length / 1KB)) -ForegroundColor Green
```

---

## 3. PowerShell 5.1 スクリプト集（CLI実行 ＆ VDIコンソール直貼り完全版）

両スクリプトとも **Windows PowerShell 5.1 標準機能のみ・完全読み取り専用（既存ソース変更なし）・外部通信ゼロ** で動作し、Shift-JIS（CP932）/ UTF-8（BOMあり・なし）/ UTF-16（LE・BE）の自動判別と `Web.config` / `App.config` / `application.properties` / `application.yml` の接続文字列パスワード自動マスクを備えています。

### 3-1. `.ps1` ファイルとして実行できる場合のCLIコマンド

リポジトリの [`scripts/Extract-SourceIndex.ps1`](scripts/Extract-SourceIndex.ps1) および [`scripts/Convert-SourceToUtf8Text.ps1`](scripts/Convert-SourceToUtf8Text.ps1) を配置できる環境では、以下のコマンドで実行できます（`-SolutionRoot` の別名として `-ProjectRoot` も利用可能です）。

```powershell
# ① 初回のみ：ソリューション／プロジェクト構造インデックス（raw_index.txt）をデスクトップへ抽出
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"

# （Spring Boot 等で -ProjectRoot 指定する場合）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -ProjectRoot "C:\Work\ProcureFlow"

# （120KBを超える巨大モノリスで対象プロジェクトのみに絞り込む場合）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"

# ② 各調査時：プロンプト1でCopilotが指名した5〜8ファイルをコピー(Ctrl+C)した状態で一括 BOMなしUTF-8 .txt 化
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard

# （ヒアストリングで明示指定、または -SplitFiles で個別 01_*.txt 出力したい場合）
$nominated = @'
OrderFlow.Web/Controllers/ShipmentController.cs
OrderFlow.Web/Models/ShipmentEntryViewModel.cs
OrderFlow.Web/Views/Shipment/Entry.cshtml
OrderFlow.Web/Scripts/app/shipment-entry.js
OrderFlow.Web/Logics/ShipmentLogic.cs
OrderFlow.Web/Common/BaseController.cs
OrderFlow.Web/Resources/Messages.resx
'@
Set-Clipboard -Value $nominated
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard
```

---

### 3-2. 【VDI直貼り①】Repo Map抽出（`raw_index.txt` 生成）スクリプトブロック

`.ps1` のダウンロードやファイル実行が禁止されているVDI端末では、PowerShellコンソールで **ソリューション／プロジェクトのルートフォルダへ `cd`（`Set-Location`）した状態** で、以下のコードブロックを丸ごとコピー＆ペーストして Enter を押してください。デスクトップに **`raw_index.txt`（BOMなしUTF-8）** が生成されます。

```powershell
# 【事前操作】PowerShellで対象ソリューション／プロジェクトフォルダへ移動してから貼り付け（例: Set-Location "C:\Work\OrderFlow"）
& {
    param(
        [Alias('ProjectRoot')][string]$SolutionRoot = (Get-Location).Path,
        [string]$TargetSubFolder = '',
        [string]$OutputPath = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'raw_index.txt'),
        [int]$MaxLineLength = 180,
        [int]$MaxMatchesPerFile = 120
    )
    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    function Read-AutoEncoding([string]$Path) {
        [byte[]]$b = [System.IO.File]::ReadAllBytes($Path)
        if ($b.Length -eq 0) { return [pscustomobject]@{ Enc = 'UTF-8 (Empty)'; Lines = @() } }
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
            $t = (New-Object System.Text.UTF8Encoding($false, $false)).GetString($b, 3, $b.Length - 3); $e = 'UTF-8 (BOM)'
        } elseif ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE) {
            $t = [System.Text.Encoding]::Unicode.GetString($b, 2, $b.Length - 2); $e = 'UTF-16 LE'
        } elseif ($b.Length -ge 2 -and $b[0] -eq 0xFE -and $b[1] -eq 0xFF) {
            $t = [System.Text.Encoding]::BigEndianUnicode.GetString($b, 2, $b.Length - 2); $e = 'UTF-16 BE'
        } else {
            try { $t = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($b); $e = 'UTF-8 (No BOM)' }
            catch [System.Text.DecoderFallbackException] { $t = [System.Text.Encoding]::GetEncoding(932).GetString($b); $e = 'Shift-JIS (CP932)' }
        }
        $sp = [regex]::Split($t, "\r\n|\r|\n")
        if ($sp.Count -gt 1 -and $sp[$sp.Count - 1] -eq '') { $sp = $sp[0..($sp.Count - 2)] }
        elseif ($sp.Count -eq 1 -and $sp[0] -eq '') { $sp = @() }
        return [pscustomobject]@{ Enc = $e; Lines = @($sp) }
    }

    function Format-Line([int]$Ln, [string]$Txt, [int]$Lim) {
        $s = ($Txt -replace '\s+', ' ').Trim()
        if ($s.Length -gt $Lim) { $s = $s.Substring(0, $Lim - 3) + '...' }
        return ('  L{0}: {1}' -f $Ln, $s)
    }

    function Mask-Conn([string]$Cs) {
        if ([string]::IsNullOrWhiteSpace($Cs)) { return '' }
        $m = [regex]::Replace($Cs, '(?i)\b(Password|Passwd|Pwd|Secret|ClientSecret|AccountKey|SharedAccessKey|AccessKey|ApiKey|Token|User\s*ID|Uid)\s*=\s*[^;"''&\s]+', '$1=***MASKED***')
        if ($m -notmatch '=') { return '***MASKED_CONNECTION_STRING***' }
        return $m
    }

    $root = (Resolve-Path -LiteralPath $SolutionRoot).Path.TrimEnd('\', '/')
    $scan = if ([string]::IsNullOrWhiteSpace($TargetSubFolder)) { $root } else { (Resolve-Path -LiteralPath (Join-Path $root $TargetSubFolder)).Path.TrimEnd('\', '/') }
    $exDirs = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    @('bin','obj','packages','.git','.vs','.vscode','node_modules','TestResults','_tmp','bower_components','target','build','.gradle','.mvn','.idea','.settings','out') | ForEach-Object { [void]$exDirs.Add($_) }
    $okExts = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    @('.cs','.cshtml','.xaml','.js','.resx','.config','.sql','.java','.html','.jsp','.xml','.properties','.yml','.yaml') | ForEach-Object { [void]$okExts.Add($_) }

    $files = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
    $excluded = 0
    $q = New-Object 'System.Collections.Generic.Queue[System.IO.DirectoryInfo]'
    $q.Enqueue((New-Object System.IO.DirectoryInfo($scan)))
    while ($q.Count -gt 0) {
        $d = $q.Dequeue()
        foreach ($sd in $d.GetDirectories()) { if (-not $exDirs.Contains($sd.Name)) { $q.Enqueue($sd) } }
        foreach ($f in $d.GetFiles()) {
            if (-not $okExts.Contains($f.Extension)) { continue }
            $rel = $f.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
            $n = $f.Name; $ext = $f.Extension.ToLowerInvariant()
            if (($ext -eq '.cs' -and $n -match '(?i)(\.Designer\.cs|\.g\.cs|\.g\.i\.cs|AssemblyInfo\.cs|\.AssemblyAttributes\.cs|^Reference\.cs)$') -or
                ($ext -eq '.js' -and ($n -match '(?i)(\.min\.js|\.intellisense\.js|^_references\.js)$' -or $rel -match '(?i)(^|/)(lib|vendor|packages|node_modules|webjars)/' -or $n -match '(?i)^(jquery|bootstrap|modernizr|respond|popper|knockout|datatables|select2|moment|lodash|underscore|chart|toastr|sweetalert|fontawesome)($|[\.\-\d_])')) -or
                ($ext -eq '.html' -and $rel -match '(?i)(^|/)(lib|vendor|packages|node_modules|webjars)/') -or
                ($ext -eq '.config' -and ($n -ieq 'packages.config' -or $n -match '(?i)\.(Debug|Release|dll|exe)\.config$')) -or
                ($ext -eq '.xml' -and ($n -match '(?i)^(logback.*\.xml|log4j.*\.xml|checkstyle.*\.xml|spotbugs.*\.xml|pmd.*\.xml|workspace\.xml|misc\.xml|modules\.xml|compiler\.xml)$' -or $rel -match '(?i)(^|/)\.mvn/')) -or
                ($ext -eq '.properties' -and $n -match '(?i)^(maven-wrapper\.properties|gradle-wrapper\.properties)$')) {
                $excluded++; continue
            }
            $files.Add($f)
        }
    }
    $sorted = @($files | Sort-Object { $_.FullName.Substring($root.Length) })

    $opt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Compiled
    $rxNs   = New-Object regex('^\s*namespace\s+[\w\.]+', $opt)
    $rxType = New-Object regex('^\s*(?:public|internal|protected|private)?\s*(?:abstract\s+|static\s+|sealed\s+|partial\s+)*(?:class|interface|struct|enum)\s+\w+', $opt)
    $rxCtor = New-Object regex('^\s*(?:public|protected|internal|static)\s+[A-Z]\w*\s*\(', $opt)
    $rxDi   = New-Object regex('^\s*(?:private|protected|internal)\s+readonly\s+[\w\<\>\.\[\]\?]+\s+[_a-zA-Z]\w*\s*[;=]', $opt)
    $rxAttr = New-Object regex('^\s*\[(?:Route|RoutePrefix|HttpGet|HttpPost|HttpPut|HttpDelete|HttpPatch|Authorize|AllowAnonymous|ValidateAntiForgeryToken|ValidateInput|Bind|ActionName|OutputCache|HandleError|Required|StringLength|MaxLength|MinLength|Range|RegularExpression|Display|DisplayName|DisplayFormat|DataType|Compare|ReadOnly|Editable|HiddenInput|Key|Remote)\b', $opt)
    $rxMem  = New-Object regex('^\s*(?:public|protected|internal)\s+(?:virtual\s+|override\s+|abstract\s+|static\s+|async\s+|new\s+|readonly\s+|const\s+)*[\w\<\>\[\]\?\.,\s]+\s+\w+\s*(?:\(|\{|=>|=)', $opt)
    $rxEvt  = New-Object regex('(?:\bobject\s+sender\s*,\s*[\w\.]*EventArgs\b|^\s*(?:private\s+)?(?:async\s+)?(?:void|Task)\s+\w+_(?:Click|Loaded|Unloaded|SelectionChanged|TextChanged|Checked|Unchecked|Closing|Closed|KeyDown|PreviewKeyDown|MouseDoubleClick)\s*\()', $opt)
    $rxNew  = New-Object regex('\bnew\s+[A-Z]\w*(?:Service|Logic|Dao|Repository|Helper|Mapper|Manager|Db|Executor|Client|Window|Dialog|ViewModel|Converter)\s*[\(<]', $opt)
    $rxDb   = New-Object regex('(?:\bCommandType\.StoredProcedure\b|\bStringBuilder\b|\bSqlCommand\b|\bSqlConnection\b|\bSqlDataAdapter\b|\bSqlParameter\b|\bExecuteNonQuery\b|\bExecuteReader\b|\bExecuteScalar\b|\bExecuteDataTable\b|\bExecuteQueryDataTable\b|\bExecuteStoredProc\b|\bBeginTransaction\b|\bBeginTran\b|\bDataTable\b|\bDataRow\b|\bDbManager\b|\bDbExecutor\b|\bEncoding\.GetEncoding\b|\bRegisterProvider\b|\bCodePagesEncodingProvider\b|\busp_\w+|"(?:SELECT|INSERT|UPDATE|DELETE|MERGE|EXEC)\s+)', $opt)
    $rxMvc  = New-Object regex('(?:\bModelState\b|\bViewBag\.|\bViewData\[|\bTempData\[|\bSession\[)', $opt)
    $rxWpf  = New-Object regex('(?:\bICommand\b|\bRelayCommand\b|\bDelegateCommand\b|\bINotifyPropertyChanged\b|\bIValueConverter\b|\bIMultiValueConverter\b|\bOnPropertyChanged\b|\bRaisePropertyChanged\b|\bSetProperty\b|\.ShowDialog\s*\(|\bMessageBox\.Show\s*\(|\bVisualTreeHelper\b|\bDataContext\s*=)', $opt)
    $rxView = New-Object regex('(?:@model\b|Html\.BeginForm|Ajax\.BeginForm|<form\b|\basp-action\s*=|\basp-controller\s*=|HiddenFor|type\s*=\s*["'']hidden["'']|DropDownList(?:For)?|@Url\.Action|@Html\.Action\b|@Html\.Partial|<script\b[^>]*\bsrc\s*=|@Scripts\.Render|\bViewBag\.|\bViewData\[|\bTempData\[|\bSession\[|\bdisabled\b|\breadonly\b)', $opt)
    $rxJs   = New-Object regex('(?:\bfunction\s+\w+\s*\(|\b(?:const|let|var)\s+\w+\s*=\s*(?:async\s*)?(?:function|\([^)]*\)\s*=>)|\$\.(?:ajax|post|get|getJSON)\s*\(|\bfetch\s*\(|\baxios\.|\burl\s*:\s*["''`]|["'']/(?:api|[A-Z]\w+)/[\w/\-]+["'']|\.(?:validate|rules|submit)\s*\(|\.on\s*\(\s*["''](?:click|submit|change)\b)', $opt)
    $rxXaml = New-Object regex('(?:\bx:Class\s*=|\bTitle\s*=|\bHeader\s*=|\bd:DataContext\s*=|\bDataContext\b|\bx:Name\s*=|\{Binding\b|\bUpdateSourceTrigger\s*=|\bConverter\s*=|\bStaticResource\b|\bCommand\s*=|\b(?:Click|Loaded|Unloaded|SelectionChanged|TextChanged|Checked|Unchecked|Closing|Closed|MouseDoubleClick|PreviewKeyDown)\s*=|<DataGrid\b|\bDataGridTemplateColumn\b|\bSelectedItem\s*=|\bSelectedValue\s*=)', $opt)
    $rxSql  = New-Object regex('^\s*(?:CREATE|ALTER)\s+(?:PROC|PROCEDURE|VIEW|FUNCTION|TABLE)\s+[\w\[\]\.]+', $opt)
    $rxJavaPkg  = New-Object regex('^\s*package\s+[\w\.]+;', $opt)
    $rxJavaType = New-Object regex('^\s*(?:public|protected|private)?\s*(?:abstract\s+|final\s+|static\s+|sealed\s+)*(?:class|interface|enum|record)\s+\w+', $opt)
    $rxJavaDi   = New-Object regex('^\s*(?:private|protected)\s+(?:final\s+)?[\w\<\>\.\[\]\?]+\s+\w+\s*;', $opt)
    $rxJavaAnno = New-Object regex('^\s*@(?:Controller|RestController|Service|Repository|Component|Mapper|Configuration|ControllerAdvice|RestControllerAdvice|RequestMapping|GetMapping|PostMapping|PutMapping|DeleteMapping|PatchMapping|Transactional|Valid|Validated|ModelAttribute|InitBinder|ExceptionHandler|PreAuthorize|NotNull|NotBlank|NotEmpty|Size|Min|Max|DecimalMin|DecimalMax|Digits|Pattern|Email|DateTimeFormat|NumberFormat|Autowired|Value|Select|Insert|Update|Delete)\b', $opt)
    $rxJavaMeth = New-Object regex('^\s*(?:public|protected)\s+(?:static\s+|final\s+|synchronized\s+|default\s+|[\<\w,\s\?\>]+\s+)?[\w\<\>\[\]\?\.,]+\s+\w+\s*\(', $opt)
    $rxJavaWire = New-Object regex('(?:\bmodel\.addAttribute\s*\(|\bbindingResult\b|\bredirectAttributes\.addFlashAttribute\s*\(|\bjdbcTemplate\b|\bStringBuilder\b|\bnew\s+[A-Z]\w*(?:Service|Helper|Mapper|Dao|Form|Dto|Entity|Exception)\s*[\(<]|\bCharset\.forName\s*\(|\bStandardCharsets\b)', $opt)
    $rxHtml = New-Object regex('(?:<title\b|<form\b|\bth:action\s*=|\bth:object\s*=|\bth:field\s*=|\bth:each\s*=|\bth:if\s*=|\bth:unless\s*=|\bth:errors\s*=|\btype\s*=\s*["'']hidden["'']|<select\b|\bdisabled\b|\breadonly\b|<script\b[^>]*\bsrc\s*=|\bsec:authorize\s*=)', $opt)
    $rxJsp  = New-Object regex('(?:<%@|\b<form:|\b<c:|\b<sec:|\b<spring:|<form\b|\btype\s*=\s*["'']hidden["'']|<select\b|\bdisabled\b|\breadonly\b|<script\b[^>]*\bsrc\s*=)', $opt)
    $rxXml  = New-Object regex('(?:<mapper\b|</mapper>|<resultMap\b|<select\b|<insert\b|<update\b|<delete\b|<sql\b|<if\s+test\s*=|\$\{[^}]+\})', $opt)
    $rxPom  = New-Object regex('(?:<groupId>|<artifactId>|<version>|<java\.version>|spring-boot-starter|mybatis)', $opt)

    $extCnt = @{}; $encCnt = @{}; $infra = New-Object 'System.Collections.Generic.List[string]'
    $body = New-Object System.Text.StringBuilder(65536)

    foreach ($f in $sorted) {
        $rel = $f.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
        $ext = $f.Extension.ToLowerInvariant()
        if (-not $extCnt.ContainsKey($ext)) { $extCnt[$ext] = 0 }; $extCnt[$ext]++
        $rd = Read-AutoEncoding $f.FullName
        if (-not $encCnt.ContainsKey($rd.Enc)) { $encCnt[$rd.Enc] = 0 }; $encCnt[$rd.Enc]++
        if ($ext -in @('.resx','.config','.properties','.yml','.yaml') -or $f.Name -ieq 'pom.xml' -or $f.Name -match '(?i)Mapper\.xml$' -or $rel -match '(?i)(^|/)(Common|Shared|Infrastructure|Core|config|advice|exception)/' -or $f.Name -match '(?i)^(Base\w+|Db\w+|\w*Const\w*|\w*Helper\w*|\w*Converter\w*)\.cs$' -or $f.Name -match '(?i)^(Base\w+|\w*Advice|\w*Config|\w*Const\w*|\w*Helper\w*)\.java$') {
            $infra.Add(('{0} ({1})' -f $rel, $rd.Enc))
        }
        $ls = $rd.Lines; $cnt = $ls.Count; $hit = New-Object 'System.Collections.Generic.List[string]'
        switch ($ext) {
            '.cs' {
                $inSum = $false
                for ($i = 0; $i -lt $cnt; $i++) {
                    $ln = $i + 1; $l = $ls[$i]; $tr = $l.Trim()
                    if ([string]::IsNullOrWhiteSpace($tr)) { continue }
                    if ($tr -match '^///\s*<summary>(.*)</summary>') {
                        if (-not [string]::IsNullOrWhiteSpace($Matches[1])) { $hit.Add((Format-Line $ln "/// $($Matches[1].Trim())" $MaxLineLength)) }; continue
                    }
                    if ($tr -match '^///\s*<summary>') { $inSum = $true; continue }
                    if ($inSum) {
                        if ($tr -match '^///\s*</summary>') { $inSum = $false; continue }
                        if ($tr -match '^///\s*(.+)$') { $hit.Add((Format-Line $ln "/// $($Matches[1].Trim())" $MaxLineLength)) }; continue
                    }
                    if ($tr.StartsWith('///')) { continue }
                    if ($tr.StartsWith('//')) {
                        if ($ln -le 25 -or $tr -match '(画面|機能|概要|注意|仕様|TODO|FIXME)') { $hit.Add((Format-Line $ln $tr $MaxLineLength)) }; continue
                    }
                    if ($rxType.IsMatch($l)) {
                        $cb = $tr
                        if ($cb -notmatch ':' -and ($i + 1) -lt $cnt -and $ls[$i + 1].Trim().StartsWith(':')) { $cb = "$cb $($ls[$i + 1].Trim())" }
                        $hit.Add((Format-Line $ln $cb $MaxLineLength)); continue
                    }
                    if ($rxCtor.IsMatch($l)) {
                        $st = $ln; $sig = $tr; $lim = [Math]::Min($cnt - 1, $i + 8)
                        while ($sig -notmatch '\)' -and $i -lt $lim) { $i++; $sig = "$sig $($ls[$i].Trim())" }
                        $hit.Add((Format-Line $st $sig $MaxLineLength)); continue
                    }
                    if ($rxNs.IsMatch($l) -or $rxDi.IsMatch($l) -or $rxAttr.IsMatch($l) -or $rxMem.IsMatch($l) -or $rxEvt.IsMatch($l) -or $rxNew.IsMatch($l) -or $rxDb.IsMatch($l) -or $rxMvc.IsMatch($l) -or $rxWpf.IsMatch($l)) {
                        $hit.Add((Format-Line $ln $tr $MaxLineLength))
                    }
                }
            }
            '.java' {
                $inDoc = $false
                for ($i = 0; $i -lt $cnt; $i++) {
                    $ln = $i + 1; $l = $ls[$i]; $tr = $l.Trim()
                    if ([string]::IsNullOrWhiteSpace($tr)) { continue }
                    if ($tr -match '^/\*\*\s*(.+?)\s*\*/$') { $d = ($Matches[1] -replace '^\*+\s*', '').Trim(); if ($d) { $hit.Add((Format-Line $ln "/** $d */" $MaxLineLength)) }; continue }
                    if ($tr.StartsWith('/**')) { $inDoc = $true; $fd = ($tr.Substring(3) -replace '^\*+\s*', '').Trim(); if ($fd) { $hit.Add((Format-Line $ln "/** $fd" $MaxLineLength)) }; continue }
                    if ($inDoc) { if ($tr -match '\*/$') { $inDoc = $false; continue }; $dl = ($tr -replace '^\*+\s*', '').Trim(); if ($dl -and -not $dl.StartsWith('@')) { $hit.Add((Format-Line $ln "* $dl" $MaxLineLength)) }; continue }
                    if ($tr.StartsWith('//')) { if ($ln -le 25 -or $tr -match '(画面|機能|概要|注意|仕様|TODO|FIXME)') { $hit.Add((Format-Line $ln $tr $MaxLineLength)) }; continue }
                    if ($rxJavaType.IsMatch($l)) { $cb = $tr; if ($cb -notmatch '\{' -and ($i + 1) -lt $cnt -and $ls[$i + 1].Trim() -match '^(?:extends|implements)\b') { $cb = "$cb $($ls[$i + 1].Trim())" }; $hit.Add((Format-Line $ln $cb $MaxLineLength)); continue }
                    if ($rxJavaMeth.IsMatch($l) -and $tr -notmatch '^(?:if|for|while|switch|catch|return|throw|new)\b') { $st = $ln; $sig = $tr; $lim = [Math]::Min($cnt - 1, $i + 6); while ($sig -notmatch '\)' -and $i -lt $lim) { $i++; $sig = "$sig $($ls[$i].Trim())" }; $hit.Add((Format-Line $st $sig $MaxLineLength)); continue }
                    if ($rxJavaPkg.IsMatch($l) -or $rxJavaDi.IsMatch($l) -or $rxJavaAnno.IsMatch($l) -or $rxJavaWire.IsMatch($l)) { $hit.Add((Format-Line $ln $tr $MaxLineLength)) }
                }
            }
            '.cshtml' { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr -and (($i -lt 10 -and $tr -match '^@\*.+\*@$') -or $rxView.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
            '.html'   { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr -and (($i -lt 15 -and $tr.StartsWith('<!--')) -or $rxHtml.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
            '.jsp'    { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr -and (($i -lt 15 -and ($tr.StartsWith('<%--') -or $tr.StartsWith('<!--'))) -or $rxJsp.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
            '.js'     { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr) { if ($tr.StartsWith('//')) { if ($i -lt 15) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } elseif ($rxJs.IsMatch($ls[$i])) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } } }
            '.xaml'   { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr -and (($i -lt 15 -and $tr.StartsWith('<!--')) -or $rxXaml.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
            '.xml'    { $isPom = ($f.Name -ieq 'pom.xml'); for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if (-not $tr) { continue }; if ($i -lt 15 -and $tr.StartsWith('<!--')) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)); continue }; if (($isPom -and $rxPom.IsMatch($ls[$i])) -or (-not $isPom -and $rxXml.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
            '.resx'   {
                for ($i = 0; $i -lt $cnt; $i++) {
                    if ($ls[$i] -match '<data\s+name="([^"]+)"') {
                        $rk = $Matches[1]; $end = [Math]::Min($cnt - 1, $i + 15)
                        $cb = New-Object System.Text.StringBuilder
                        for ($j = $i; $j -le $end; $j++) { [void]$cb.Append(' ').Append($ls[$j].Trim()); if ($ls[$j] -match '</data>') { break } }
                        $vp = if ($cb.ToString() -match '<value>([\s\S]*?)</value>') { $Matches[1].Trim() } else { '' }
                        $hit.Add((Format-Line ($i + 1) ('[ResxData] name="{0}" value="{1}"' -f $rk, $vp) $MaxLineLength))
                    }
                }
            }
            '.properties' {
                for ($i = 0; $i -lt $cnt; $i++) {
                    $tr = $ls[$i].Trim(); if (-not $tr -or $tr.StartsWith('#') -or $tr.StartsWith('!')) { continue }
                    if ($tr -match '^([^=:\s]+)\s*[=:]\s*(.*)$') {
                        $pk = $Matches[1]; $pv = $Matches[2]
                        if ($pk -match '(?i)(password|passwd|pwd|secret|apikey|api_key|token|accesskey|client-secret)') { $pv = '***MASKED***' }
                        elseif ($pv -match '(?i)(password|passwd|pwd|secret)=') { $pv = Mask-Conn $pv }
                        $hit.Add((Format-Line ($i + 1) ('{0}={1}' -f $pk, $pv) $MaxLineLength))
                    }
                }
            }
            { $_ -in '.yml', '.yaml' } {
                for ($i = 0; $i -lt $cnt; $i++) {
                    $tr = $ls[$i].Trim(); if (-not $tr -or $tr.StartsWith('#')) { continue }
                    $dl = $ls[$i].TrimEnd()
                    if ($dl -match '^(\s*[\w\-\.]*(?:password|passwd|pwd|secret|apikey|api-key|token|access-key|client-secret)[\w\-\.]*\s*:\s*)(.+)$') { $dl = $Matches[1] + '***MASKED***' }
                    elseif ($dl -match '(?i)(password|passwd|pwd|secret)=') { $dl = Mask-Conn $dl }
                    $hit.Add((Format-Line ($i + 1) $dl $MaxLineLength))
                }
            }
            '.config' {
                $inApp = $false; $inCon = $false
                for ($i = 0; $i -lt $cnt; $i++) {
                    $ln = $i + 1; $tr = $ls[$i].Trim(); if (-not $tr -or $tr.StartsWith('<!--')) { continue }
                    if ($tr -match '(?i)<appSettings\b') { $inApp = $true }; if ($tr -match '(?i)</appSettings>') { $inApp = $false }
                    if ($tr -match '(?i)<connectionStrings\b') { $inCon = $true }; if ($tr -match '(?i)</connectionStrings>') { $inCon = $false }
                    if (($inApp -or $inCon) -and $tr -match '(?i)^<add\b') {
                        $tg = $tr; while ($tg -notmatch '>' -and ($i + 1) -lt $cnt) { $i++; $tg = "$tg $($ls[$i].Trim())" }
                        if ($inApp -and $tg -match '(?i)\bkey\s*=\s*"([^"]+)"') {
                            $ak = $Matches[1]; $av = if ($tg -match '(?i)\bvalue\s*=\s*"([^"]*)"') { $Matches[1] } else { '' }
                            if ($ak -match '(?i)(password|pwd|secret|apikey|api_key|token|accesskey|connection|connstr)') { $av = '***MASKED***' }
                            $hit.Add((Format-Line $ln ('[appSettings] key="{0}" value="{1}"' -f $ak, $av) $MaxLineLength))
                        } elseif ($inCon -and $tg -match '(?i)\bname\s*=\s*"([^"]+)"') {
                            $cn = $Matches[1]; $cv = if ($tg -match '(?i)\bconnectionString\s*=\s*"([^"]*)"') { Mask-Conn $Matches[1] } else { '' }
                            $hit.Add((Format-Line $ln ('[connectionStrings] name="{0}" connectionString="{1}"' -f $cn, $cv) $MaxLineLength))
                        }
                    }
                }
            }
            '.sql'    { for ($i = 0; $i -lt $cnt; $i++) { $tr = $ls[$i].Trim(); if ($tr -and (($i -lt 20 -and $tr.StartsWith('--')) -or $rxSql.IsMatch($ls[$i]))) { $hit.Add((Format-Line ($i + 1) $tr $MaxLineLength)) } } }
        }
        [void]$body.AppendLine(('### [{0}] {1} (Encoding: {2}, Lines: {3})' -f $ext.TrimStart('.').ToUpperInvariant(), $rel, $rd.Enc, $cnt))
        if ($hit.Count -eq 0) { [void]$body.AppendLine('  (シグネチャ抽出該当なし)') }
        else {
            $tk = [Math]::Min($hit.Count, $MaxMatchesPerFile)
            for ($m = 0; $m -lt $tk; $m++) { [void]$body.AppendLine($hit[$m]) }
            if ($hit.Count -gt $MaxMatchesPerFile) { [void]$body.AppendLine(('  ... (他 {0} 件省略)' -f ($hit.Count - $MaxMatchesPerFile))) }
        }
        [void]$body.AppendLine()
    }

    $extTxt = (($extCnt.Keys | Sort-Object) | ForEach-Object { '{0}: {1}' -f $_, $extCnt[$_] }) -join ', '
    $encTxt = (($encCnt.Keys | Sort-Object) | ForEach-Object { '{0}: {1}' -f $_, $encCnt[$_] }) -join ', '
    $hdr = New-Object System.Text.StringBuilder
    [void]$hdr.AppendLine('# Source Structure Index (raw_index.txt)')
    [void]$hdr.AppendLine(('# Scan Date       : {0}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')))
    [void]$hdr.AppendLine(('# Solution Root   : {0}' -f $root))
    if (-not [string]::IsNullOrWhiteSpace($TargetSubFolder)) { [void]$hdr.AppendLine(('# TargetSubFolder : {0}' -f $TargetSubFolder)) }
    [void]$hdr.AppendLine(('# Scanned Files   : {0} files (Excluded: {1})' -f $sorted.Count, $excluded))
    [void]$hdr.AppendLine(('# By Extension    : {0}' -f $extTxt))
    [void]$hdr.AppendLine(('# By Encoding     : {0}' -f $encTxt))
    [void]$hdr.AppendLine()
    if ($infra.Count -gt 0) {
        [void]$hdr.AppendLine('## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)')
        foreach ($it in $infra) { [void]$hdr.AppendLine("- $it") }
        [void]$hdr.AppendLine()
    }
    [void]$hdr.AppendLine('## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)')
    [void]$hdr.AppendLine()

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $outTxt = $hdr.ToString() + $body.ToString()
    [System.IO.File]::WriteAllText($OutputPath, $outTxt, $utf8NoBom)
    $kb = [Math]::Round((Get-Item -LiteralPath $OutputPath).Length / 1KB, 1)
    Write-Host ("[完了] raw_index.txt 出力: {0} ({1} files, {2} KB [BOMなしUTF-8])" -f $OutputPath, $sorted.Count, $kb) -ForegroundColor Green
    if ($kb -gt 120) { Write-Warning "サイズが 120 KB を超えています ($kb KB)。末尾に -TargetSubFolder `"プロジェクト名`" を付けて分割実行してください。" }
}
```

---

### 3-3. 【VDI直貼り②】指名5〜8ファイルのBOMなしUTF-8変換（`nominated_sources_utf8.txt` 生成）スクリプトブロック

プロンプト1で **Copilotが指名した5〜8個のファイルパス一覧をブラウザ上でコピー（`Ctrl + C`）した状態** で、以下のブロックをPowerShellコンソールへそのまま貼り付けてください（箇条書き記号・番号・バッククォート・日本語コメントが付いたままで自動解析します。直接パスを書き込む場合は `$NominatedText` 内に記入してください）。

```powershell
# 【事前操作】1) ソリューション／プロジェクトフォルダへ cd 済みの状態で、2) Copilotが指名したファイル一覧をコピー(Ctrl+C)してから貼り付け
& {
    param(
        [Alias('ProjectRoot')][string]$SolutionRoot = (Get-Location).Path,
        [string]$OutputDirectory = ([Environment]::GetFolderPath('Desktop')),
        [string]$BundleFileName = 'nominated_sources_utf8.txt',
        [switch]$SplitFiles,
        [bool]$AddLineNumbers = $true
    )
    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    # クリップボードを使わず直接パスを指定したい場合のみ、下の @' ～ '@ の間に貼り付けてください（空欄なら自動でクリップボードを読み取ります）
    $NominatedText = @'
'@
    if ([string]::IsNullOrWhiteSpace($NominatedText)) {
        $NominatedText = Get-Clipboard -Raw
    }
    if ([string]::IsNullOrWhiteSpace($NominatedText)) {
        throw '変換対象パスが空です。Copilotが指名したファイルパス一覧をコピー(Ctrl+C)してから実行してください。'
    }

    function Read-AutoUtf8([string]$Path) {
        [byte[]]$b = [System.IO.File]::ReadAllBytes($Path)
        if ($b.Length -eq 0) { return [pscustomobject]@{ Text = ''; Enc = 'UTF-8 (Empty)' } }
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
            return [pscustomobject]@{ Text = [System.Text.Encoding]::UTF8.GetString($b, 3, $b.Length - 3); Enc = 'UTF-8 (BOM)' }
        }
        if ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE) {
            return [pscustomobject]@{ Text = [System.Text.Encoding]::Unicode.GetString($b, 2, $b.Length - 2); Enc = 'UTF-16 LE' }
        }
        if ($b.Length -ge 2 -and $b[0] -eq 0xFE -and $b[1] -eq 0xFF) {
            return [pscustomobject]@{ Text = [System.Text.Encoding]::BigEndianUnicode.GetString($b, 2, $b.Length - 2); Enc = 'UTF-16 BE' }
        }
        try { return [pscustomobject]@{ Text = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($b); Enc = 'UTF-8' } }
        catch [System.Text.DecoderFallbackException] { return [pscustomobject]@{ Text = [System.Text.Encoding]::GetEncoding(932).GetString($b); Enc = 'Shift-JIS (CP932)' } }
    }

    function Mask-Secrets([string]$Txt, [string]$Ext) {
        if ([string]::IsNullOrEmpty($Txt)) { return $Txt }
        $m = [regex]::Replace($Txt, '(?i)\b(Password|Passwd|Pwd|ClientSecret|SharedAccessKey|AccountKey)\s*=\s*[^;"''\r\n<>]+', '$1=***MASKED***')
        if ($Ext -eq '.config') {
            $m = [regex]::Replace($m, '(?i)(<add\s+[^>]*\bkey\s*=\s*["''][^"'']*(?:Password|Pwd|Secret|Token|ApiKey|AccessKey|AccountKey|ConnectionString)[^"'']*["''][^>]*\bvalue\s*=\s*["''])[^"'']*(["''])', '${1}***MASKED***${2}')
        } elseif ($Ext -eq '.properties') {
            $m = [regex]::Replace($m, '(?im)^(\s*[^\r\n#=:]*(?:Password|Passwd|Pwd|Secret|ApiKey|Api_Key|Token|AccessKey|Client-Secret)[^\r\n#=:]*\s*[=:]\s*)[^\r\n]+', '${1}***MASKED***')
        } elseif ($Ext -in '.yml', '.yaml') {
            $m = [regex]::Replace($m, '(?im)^(\s*[\w\-\.]*(?:Password|Passwd|Pwd|Secret|ApiKey|Api-Key|Token|Access-Key|Client-Secret)[\w\-\.]*\s*:\s*)[^\r\n#]+', '${1}***MASKED***')
        }
        return $m
    }

    $root = (Resolve-Path -LiteralPath $SolutionRoot).Path.TrimEnd('\', '/')
    $entries = New-Object 'System.Collections.Generic.List[object]'
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($rawLine in ($NominatedText -split '\r?\n')) {
        $c = $rawLine.Trim()
        if (-not $c -or $c -match '^(?:#+|//|/\*|--|※|【)') { continue }
        $c = ($c -replace '^\s*(?:\[\d+\]|\d+[\.\):]|[-*+・•►▸])\s*', '').Trim()
        if ($c -match '`([^`]+\.[A-Za-z0-9]{1,10}(?::\d+-\d+)?)`') { $c = $Matches[1].Trim() }
        else {
            $c = ($c -replace '^\*\*|\*\*$', '').Trim('"', "'", ' ')
            $c = ($c -replace '\s*(?:（[^）]*）|\([^\)]*確認[^\)]*\)|[:：]\s+\S.*|\s+[-—―]\s+\S.*)$', '').Trim('`', '*', '"', "'", ' ', "`t")
        }
        $sLn = 0; $eLn = 0
        if ($c -match '^(.+?):(\d+)-(\d+)$') { $c = $Matches[1].Trim(); $sLn = [int]$Matches[2]; $eLn = [int]$Matches[3] }
        if ($c -notmatch '\.[A-Za-z0-9]{1,10}$') { continue }
        if ($seen.Add(("{0}|{1}|{2}" -f ($c -replace '/', '\'), $sLn, $eLn))) {
            $entries.Add([pscustomobject]@{ Raw = $c; Start = $sLn; End = $eLn })
        }
    }
    if ($entries.Count -eq 0) { throw '有効なファイルパスを抽出できませんでした。コピーしたテキストに拡張子付きパスが含まれているか確認してください。' }

    $cache = $null; $blocks = New-Object 'System.Collections.Generic.List[string]'
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false); $idx = 0; $totalBytes = 0

    foreach ($ent in $entries) {
        $norm = ($ent.Raw -replace '/', '\').TrimStart('\')
        $full = $null
        if ([System.IO.Path]::IsPathRooted($ent.Raw) -and (Test-Path -LiteralPath $ent.Raw -PathType Leaf)) { $full = (Resolve-Path -LiteralPath $ent.Raw).Path }
        elseif (Test-Path -LiteralPath (Join-Path $root $norm) -PathType Leaf) { $full = (Resolve-Path -LiteralPath (Join-Path $root $norm)).Path }
        else {
            if ($null -eq $cache) {
                $ex = @('bin','obj','packages','.git','.vs','.vscode','node_modules','TestResults','_tmp','target','build','.gradle','.mvn','.idea','.settings','out')
                $cache = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
                    $segs = $_.FullName.Substring($root.Length).TrimStart('\','/') -split '[\\/]'
                    $ok = $true; for ($k = 0; $k -lt ($segs.Count - 1); $k++) { if ($ex -contains $segs[$k]) { $ok = $false; break } }; $ok
                })
            }
            $hits = @($cache | Where-Object { $_.FullName.EndsWith('\' + $norm, [System.StringComparison]::OrdinalIgnoreCase) -or $_.Name -ieq $norm })
            if ($hits.Count -eq 1) { $full = $hits[0].FullName }
        }
        if (-not $full) { Write-Warning "ファイル未検出（スキップ）: $($ent.Raw)"; continue }

        $idx++
        $rel = if ($full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) { $full.Substring($root.Length).TrimStart('\', '/').Replace('\', '/') } else { $full.Replace('\', '/') }
        $rd = Read-AutoUtf8 $full
        $txt = Mask-Secrets $rd.Text ([System.IO.Path]::GetExtension($full).ToLowerInvariant())
        $all = $txt -split '\r?\n'; $nAll = $all.Count
        $s = if ($ent.Start -gt 0) { [Math]::Max(1, [Math]::Min($ent.Start, $nAll)) } else { 1 }
        $e = if ($ent.End -gt 0)   { [Math]::Max($s, [Math]::Min($ent.End, $nAll)) }   else { $nAll }
        $hdr = if ($ent.Start -gt 0) { '==== FILE: {0} [L{1}-L{2}] (Encoding: {3}, Lines: {4}/{5}) ====' -f $rel, $s, $e, $rd.Enc, ($e - $s + 1), $nAll }
               else { '==== FILE: {0} (Encoding: {1}, Lines: {2}) ====' -f $rel, $rd.Enc, $nAll }

        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine($hdr)
        for ($ln = $s; $ln -le $e; $ln++) {
            if ($AddLineNumbers) { [void]$sb.AppendLine(('L{0}: {1}' -f $ln, $all[$ln - 1])) } else { [void]$sb.AppendLine($all[$ln - 1]) }
        }
        [void]$sb.AppendLine(('==== END FILE: {0} ====' -f $rel))
        $blk = $sb.ToString()

        if ($SplitFiles) {
            $spPath = Join-Path $OutputDirectory ('{0:D2}_{1}.txt' -f $idx, [System.IO.Path]::GetFileName($full))
            [System.IO.File]::WriteAllText($spPath, $blk, $utf8NoBom)
            $fb = (Get-Item -LiteralPath $spPath).Length; $totalBytes += $fb
            Write-Host ('  [{0:D2}] {1} ({2}, {3:N1} KB) -> {4}' -f $idx, $rel, $rd.Enc, ($fb / 1KB), $spPath)
        } else {
            $blocks.Add($blk.TrimEnd())
            Write-Host ('  [{0:D2}] {1} ({2}, Lines: {3})' -f $idx, $rel, $rd.Enc, ($e - $s + 1))
        }
    }
    if ($idx -eq 0) { throw '変換できたファイルが0件です。-SolutionRoot を確認してください。' }

    if (-not $SplitFiles) {
        $outPath = Join-Path $OutputDirectory $BundleFileName
        $outText = "# NOMINATED SOURCE FILES FOR M365 COPILOT (UTF-8 No BOM)`r`n`r`n" + ($blocks -join "`r`n`r`n") + "`r`n"
        [System.IO.File]::WriteAllText($outPath, $outText, $utf8NoBom)
        $totalBytes = (Get-Item -LiteralPath $outPath).Length
        Write-Host ("[完了] 結合ファイル出力: {0} ({1:N1} KB [BOMなしUTF-8])" -f $outPath, ($totalBytes / 1KB)) -ForegroundColor Green
    }
    $totalKB = [Math]::Round($totalBytes / 1KB, 1)
    if ($totalKB -gt 150) { Write-Warning "合計サイズが 150 KB を超過しています ($totalKB KB)！内部RAGチャンク落ちを防ぐため 5〜8 ファイルに絞るか ファイル名:開始行-終了行 で抜粋してください。" }
    elseif ($totalKB -gt 100) { Write-Warning "合計サイズが 100 KB を超えています ($totalKB KB)。他の添付資料との合算が 150 KB を超えないよう注意してください。" }
}
```

---

## 4. 【初回共通】プロンプト0：『`00_ソース解析レポート.md`』生成

> **実行タイミング**：プロジェクト（またはソリューション）の初回のみ実行します。
> **操作手順**：Web版 M365 Copilot Chat（**Think Deeper** ON）の新規スレッドにデスクトップの **`raw_index.txt`** を添付して送信し、出力されたMarkdown全文を **`00_ソース解析レポート.md`** として保存します（以降の全シナリオ1〜3で毎回使い回します）。

#### プロンプト0：『00_ソース解析レポート.md』生成（プロジェクト初回のみ・`raw_index.txt` 添付）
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

---

## 5. 【シナリオ1】逆引き詳細設計書・不整合チェックシートの一括精査（プロンプト S1-1〜S1-2）

> 詳細ガイド：[`docs/04_reverse-design-verification.md`](docs/04_reverse-design-verification.md) ／ PM完了基準合意：[`docs/01_concept-and-pm-alignment.md`](docs/01_concept-and-pm-alignment.md)
> 実践サンプル：[11: MVC](examples/11_mvc_scenario1_reverse_design.md) ｜ [21: WPF](examples/21_wpf_scenario1_reverse_design.md) ｜ [31: Spring Boot](examples/31_springboot_scenario1_reverse_design.md)

### 5-1. 仕分け3区分定義（A / B / C）

- **区分A：実不整合（要対応）**：現行ソースの実装誤り・処理漏れ、または業務データ・画面動作に実害がある仕様不整合（該当ファイル・行番号と修正方針を提示）
- **区分B：Q&A合意の設計書未反映（コード修正不要）**：現行ソースはQ&A表・仕様確認シートの合意内容通りに実装されており、本体設計書への転記のみが漏れている箇所（反映先シート・項番案と設計書バックログ記録コメントを提示）
- **区分C：表記ブレ・過剰品質・AI逆引きハルシネーション疑い（一括却下／確認返却）**：
  - `[C-1: 表記ブレ]` 半角/全角・用語の軽微な揺れ（例：`受注No` vs `受注番号`）や取消線（廃止仕様）の誤読など実害ゼロの指摘
  - `[C-2: 過剰品質]` 社内イントラ前提・UI入力制御（ドロップダウン固定・`maxlength` 等）・既存基盤作法を無視した過剰指摘
  - `[C-3: AI逆引きハルシネーション疑い]` 逆引き設計書・チェックシート側が推測補完した存在しないメソッド名・架空ルール・根拠不明な記述（PMへの事実確認コメントを提示）

### 5-2. 【シナリオ1】プロンプト1（S1-1）：ドキュメント間トリアージと「裏取り対象ソース」の指名

（添付：`00_ソース解析レポート.md`、対象機能の画面設計書PDF、有効行のみ抜粋した仕様確認シート・Q&A表 `.txt`、精査したい逆引き詳細設計書または不整合チェックシート抜粋 `.txt`［1回5〜15件目安・合計100〜150KB以内］）

~~~text
上流（または別AI）で作成された「逆引き詳細設計書／不整合チェックシート」の妥当性を精査します。
添付した『00_ソース解析レポート.md』、原本の画面設計書、仕様確認シート・Q&A合意抜粋、および精査対象ドキュメント（抜粋）を読み込み、以下の2点を出力してください。

【前提ルール】
・仕様の優先順位は「有効なQ&A合意事項 ＞ 原本画面設計書（取消線・グレー塗潰し等の廃止記述は除外） ＞ 逆引き詳細設計書」とします。
・逆引き詳細設計書やチェックシート自体にも、AIの推測補完（ハルシネーション）、Q&A見落とし、実害のない表記ブレが含まれている前提で扱ってください。

1. ドキュメント間の照合だけで一次判定できる項目の一覧（Q&A合意の本体未反映候補、明らかな表記ブレ・取消線誤読候補）
2. 実質的な仕様不整合の有無や、逆引き記述の真偽を裏取りするために全文を読み込むべきソースコードのファイルパス一覧（画面層だけでなく呼び出し先のViewModel / Form / Logic / Service / DAO / Mapper / 共通基盤 / .resx・messages.properties も含め、優先度順で最大5〜8ファイル程度）

※この時点では推測でコード不具合と断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### 5-3. 【シナリオ1】プロンプト2（S1-2）：指名ソース投入による3区分（A / B / C）一括仕分け

（添付：指名されたソース実ファイル一式［`Convert-SourceToUtf8Text.ps1` またはVDI直貼り②で行番号付きUTF-8 `.txt` に変換したもの］）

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

---

## 6. 【シナリオ2】単体テスト「すべてを疑う4点突合」（5区分判定 ＋ プロンプト1〜3）

> 詳細ガイド：[`docs/05_unit-test-4way-verification.md`](docs/05_unit-test-4way-verification.md)
> 実践サンプル：[12: MVC](examples/12_mvc_scenario2_unit_test_4way.md) ｜ [22: WPF](examples/22_wpf_scenario2_unit_test_4way.md) ｜ [32: Spring Boot](examples/32_springboot_scenario2_unit_test_4way.md)

### 6-1. 「すべてを疑う4点突合」の5区分判定定義

- **① 妥当（問題なし）**：仕様・テストケース・エビデンス・ソースすべて整合 → 確認完了の旨を出力
- **② テストケース・前提自体の誤り・過剰品質**：テスト仕様書（AI生成含む）の前提ミス、期待値誤り、過剰品質ケース → ケース修正・対象外化の根拠とフィードバック文案を出力
- **③ テスト実施ミス・エビデンス不備**：実施者の操作違い、初期データ準備ミス、古い資材での実施、証跡不足 → 再テスト依頼の手順とフィードバック文案を出力
- **④ 設計書間の矛盾・仕様要確認**：画面設計・詳細設計・Q&A表の間で記述が食い違い正解が定まらない → PM/リーダーへの仕様確認質問文案を出力
- **⑤ ソースの不具合（要修正）**：要件・テストともに妥当で実装側のバグまたは考慮漏れ → 該当ファイル・行・原因と修正コード差分を出力

### 6-2. プロンプト1：前提資料の読み込みと「調査対象ソース」の指名

（添付：`00_ソース解析レポート.md`、画面設計書［シート限定PDF等］、詳細設計書、仕様確認シート・Q&A・DB定義、単体テスト仕様書の `.txt` 抜粋［`ut_target_cases.txt`：5〜15件単位］ ※添付上限を超える場合は2回に分けて送信）

~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Form / Logic / Service / DAO / Mapper / Repository / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

### 6-3. プロンプト2：指名ソース＋エビデンス投入と「すべてを疑う4点突合」

（添付：指名されたソース実ファイル一式［`nominated_sources_utf8.txt` または個別 `.txt`］ ＋ 対象ケースのエビデンス画像を `Win + Shift + S` → チャット欄へ `Ctrl + V` で直貼り［1回3〜5枚目安］）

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

<details>
<summary><b>💡 オプション追記：曖昧な期待値・過剰品質テスト・マスタ不備をさらに厳格に弾きたい場合の追記ブロック</b></summary>

プロンプト2の末尾に以下を続けて貼り付けると、「正しく表示されること」等の曖昧ケースやマスタ未投入NGを誤って①や⑤に判定する事故を防げます。

~~~text
【追加の判定基準（厳格適用）】
・期待値が「正しく表示されること」「エラーにならないこと」等と曖昧な場合は『①問題なし』にせず、『②テストケース・前提自体の誤り』として設計書・メッセージ定義に基づく具体的な期待値案を提示してください。
・画面UI上（ドロップダウンやMaxLength）で入力不可能な値や業務前提外のケースは過剰品質とみなし、『②過剰品質（対象外化候補）』として切り捨てる根拠を明記してください。
・ソース上は正常分岐する条件でNG画面（Ctrl+V画像）が出ている場合は、即『⑤ソースの不具合』と断定せず、先に『③テスト実施ミス・エビデンス不備』（前提マスタ不足・環境設定差異・旧資材・画像誤貼付）の可能性を検証してください。
・DB更新を伴う処理で画面キャプチャしかなくDB結果・ログが不足している場合は、『③エビデンス不備』として確認すべきテーブルと列を指摘してください。
~~~

</details>

### 6-4. プロンプト3：修正コード差分の作成（⑤ソース不具合と判定されたケースのみ）

~~~text
判定で「⑤ソースの不具合」となったケースNo.[XXX]について、既存の実装方針（[技術スタック例：C# / .NET Framework 4.8 / ASP.NET MVC 5 または WPF、あるいは Java 17 / Spring Boot 3.x / Thymeleaf + MyBatis]）の作法を崩さずに修正する手順と、修正後のソースコード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

---

## 7. 【シナリオ3】ファイル指名型の不具合原因調査と既存作法厳守の最小差分修正（プロンプト S3-1〜S3-3）

> 詳細ガイド：[`docs/06_targeted-bug-investigation.md`](docs/06_targeted-bug-investigation.md) ／ アーキテクチャ別の罠：[`docs/03_architecture-playbook.md`](docs/03_architecture-playbook.md)
> 実践サンプル：[13: MVC](examples/13_mvc_scenario3_bug_investigation.md) ｜ [23: WPF](examples/23_wpf_scenario3_bug_investigation.md) ｜ [33: Spring Boot](examples/33_springboot_scenario3_bug_investigation.md)

### 7-1. 【シナリオ3】プロンプト1（S3-1）：不具合事象の整理と「調査対象ソース」の指名

（添付：`00_ソース解析レポート.md`、不具合事象・再現手順・エラーログ抜粋 `.txt`、関連設計書・DB定義抜粋［ある場合］＋ エラー画面キャプチャを `Win + Shift + S` → `Ctrl + V` で直貼り）

~~~text
発生している不具合の原因調査を行います。
添付した『00_ソース解析レポート.md』、事象・再現手順メモ、エラー画面キャプチャを読み込み、以下の2点を出力してください。

1. 現時点で想定される原因仮説の切り分け（①画面UI・JS・XAMLバインディング層 / ②業務ロジック・状態引き継ぎ層 / ③共通基盤・DB・文字コード層 / ④マスタデータ・環境設定・古い資材などの非コード要因）
2. 原因を特定するために全文を読み込むべきソースコードのファイルパス一覧（対象画面一式に加え、継承元の BaseController / BaseViewModel、共通DB基盤 DbManager / DbExecutor、画面固有 .js / Converter / *Mapper.xml / .resx・messages.properties も含め、優先度順で最大5〜8ファイル程度）

※ASP.NET MVCの場合は「Controller + ViewModel + .cshtml + 画面固有.js」、WPFの場合は「.xaml + .xaml.cs（省略禁止） + ViewModel + 関連Converter」、Spring Bootの場合は「Controller + Form + Thymeleaf .html + 画面固有.js + Service + *Mapper.xml（省略禁止）」をセットで候補に含めてください。
※この時点では推測で原因や修正コードを断定せず、指名ファイルごとの確認観点のみを出してください。
~~~

### 7-2. 【シナリオ3】プロンプト2（S3-2）：指名ソース投入による根本原因の特定

（添付：指名されたソース実ファイル一式［`Convert-SourceToUtf8Text.ps1` またはVDI直貼り②で行番号付きUTF-8 `.txt` に変換したもの］＋ 必要に応じて対象テーブルのデータ抜粋や機密マスク済み `.config` / `.yml` 抜粋）

~~~text
指名されたソースファイルを添付しました。
再現手順・エラー画面の状態とソースコードの実行経路を行単位でトレースし、以下の3点を出力してください。

1. 根本原因の判定（①ソースコードの不具合 / ②前提マスタデータ・環境設定・資材差異 / ③設計仕様自体の未定義・矛盾）
2. 原因箇所の実行トレースと根拠（該当ファイル名、行番号 Lxx、変数の値・状態遷移、なぜ特定操作で不具合が起きるかのメカニズム）
3. 同一ファイル内や共通部品における類似バグ・波及箇所の有無

※ストアドプロシージャ（.sql）や呼び出し元クラスなど追加で読むべきファイルがあれば、推測で補完せずファイルパスを追加指名してください。
~~~

### 7-3. 【シナリオ3】プロンプト3（S3-3）：既存アーキテクチャ厳守の最小差分修正コード＆デグレ影響チェックリスト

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

## 8. ASP.NET MVC / WPF / Spring Boot 指名漏れ防止チェック表 ＆ 詳細ドキュメント一覧

### 8-1. プロンプト1の指名結果に対する「必須セット漏れ」クイックチェック表

Copilotがプロンプト1で5〜8ファイルを指名した際、以下の相棒ファイルが抜けていたら手動で1〜2個追加して変換すると、1発で原因に到達できます。

| アーキテクチャ | 必ずセットで含める指名ファイル（5〜8ファイル枠内） | よくある見落とし罠（[`docs/03`](docs/03_architecture-playbook.md) 参照） |
| :--- | :--- | :--- |
| **ASP.NET MVC**<br>（例：`OrderFlow.Web`） | 1. 対象 `*Controller.cs`（100KB超なら `Controller.cs:100-280` で抜粋）<br>2. 対象 `*ViewModel.cs`<br>3. 対象 `Views/*/*.cshtml`<br>4. 画面固有 `Scripts/app/*.js`（存在する場合）<br>5. 呼び出し先 `*Logic.cs` / `*Dao.cs` ＋ `Common/BaseController.cs` / `DbManager.cs`<br>6. 文言・設定突合時は `Resources/Messages.resx` / `Web.config` | ・画面JSと `ModelState` の二重バリデーション乖離<br>・`!ModelState.IsValid` 再描画時の `ViewBag` ドロップダウン空落ち<br>・`HiddenFor` 欠落や `disabled` / `[Bind]` によるPOST値消失 |
| **WPF**<br>（例：`WarehouseClient.Wpf`） | 1. 対象 `Views/*Window.xaml`<br>2. 対象 `Views/*Window.xaml.cs`（**MVVM画面でも省略厳禁**）<br>3. 対象 `ViewModels/*ViewModel.cs`<br>4. XAML内で参照している `Converters/*Converter.cs`<br>5. 呼び出し先 `*Logic.cs` / `*Dao.cs` ＋ `Common/BaseViewModel.cs` / `DbExecutor.cs`<br>6. 文言・ストアド突合時は `Properties/Resources.resx` / `*.sql` | ・`.xaml.cs` イベントハンドラと ViewModel `ICommand` の二重更新競合<br>・`UpdateSourceTrigger=LostFocus` 起因のFキー／ツールバー押下時未反映<br>・`{Binding}` パス誤り（例外にならず空欄になるサイレント失敗）<br>・`DataRow` の `DBNull.Value` キャスト例外 |
| **Spring Boot**<br>（例：`ProcureFlow.Boot`） | 1. 対象 `*Controller.java`<br>2. 対象 `*Form.java`<br>3. 対象 `templates/*/*.html`（または `.jsp`）<br>4. 画面固有 `static/js/*.js`（存在する場合）<br>5. 呼び出し先 `*Service.java` ＋ `*Mapper.java` ＋ **`*Mapper.xml`（省略厳禁）**<br>6. 文言・設定突合時は `messages.properties` / `application.yml` | ・業務エラー再描画時の `Model`（プルダウン選択肢）再設定漏れ<br>・`th:field="*{version}"` hidden 欠落・`disabled` によるPOST消失<br>・`BigDecimal.compareTo`（`> 0` vs `>= 0`）と画面JS/Formの乖離<br>・`@Transactional(rollbackFor)` 漏れ・MyBatis `<if test="x == '1'">` OGNL罠 |

### 8-2. リポジトリ全ドキュメント・スクリプト・実践サンプル一覧

| ファイル | 困ったときの参照先 |
| :--- | :--- |
| [`README.md`](README.md) | プロジェクト全体像・4段階パイプライン図・5分クイックスタート |
| [`docs/00_onboarding-for-beginners.md`](docs/00_onboarding-for-beginners.md) | **【超入門ガイド】** AI駆動開発やPowerShellがはじめての方向け・専門用語ゼロのやさしい解説＆不安解消Q&A |
| [`docs/01_concept-and-pm-alignment.md`](docs/01_concept-and-pm-alignment.md) | 「非対称AIによるAI疲れ」の打開策・PMとの完了基準（過剰品質・表記ブレ切り捨て）合意テンプレ |
| [`docs/02_context-optimization.md`](docs/02_context-optimization.md) | 100〜150KB上限と内部RAGチャンク落ち対策・Excel設計書PDF化／TSV抜粋／`Win+Shift+S` 直貼り詳細手順 |
| [`docs/03_architecture-playbook.md`](docs/03_architecture-playbook.md) | ASP.NET MVC / WPF / Spring Boot 別のファイル指名パターンとレガシー・ハイブリッド特有の重点検証観点 |
| [`docs/04_reverse-design-verification.md`](docs/04_reverse-design-verification.md) | シナリオ1詳細：逆引き詳細設計書・大量チェックシートを区分A/B/Cへ一括トリアージする実践手順 |
| [`docs/05_unit-test-4way-verification.md`](docs/05_unit-test-4way-verification.md) | シナリオ2詳細：単体テスト「すべてを疑う4点突合」と5区分判定（①〜⑤）の完全運用マニュアル |
| [`docs/06_targeted-bug-investigation.md`](docs/06_targeted-bug-investigation.md) | シナリオ3詳細：ファイル指名型の不具合調査と既存作法厳守の最小差分修正 |
| [`docs/07_pm-stakeholder-assurance-guide.md`](docs/07_pm-stakeholder-assurance-guide.md) | **【PM・関係者向け】** 品質担保・安全性・生産性の解説ガイド（専門用語なし・FAQ・5分説明テンプレ付） |
| [`scripts/Extract-SourceIndex.ps1`](scripts/Extract-SourceIndex.ps1) | MVC / WPF / Spring Boot 対応ソース構造リスト（`raw_index.txt`）抽出スクリプト本体 |
| [`scripts/Convert-SourceToUtf8Text.ps1`](scripts/Convert-SourceToUtf8Text.ps1) | 指名ソース一式のBOMなしUTF-8 `.txt` 変換（結合／個別・行番号付与・機密マスク・サイズ警告付き）本体 |
| **10系：ASP.NET MVC サンプル**<br>（`OrderFlow.Web`） | [`10 Onboarding`](examples/10_mvc_onboarding.md) ｜ [`11 シナリオ1`](examples/11_mvc_scenario1_reverse_design.md) ｜ [`12 シナリオ2`](examples/12_mvc_scenario2_unit_test_4way.md) ｜ [`13 シナリオ3`](examples/13_mvc_scenario3_bug_investigation.md) |
| **20系：WPF サンプル**<br>（`WarehouseClient.Wpf`） | [`20 Onboarding`](examples/20_wpf_onboarding.md) ｜ [`21 シナリオ1`](examples/21_wpf_scenario1_reverse_design.md) ｜ [`22 シナリオ2`](examples/22_wpf_scenario2_unit_test_4way.md) ｜ [`23 シナリオ3`](examples/23_wpf_scenario3_bug_investigation.md) |
| **30系：Spring Boot サンプル**<br>（`ProcureFlow.Boot`） | [`30 Onboarding`](examples/30_springboot_onboarding.md) ｜ [`31 シナリオ1`](examples/31_springboot_scenario1_reverse_design.md) ｜ [`32 シナリオ2`](examples/32_springboot_scenario2_unit_test_4way.md) ｜ [`33 シナリオ3`](examples/33_springboot_scenario3_bug_investigation.md) |

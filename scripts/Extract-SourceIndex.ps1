<#
.SYNOPSIS
    C#（ASP.NET MVC / WPF）・Java（Spring Boot）ソリューション／プロジェクトから Web版 M365 Copilot 用の軽量ソース構造リスト（raw_index.txt）を抽出します。

.DESCRIPTION
    制約環境（VDI・拡張機能不可・Web版 Microsoft 365 Copilot Chat のみ利用可）において、
    コーディングエージェントの「Repo Map（全体構造地図）」生成ステップを Windows PowerShell 5.1 標準機能のみで再現する読み取り専用スクリプトです。

    【主な特徴】
    - 完全読み取り専用・外部モジュール不要・外部ネットワーク通信ゼロ（既存ソースを一切変更しません）
    - Shift-JIS（CP932）/ UTF-8（BOMあり・なし）/ UTF-16（LE・BE）を自動判別し、文字化けなしで抽出
    - 出力ファイル（既定：デスクトップの raw_index.txt）は常に「BOMなし UTF-8」で保存
    - Web.config / App.config / application.properties / application.yml の接続文字列やパスワード系設定値を自動マスク
    - bin / obj / packages / target / build / .gradle / node_modules / 自動生成コード / jQuery等の外部JSライブラリを自動除外

.PARAMETER SolutionRoot
    走査対象のソリューションまたはプロジェクトのルートフォルダパス（別名: -ProjectRoot）。既定値はカレントディレクトリです。

.PARAMETER OutputPath
    抽出結果テキストの出力先フルパス。既定値はデスクトップの raw_index.txt です。

.PARAMETER TargetSubFolder
    巨大モノリス環境で出力が 120KB を超える場合に、走査対象を絞り込む相対サブフォルダ名（例: "OrderFlow.Web"）。

.PARAMETER MaxLineLength
    抽出する1行あたりの最大文字数（超過分は末尾を ... で省略）。既定値は 180 です。

.PARAMETER MaxMatchesPerFile
    1ファイルあたりの最大抽出行数（Fat Controller 等での肥大化防止用）。既定値は 120 です。

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"

.EXAMPLE
    # Spring Boot プロジェクトで -ProjectRoot 指定する場合
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -ProjectRoot "C:\Work\ProcureFlow"

.EXAMPLE
    # 巨大ソリューションで対象プロジェクトのみに絞り込む場合
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"

.EXAMPLE
    # VDI環境で .ps1 ファイル実行が制限されている場合（コンソール直接貼り付け）
    # & { <このファイルの中身を貼り付け> } -SolutionRoot "C:\Work\OrderFlow"
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [Alias('ProjectRoot')]
    [string]$SolutionRoot = (Get-Location).Path,

    [Parameter()]
    [string]$OutputPath = '',

    [Parameter()]
    [string]$TargetSubFolder = '',

    [Parameter()]
    [ValidateRange(60, 1000)]
    [int]$MaxLineLength = 180,

    [Parameter()]
    [ValidateRange(10, 1000)]
    [int]$MaxMatchesPerFile = 120
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($PSVersionTable.PSVersion.Major -lt 5) {
    throw "このスクリプトの実行には Windows PowerShell 5.1 以上が必要です。（現在のバージョン: $($PSVersionTable.PSVersion)）"
}

#region ヘルパー関数定義

function Read-SourceFileAutoEncoding {
    <#
    .SYNOPSIS
        BOM有無および厳密UTF-8検証により、UTF-8 / UTF-16 / Shift-JIS(CP932) を自動判別してテキストを読み込みます。
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$LiteralPath
    )

    [byte[]]$bytes = [System.IO.File]::ReadAllBytes($LiteralPath)
    if ($bytes.Length -eq 0) {
        return [pscustomobject]@{
            Text         = ''
            EncodingName = 'UTF-8 (Empty)'
            Lines        = @()
        }
    }

    [string]$decodedText = ''
    [string]$encodingName = ''

    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $utf8 = New-Object System.Text.UTF8Encoding($false, $false)
        $decodedText = $utf8.GetString($bytes, 3, $bytes.Length - 3)
        $encodingName = 'UTF-8 (BOM)'
    }
    elseif ($bytes.Length -ge 4 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE -and $bytes[2] -eq 0x00 -and $bytes[3] -eq 0x00) {
        $decodedText = [System.Text.Encoding]::UTF32.GetString($bytes, 4, $bytes.Length - 4)
        $encodingName = 'UTF-32 LE'
    }
    elseif ($bytes.Length -ge 4 -and $bytes[0] -eq 0x00 -and $bytes[1] -eq 0x00 -and $bytes[2] -eq 0xFE -and $bytes[3] -eq 0xFF) {
        $utf32Be = New-Object System.Text.UTF32Encoding($true, $true)
        $decodedText = $utf32Be.GetString($bytes, 4, $bytes.Length - 4)
        $encodingName = 'UTF-32 BE'
    }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        $decodedText = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
        $encodingName = 'UTF-16 LE'
    }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        $decodedText = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
        $encodingName = 'UTF-16 BE'
    }
    else {
        # BOMなしファイル：厳密なUTF-8デコードを試行し、不正バイト列があれば Shift-JIS（CP932）へフォールバック
        $utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
        try {
            $decodedText = $utf8Strict.GetString($bytes)
            $encodingName = 'UTF-8 (No BOM)'
        }
        catch [System.Text.DecoderFallbackException] {
            $cp932 = [System.Text.Encoding]::GetEncoding(932)
            $decodedText = $cp932.GetString($bytes)
            $encodingName = 'Shift-JIS (CP932)'
        }
    }

    $rawLines = [regex]::Split($decodedText, "\r\n|\r|\n")
    if ($rawLines.Count -gt 0 -and $rawLines[$rawLines.Count - 1] -eq '') {
        if ($rawLines.Count -eq 1) {
            $lines = @()
        }
        else {
            $lines = $rawLines[0..($rawLines.Count - 2)]
        }
    }
    else {
        $lines = $rawLines
    }

    return [pscustomobject]@{
        Text         = $decodedText
        EncodingName = $encodingName
        Lines        = @($lines)
    }
}

function Format-IndexLine {
    <#
    .SYNOPSIS
        空白を整形し、指定文字数を超える行を安全に切り詰めます。
    #>
    param(
        [Parameter(Mandatory = $true)]
        [int]$LineNumber,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Content,

        [Parameter(Mandatory = $true)]
        [int]$Limit
    )

    $normalized = ($Content -replace '\s+', ' ').Trim()
    if ($normalized.Length -gt $Limit) {
        $normalized = $normalized.Substring(0, $Limit - 3) + '...'
    }
    return ('  L{0}: {1}' -f $LineNumber, $normalized)
}

function Protect-ConnectionStringValue {
    <#
    .SYNOPSIS
        connectionString 属性内のパスワード・シークレット情報を自動マスクします。
    #>
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$ConnectionString
    )

    if ([string]::IsNullOrWhiteSpace($ConnectionString)) {
        return ''
    }

    $masked = $ConnectionString
    # Key=Value 形式の機密項目をマスク
    $masked = [regex]::Replace(
        $masked,
        '(?i)\b(Password|Passwd|Pwd|Secret|ClientSecret|AccountKey|SharedAccessKey|AccessKey|ApiKey|Token|User\s*ID|Uid)\s*=\s*[^;"''&\s]+',
        '$1=***MASKED***'
    )

    # Key=Value 構造を持たない独自暗号化文字列等の場合は全体をマスク
    if ($masked -notmatch '=') {
        return '***MASKED_CONNECTION_STRING***'
    }

    return $masked
}

function Get-RelativePathCompat {
    <#
    .SYNOPSIS
        PowerShell 5.1 互換の相対パス算出関数（スラッシュ区切りに正規化）。
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$BasePath,

        [Parameter(Mandatory = $true)]
        [string]$FullPath
    )

    $normalizedBase = $BasePath.TrimEnd('\', '/') + '\'
    if ($FullPath.StartsWith($normalizedBase, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $FullPath.Substring($normalizedBase.Length).Replace('\', '/')
    }
    return $FullPath.Replace('\', '/')
}

function Test-ExcludedSourceFile {
    <#
    .SYNOPSIS
        自動生成コードやサードパーティ製JSライブラリ等の除外対象ファイルを判定します。
    #>
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileInfo]$File,

        [Parameter(Mandatory = $true)]
        [string]$RelativePath
    )

    $name = $File.Name
    $ext = $File.Extension.ToLowerInvariant()

    if ($ext -eq '.cs') {
        if ($name -match '(?i)(\.Designer\.cs|\.g\.cs|\.g\.i\.cs|AssemblyInfo\.cs|\.AssemblyAttributes\.cs|^Reference\.cs)$') {
            return $true
        }
    }
    elseif ($ext -eq '.js') {
        if ($name -match '(?i)(\.min\.js|\.intellisense\.js|^_references\.js)$') {
            return $true
        }
        # lib/ や vendor/ 配下の外部スクリプトを除外
        if ($RelativePath -match '(?i)(^|/)(lib|vendor|packages|node_modules|webjars)/') {
            return $true
        }
        # 代表的なサードパーティ製JSライブラリを除外
        if ($name -match '(?i)^(jquery|bootstrap|modernizr|respond|popper|knockout|datatables|select2|moment|lodash|underscore|chart|toastr|sweetalert|fontawesome)($|[\.\-\d_])') {
            return $true
        }
    }
    elseif ($ext -eq '.html') {
        if ($RelativePath -match '(?i)(^|/)(lib|vendor|packages|node_modules|webjars)/') {
            return $true
        }
    }
    elseif ($ext -eq '.config') {
        # NuGet パッケージ一覧や変換後 config は除外
        if ($name -ieq 'packages.config' -or $name -match '(?i)\.(Debug|Release|dll|exe)\.config$') {
            return $true
        }
    }
    elseif ($ext -eq '.xml') {
        # pom.xml / MyBatis Mapper / Spring XML / mybatis-config のみを残し、logback や IDE 設定 XML は除外
        if ($name -match '(?i)^(logback.*\.xml|log4j.*\.xml|checkstyle.*\.xml|spotbugs.*\.xml|pmd.*\.xml|workspace\.xml|misc\.xml|modules\.xml|compiler\.xml)$') {
            return $true
        }
        if ($RelativePath -match '(?i)(^|/)\.mvn/') {
            return $true
        }
    }
    elseif ($ext -eq '.properties') {
        if ($name -match '(?i)^(maven-wrapper\.properties|gradle-wrapper\.properties)$') {
            return $true
        }
    }

    return $false
}

function ConvertFrom-BasicXmlEntities {
    param([AllowEmptyString()][string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return '' }
    return $Value.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&apos;', "'").Replace('&amp;', '&')
}

#endregion ヘルパー関数定義

#region パス検証・初期設定

if (-not (Test-Path -LiteralPath $SolutionRoot -PathType Container)) {
    throw "指定された SolutionRoot が見つかりません: $SolutionRoot"
}
$resolvedSolutionRoot = (Resolve-Path -LiteralPath $SolutionRoot).Path

$scanRoot = $resolvedSolutionRoot
if (-not [string]::IsNullOrWhiteSpace($TargetSubFolder)) {
    $candidateSub = Join-Path $resolvedSolutionRoot $TargetSubFolder
    if (-not (Test-Path -LiteralPath $candidateSub -PathType Container)) {
        throw "指定された TargetSubFolder が見つかりません: $candidateSub"
    }
    $scanRoot = (Resolve-Path -LiteralPath $candidateSub).Path
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $desktopPath = [Environment]::GetFolderPath('Desktop')
    if ([string]::IsNullOrWhiteSpace($desktopPath) -or -not (Test-Path -LiteralPath $desktopPath -PathType Container)) {
        $desktopPath = (Get-Location).Path
    }
    $OutputPath = Join-Path $desktopPath 'raw_index.txt'
}

$outputParentDir = Split-Path -Path $OutputPath -Parent
if (-not [string]::IsNullOrWhiteSpace($outputParentDir) -and -not (Test-Path -LiteralPath $outputParentDir -PathType Container)) {
    New-Item -ItemType Directory -Path $outputParentDir -Force | Out-Null
}

#endregion パス検証・初期設定

#region ディレクトリ走査（除外フォルダを枝刈りして高速収集）

$excludedDirNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
foreach ($dirName in @('bin', 'obj', 'packages', '.git', '.vs', '.vscode', 'node_modules', 'TestResults', '_tmp', 'bower_components', 'target', 'build', '.gradle', '.mvn', '.idea', '.settings', 'out')) {
    [void]$excludedDirNames.Add($dirName)
}

$targetExtensions = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
foreach ($extName in @('.cs', '.cshtml', '.xaml', '.js', '.resx', '.config', '.sql', '.java', '.html', '.jsp', '.xml', '.properties', '.yml', '.yaml')) {
    [void]$targetExtensions.Add($extName)
}

$targetFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
$excludedFileCount = 0

$dirQueue = New-Object 'System.Collections.Generic.Queue[System.IO.DirectoryInfo]'
$dirQueue.Enqueue((New-Object System.IO.DirectoryInfo($scanRoot)))

while ($dirQueue.Count -gt 0) {
    $currentDir = $dirQueue.Dequeue()

    foreach ($subDir in $currentDir.GetDirectories()) {
        if (-not $excludedDirNames.Contains($subDir.Name)) {
            $dirQueue.Enqueue($subDir)
        }
    }

    foreach ($file in $currentDir.GetFiles()) {
        if (-not $targetExtensions.Contains($file.Extension)) {
            continue
        }
        $relPath = Get-RelativePathCompat -BasePath $resolvedSolutionRoot -FullPath $file.FullName
        if (Test-ExcludedSourceFile -File $file -RelativePath $relPath) {
            $excludedFileCount++
            continue
        }
        $targetFiles.Add($file)
    }
}

$sortedFiles = @($targetFiles | Sort-Object { Get-RelativePathCompat -BasePath $resolvedSolutionRoot -FullPath $_.FullName })

#endregion ディレクトリ走査

#region 正規表現パターン定義（コンパイル済み）

$rxOpt = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Compiled

# 1. C# 共通・MVC・WPF コード抽出パターン
$rxCsNamespace   = New-Object regex('^\s*namespace\s+[\w\.]+', $rxOpt)
$rxCsTypeDecl    = New-Object regex('^\s*(?:public|internal|protected|private)?\s*(?:abstract\s+|static\s+|sealed\s+|partial\s+)*(?:class|interface|struct|enum)\s+\w+', $rxOpt)
$rxCsCtorDecl    = New-Object regex('^\s*(?:public|protected|internal|static)\s+[A-Z]\w*\s*\(', $rxOpt)
$rxCsDiField     = New-Object regex('^\s*(?:private|protected|internal)\s+readonly\s+[\w\<\>\.\[\]\?]+\s+[_a-zA-Z]\w*\s*[;=]', $rxOpt)
$rxCsAttributes  = New-Object regex('^\s*\[(?:Route|RoutePrefix|HttpGet|HttpPost|HttpPut|HttpDelete|HttpPatch|Authorize|AllowAnonymous|ValidateAntiForgeryToken|ValidateInput|Bind|ActionName|OutputCache|HandleError|Required|StringLength|MaxLength|MinLength|Range|RegularExpression|Display|DisplayName|DisplayFormat|DataType|Compare|ReadOnly|Editable|HiddenInput|Key|Remote)\b', $rxOpt)
$rxCsMemberDecl  = New-Object regex('^\s*(?:public|protected|internal)\s+(?:virtual\s+|override\s+|abstract\s+|static\s+|async\s+|new\s+|readonly\s+|const\s+)*[\w\<\>\[\]\?\.,\s]+\s+\w+\s*(?:\(|\{|=>|=)', $rxOpt)
$rxCsEventMethod = New-Object regex('(?:\bobject\s+sender\s*,\s*[\w\.]*EventArgs\b|^\s*(?:private\s+)?(?:async\s+)?(?:void|Task)\s+\w+_(?:Click|Loaded|Unloaded|SelectionChanged|TextChanged|Checked|Unchecked|Closing|Closed|KeyDown|PreviewKeyDown|MouseDoubleClick)\s*\()', $rxOpt)
$rxCsWiringNew   = New-Object regex('\bnew\s+[A-Z]\w*(?:Service|Logic|Dao|Repository|Helper|Mapper|Manager|Db|Executor|Client|Window|Dialog|ViewModel|Converter)\s*[\(<]', $rxOpt)
$rxCsDbAndEnc    = New-Object regex('(?:\bCommandType\.StoredProcedure\b|\bStringBuilder\b|\bSqlCommand\b|\bSqlConnection\b|\bSqlDataAdapter\b|\bSqlParameter\b|\bExecuteNonQuery\b|\bExecuteReader\b|\bExecuteScalar\b|\bExecuteDataTable\b|\bExecuteQueryDataTable\b|\bExecuteStoredProc\b|\bBeginTransaction\b|\bBeginTran\b|\bDataTable\b|\bDataRow\b|\bDbManager\b|\bDbExecutor\b|\bEncoding\.GetEncoding\b|\bRegisterProvider\b|\bCodePagesEncodingProvider\b|\busp_\w+|"(?:SELECT|INSERT|UPDATE|DELETE|MERGE|EXEC)\s+)', $rxOpt)
$rxCsMvcState    = New-Object regex('(?:\bModelState\b|\bViewBag\.|\bViewData\[|\bTempData\[|\bSession\[)', $rxOpt)
$rxCsWpfFeatures = New-Object regex('(?:\bICommand\b|\bRelayCommand\b|\bDelegateCommand\b|\bINotifyPropertyChanged\b|\bIValueConverter\b|\bIMultiValueConverter\b|\bOnPropertyChanged\b|\bRaisePropertyChanged\b|\bSetProperty\b|\.ShowDialog\s*\(|\bMessageBox\.Show\s*\(|\bVisualTreeHelper\b|\bDataContext\s*=)', $rxOpt)

# 2. ASP.NET MVC Razor (.cshtml) & JavaScript (.js) パターン
$rxCshtml = New-Object regex('(?:@model\b|Html\.BeginForm|Ajax\.BeginForm|<form\b|\basp-action\s*=|\basp-controller\s*=|HiddenFor|type\s*=\s*["'']hidden["'']|DropDownList(?:For)?|@Url\.Action|@Html\.Action\b|@Html\.Partial|<script\b[^>]*\bsrc\s*=|@Scripts\.Render|\bViewBag\.|\bViewData\[|\bTempData\[|\bSession\[|\bdisabled\b|\breadonly\b)', $rxOpt)
$rxJs     = New-Object regex('(?:\bfunction\s+\w+\s*\(|\b(?:const|let|var)\s+\w+\s*=\s*(?:async\s*)?(?:function|\([^)]*\)\s*=>)|\$\.(?:ajax|post|get|getJSON)\s*\(|\bfetch\s*\(|\baxios\.|\burl\s*:\s*["''`]|["'']/(?:api|[A-Z]\w+)/[\w/\-]+["'']|\.(?:validate|rules|submit)\s*\(|\.on\s*\(\s*["''](?:click|submit|change)\b)', $rxOpt)

# 3. WPF XAML (.xaml) パターン
$rxXaml   = New-Object regex('(?:\bx:Class\s*=|\bTitle\s*=|\bHeader\s*=|\bd:DataContext\s*=|\bDataContext\b|\bx:Name\s*=|\{Binding\b|\bUpdateSourceTrigger\s*=|\bConverter\s*=|\bStaticResource\b|\bCommand\s*=|\b(?:Click|Loaded|Unloaded|SelectionChanged|TextChanged|Checked|Unchecked|Closing|Closed|MouseDoubleClick|PreviewKeyDown)\s*=|<DataGrid\b|\bDataGridTemplateColumn\b|\bSelectedItem\s*=|\bSelectedValue\s*=)', $rxOpt)

# 4. SQL (.sql) パターン
$rxSql    = New-Object regex('^\s*(?:CREATE|ALTER)\s+(?:PROC|PROCEDURE|VIEW|FUNCTION|TABLE)\s+[\w\[\]\.]+', $rxOpt)

# 5. Java / Spring Boot (.java / .html / .jsp / .xml) パターン
$rxJavaPackage = New-Object regex('^\s*package\s+[\w\.]+;', $rxOpt)
$rxJavaType    = New-Object regex('^\s*(?:public|protected|private)?\s*(?:abstract\s+|final\s+|static\s+|sealed\s+)*(?:class|interface|enum|record)\s+\w+', $rxOpt)
$rxJavaDiField = New-Object regex('^\s*(?:private|protected)\s+(?:final\s+)?[\w\<\>\.\[\]\?]+\s+\w+\s*;', $rxOpt)
$rxJavaAnno    = New-Object regex('^\s*@(?:Controller|RestController|Service|Repository|Component|Mapper|Configuration|ControllerAdvice|RestControllerAdvice|RequestMapping|GetMapping|PostMapping|PutMapping|DeleteMapping|PatchMapping|Transactional|Valid|Validated|ModelAttribute|InitBinder|ExceptionHandler|PreAuthorize|NotNull|NotBlank|NotEmpty|Size|Min|Max|DecimalMin|DecimalMax|Digits|Pattern|Email|DateTimeFormat|NumberFormat|Autowired|Value|Select|Insert|Update|Delete)\b', $rxOpt)
$rxJavaMethod  = New-Object regex('^\s*(?:public|protected)\s+(?:static\s+|final\s+|synchronized\s+|default\s+|[\<\w,\s\?\>]+\s+)?[\w\<\>\[\]\?\.,]+\s+\w+\s*\(', $rxOpt)
$rxJavaWiring  = New-Object regex('(?:\bmodel\.addAttribute\s*\(|\bbindingResult\b|\bredirectAttributes\.addFlashAttribute\s*\(|\bjdbcTemplate\b|\bStringBuilder\b|\bnew\s+[A-Z]\w*(?:Service|Helper|Mapper|Dao|Form|Dto|Entity|Exception)\s*[\(<]|\bCharset\.forName\s*\(|\bStandardCharsets\b)', $rxOpt)

$rxThymeleaf   = New-Object regex('(?:<title\b|<form\b|\bth:action\s*=|\bth:object\s*=|\bth:field\s*=|\bth:each\s*=|\bth:if\s*=|\bth:unless\s*=|\bth:errors\s*=|\btype\s*=\s*["'']hidden["'']|<select\b|\bdisabled\b|\breadonly\b|<script\b[^>]*\bsrc\s*=|\bsec:authorize\s*=)', $rxOpt)
$rxJsp         = New-Object regex('(?:<%@|\b<form:|\b<c:|\b<sec:|\b<spring:|<form\b|\btype\s*=\s*["'']hidden["'']|<select\b|\bdisabled\b|\breadonly\b|<script\b[^>]*\bsrc\s*=)', $rxOpt)
$rxMyBatisXml  = New-Object regex('(?:<mapper\b|</mapper>|<resultMap\b|<select\b|<insert\b|<update\b|<delete\b|<sql\b|<if\s+test\s*=|\$\{[^}]+\})', $rxOpt)
$rxPomXml      = New-Object regex('(?:<groupId>|<artifactId>|<version>|<java\.version>|spring-boot-starter|mybatis)', $rxOpt)

#endregion 正規表現パターン定義

#region ファイル別インデックス抽出処理

$extCounts = @{}
$encCounts = @{}
$keyInfraFiles = New-Object 'System.Collections.Generic.List[string]'
$bodyBuilder = New-Object System.Text.StringBuilder(65536)

foreach ($file in $sortedFiles) {
    $relPath = Get-RelativePathCompat -BasePath $resolvedSolutionRoot -FullPath $file.FullName
    $ext = $file.Extension.ToLowerInvariant()

    if (-not $extCounts.ContainsKey($ext)) { $extCounts[$ext] = 0 }
    $extCounts[$ext]++

    $readResult = Read-SourceFileAutoEncoding -LiteralPath $file.FullName
    $encName = $readResult.EncodingName
    if (-not $encCounts.ContainsKey($encName)) { $encCounts[$encName] = 0 }
    $encCounts[$encName]++

    # 共通基盤・定数・リソース・設定・MyBatis Mapperファイルのハイライト収集
    if (
        $ext -in @('.resx', '.config', '.properties', '.yml', '.yaml') -or
        $file.Name -ieq 'pom.xml' -or
        $file.Name -match '(?i)Mapper\.xml$' -or
        $relPath -match '(?i)(^|/)(Common|Shared|Infrastructure|Core|config|advice|exception)/' -or
        $file.Name -match '(?i)^(Base\w+|Db\w+|\w*Const\w*|\w*Helper\w*|\w*Converter\w*)\.cs$' -or
        $file.Name -match '(?i)^(Base\w+|\w*Advice|\w*Config|\w*Const\w*|\w*Helper\w*)\.java$'
    ) {
        $keyInfraFiles.Add(('{0} ({1})' -f $relPath, $encName))
    }

    $lines = $readResult.Lines
    $lineCount = $lines.Count
    $extractedLines = New-Object 'System.Collections.Generic.List[string]'

    switch ($ext) {
        '.cs' {
            $inXmlSummary = $false
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if ($trimmed -match '^///\s*<summary>(.*)</summary>') {
                    $summaryText = $Matches[1].Trim()
                    if (-not [string]::IsNullOrWhiteSpace($summaryText)) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content "/// $summaryText" -Limit $MaxLineLength))
                    }
                    continue
                }
                if ($trimmed -match '^///\s*<summary>') {
                    $inXmlSummary = $true
                    continue
                }
                if ($inXmlSummary) {
                    if ($trimmed -match '^///\s*</summary>') {
                        $inXmlSummary = $false
                        continue
                    }
                    if ($trimmed -match '^///\s*(.+)$') {
                        $summaryLine = $Matches[1].Trim()
                        if (-not [string]::IsNullOrWhiteSpace($summaryLine)) {
                            $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content "/// $summaryLine" -Limit $MaxLineLength))
                        }
                    }
                    continue
                }
                if ($trimmed.StartsWith('///')) {
                    continue
                }

                if ($trimmed.StartsWith('//')) {
                    if ($lineNo -le 25 -or $trimmed -match '(画面|機能|概要|注意|仕様|TODO|FIXME|HACK)') {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                    }
                    continue
                }

                if ($rxCsTypeDecl.IsMatch($line)) {
                    $combinedTypeLine = $trimmed
                    if ($combinedTypeLine -notmatch ':' -and ($i + 1) -lt $lineCount) {
                        $nextTrimmed = $lines[$i + 1].Trim()
                        if ($nextTrimmed.StartsWith(':')) {
                            $combinedTypeLine = "$combinedTypeLine $nextTrimmed"
                        }
                    }
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $combinedTypeLine -Limit $MaxLineLength))
                    continue
                }

                if ($rxCsCtorDecl.IsMatch($line)) {
                    $ctorStartLine = $lineNo
                    $ctorSig = $trimmed
                    $scanLimit = [Math]::Min($lineCount - 1, $i + 8)
                    while ($ctorSig -notmatch '\)' -and $i -lt $scanLimit) {
                        $i++
                        $ctorSig = "$ctorSig $($lines[$i].Trim())"
                    }
                    $extractedLines.Add((Format-IndexLine -LineNumber $ctorStartLine -Content $ctorSig -Limit $MaxLineLength))
                    continue
                }

                if (
                    $rxCsNamespace.IsMatch($line) -or
                    $rxCsDiField.IsMatch($line) -or
                    $rxCsAttributes.IsMatch($line) -or
                    $rxCsMemberDecl.IsMatch($line) -or
                    $rxCsEventMethod.IsMatch($line) -or
                    $rxCsWiringNew.IsMatch($line) -or
                    $rxCsDbAndEnc.IsMatch($line) -or
                    $rxCsMvcState.IsMatch($line) -or
                    $rxCsWpfFeatures.IsMatch($line)
                ) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.java' {
            $inJavadoc = $false
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                # Javadoc /** ... */ の要約行抽出
                if ($trimmed -match '^/\*\*\s*(.+?)\s*\*/$') {
                    $docText = ($Matches[1] -replace '^\*+\s*', '').Trim()
                    if (-not [string]::IsNullOrWhiteSpace($docText)) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content "/** $docText */" -Limit $MaxLineLength))
                    }
                    continue
                }
                if ($trimmed.StartsWith('/**')) {
                    $inJavadoc = $true
                    $firstDoc = ($trimmed.Substring(3) -replace '^\*+\s*', '').Trim()
                    if (-not [string]::IsNullOrWhiteSpace($firstDoc)) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content "/** $firstDoc" -Limit $MaxLineLength))
                    }
                    continue
                }
                if ($inJavadoc) {
                    if ($trimmed -match '\*/$') {
                        $inJavadoc = $false
                        continue
                    }
                    $docLine = ($trimmed -replace '^\*+\s*', '').Trim()
                    if (-not [string]::IsNullOrWhiteSpace($docLine) -and -not $docLine.StartsWith('@')) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content "* $docLine" -Limit $MaxLineLength))
                    }
                    continue
                }

                if ($trimmed.StartsWith('//')) {
                    if ($lineNo -le 25 -or $trimmed -match '(画面|機能|概要|注意|仕様|TODO|FIXME|HACK)') {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                    }
                    continue
                }

                if ($rxJavaType.IsMatch($line)) {
                    $combinedTypeLine = $trimmed
                    if ($combinedTypeLine -notmatch '\{' -and ($i + 1) -lt $lineCount) {
                        $nextTrimmed = $lines[$i + 1].Trim()
                        if ($nextTrimmed -match '^(?:extends|implements)\b') {
                            $combinedTypeLine = "$combinedTypeLine $nextTrimmed"
                        }
                    }
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $combinedTypeLine -Limit $MaxLineLength))
                    continue
                }

                if ($rxJavaMethod.IsMatch($line) -and $trimmed -notmatch '^(?:if|for|while|switch|catch|return|throw|new)\b') {
                    $methStartLine = $lineNo
                    $methSig = $trimmed
                    $scanLimit = [Math]::Min($lineCount - 1, $i + 6)
                    while ($methSig -notmatch '\)' -and $i -lt $scanLimit) {
                        $i++
                        $methSig = "$methSig $($lines[$i].Trim())"
                    }
                    $extractedLines.Add((Format-IndexLine -LineNumber $methStartLine -Content $methSig -Limit $MaxLineLength))
                    continue
                }

                if (
                    $rxJavaPackage.IsMatch($line) -or
                    $rxJavaDiField.IsMatch($line) -or
                    $rxJavaAnno.IsMatch($line) -or
                    $rxJavaWiring.IsMatch($line)
                ) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.cshtml' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if (($lineNo -le 10 -and $trimmed -match '^@\*.+\*@$') -or $rxCshtml.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.html' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if (($lineNo -le 15 -and $trimmed.StartsWith('<!--')) -or $rxThymeleaf.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.jsp' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if (($lineNo -le 15 -and ($trimmed.StartsWith('<%--') -or $trimmed.StartsWith('<!--'))) -or $rxJsp.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.js' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if ($trimmed.StartsWith('//')) {
                    if ($lineNo -le 15) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                    }
                    continue
                }

                if ($rxJs.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.xaml' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if (($lineNo -le 15 -and $trimmed.StartsWith('<!--')) -or $rxXaml.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.xml' {
            $isPom = $file.Name -ieq 'pom.xml'
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if ($lineNo -le 15 -and $trimmed.StartsWith('<!--')) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                    continue
                }
                if ($isPom) {
                    if ($rxPomXml.IsMatch($line)) {
                        $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                    }
                }
                elseif ($rxMyBatisXml.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }

        '.resx' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                if ($line -match '<data\s+name="([^"]+)"') {
                    $resKey = $Matches[1]
                    $chunkEnd = [Math]::Min($lineCount - 1, $i + 15)
                    $chunkBuilder = New-Object System.Text.StringBuilder
                    for ($j = $i; $j -le $chunkEnd; $j++) {
                        [void]$chunkBuilder.Append(' ').Append($lines[$j].Trim())
                        if ($lines[$j] -match '</data>') { break }
                    }
                    $chunkStr = $chunkBuilder.ToString()
                    $valPreview = ''
                    if ($chunkStr -match '<value>([\s\S]*?)</value>') {
                        $valPreview = ConvertFrom-BasicXmlEntities -Value $Matches[1].Trim()
                    }
                    $entrySummary = ('[ResxData] name="{0}" value="{1}"' -f $resKey, $valPreview)
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $entrySummary -Limit $MaxLineLength))
                }
            }
        }

        '.properties' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $trimmed = $lines[$i].Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith('#') -or $trimmed.StartsWith('!')) { continue }
                if ($trimmed -match '^([^=:\s]+)\s*[=:]\s*(.*)$') {
                    $propKey = $Matches[1]
                    $propVal = $Matches[2]
                    if ($propKey -match '(?i)(password|passwd|pwd|secret|apikey|api_key|token|accesskey|client-secret)') {
                        $propVal = '***MASKED***'
                    }
                    elseif ($propVal -match '(?i)(password|passwd|pwd|secret)=') {
                        $propVal = Protect-ConnectionStringValue -ConnectionString $propVal
                    }
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content ('{0}={1}' -f $propKey, $propVal) -Limit $MaxLineLength))
                }
            }
        }

        { $_ -in '.yml', '.yaml' } {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith('#')) { continue }

                $displayLine = $line.TrimEnd()
                if ($displayLine -match '^(\s*[\w\-\.]*(?:password|passwd|pwd|secret|apikey|api-key|token|access-key|client-secret)[\w\-\.]*\s*:\s*)(.+)$') {
                    $displayLine = $Matches[1] + '***MASKED***'
                }
                elseif ($displayLine -match '(?i)(password|passwd|pwd|secret)=') {
                    $displayLine = Protect-ConnectionStringValue -ConnectionString $displayLine
                }
                $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $displayLine -Limit $MaxLineLength))
            }
        }

        '.config' {
            $inAppSettings = $false
            $inConnStrings = $false
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith('<!--')) { continue }

                if ($trimmed -match '(?i)<appSettings\b') { $inAppSettings = $true }
                if ($trimmed -match '(?i)</appSettings>') { $inAppSettings = $false }
                if ($trimmed -match '(?i)<connectionStrings\b') { $inConnStrings = $true }
                if ($trimmed -match '(?i)</connectionStrings>') { $inConnStrings = $false }

                if (($inAppSettings -or $inConnStrings) -and $trimmed -match '(?i)^<add\b') {
                    $tagStartLine = $lineNo
                    $tagText = $trimmed
                    while ($tagText -notmatch '>' -and ($i + 1) -lt $lineCount) {
                        $i++
                        $tagText = "$tagText $($lines[$i].Trim())"
                    }

                    if ($inAppSettings -and $tagText -match '(?i)\bkey\s*=\s*"([^"]+)"') {
                        $appKey = $Matches[1]
                        $appVal = ''
                        if ($tagText -match '(?i)\bvalue\s*=\s*"([^"]*)"') {
                            $appVal = $Matches[1]
                        }
                        if ($appKey -match '(?i)(password|pwd|secret|apikey|api_key|token|accesskey|connection|connstr)') {
                            $appVal = '***MASKED***'
                        }
                        $extractedLines.Add((Format-IndexLine -LineNumber $tagStartLine -Content ('[appSettings] key="{0}" value="{1}"' -f $appKey, $appVal) -Limit $MaxLineLength))
                    }
                    elseif ($inConnStrings -and $tagText -match '(?i)\bname\s*=\s*"([^"]+)"') {
                        $connName = $Matches[1]
                        $rawConn = ''
                        if ($tagText -match '(?i)\bconnectionString\s*=\s*"([^"]*)"') {
                            $rawConn = $Matches[1]
                        }
                        $maskedConn = Protect-ConnectionStringValue -ConnectionString $rawConn
                        $extractedLines.Add((Format-IndexLine -LineNumber $tagStartLine -Content ('[connectionStrings] name="{0}" connectionString="{1}"' -f $connName, $maskedConn) -Limit $MaxLineLength))
                    }
                }
            }
        }

        '.sql' {
            for ($i = 0; $i -lt $lineCount; $i++) {
                $lineNo = $i + 1
                $line = $lines[$i]
                $trimmed = $line.Trim()
                if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

                if (($lineNo -le 20 -and $trimmed.StartsWith('--')) -or $rxSql.IsMatch($line)) {
                    $extractedLines.Add((Format-IndexLine -LineNumber $lineNo -Content $trimmed -Limit $MaxLineLength))
                }
            }
        }
    }

    [void]$bodyBuilder.AppendLine(('### [{0}] {1} (Encoding: {2}, Lines: {3})' -f $ext.TrimStart('.').ToUpperInvariant(), $relPath, $encName, $lineCount))

    $totalMatched = $extractedLines.Count
    if ($totalMatched -eq 0) {
        [void]$bodyBuilder.AppendLine('  (シグネチャ抽出該当なし)')
    }
    else {
        $takeCount = [Math]::Min($totalMatched, $MaxMatchesPerFile)
        for ($m = 0; $m -lt $takeCount; $m++) {
            [void]$bodyBuilder.AppendLine($extractedLines[$m])
        }
        if ($totalMatched -gt $MaxMatchesPerFile) {
            [void]$bodyBuilder.AppendLine(('  ... (他 {0} 件の抽出行を省略 - MaxMatchesPerFile={1})' -f ($totalMatched - $MaxMatchesPerFile), $MaxMatchesPerFile))
        }
    }
    [void]$bodyBuilder.AppendLine()
}

#endregion ファイル別インデックス抽出処理

#region サマリヘッダ組み立て＆BOMなしUTF-8書き出し

$scanTimestamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
$extSummaryParts = @()
foreach ($k in ($extCounts.Keys | Sort-Object)) {
    $extSummaryParts += ('{0}: {1}' -f $k, $extCounts[$k])
}
$extSummaryText = if ($extSummaryParts.Count -gt 0) { $extSummaryParts -join ', ' } else { '該当ファイルなし' }

$encSummaryParts = @()
foreach ($k in ($encCounts.Keys | Sort-Object)) {
    $encSummaryParts += ('{0}: {1}' -f $k, $encCounts[$k])
}
$encSummaryText = if ($encSummaryParts.Count -gt 0) { $encSummaryParts -join ', ' } else { 'なし' }

$headerBuilder = New-Object System.Text.StringBuilder(4096)
[void]$headerBuilder.AppendLine('# Source Structure Index (raw_index.txt)')
[void]$headerBuilder.AppendLine('# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md')
[void]$headerBuilder.AppendLine(('# Scan Date       : {0}' -f $scanTimestamp))
[void]$headerBuilder.AppendLine(('# Solution Root   : {0}' -f $resolvedSolutionRoot))
if (-not [string]::IsNullOrWhiteSpace($TargetSubFolder)) {
    [void]$headerBuilder.AppendLine(('# TargetSubFolder : {0}' -f $TargetSubFolder))
}
[void]$headerBuilder.AppendLine(('# Scanned Files   : {0} files (Excluded auto-gen/library files: {1})' -f $sortedFiles.Count, $excludedFileCount))
[void]$headerBuilder.AppendLine(('# By Extension    : {0}' -f $extSummaryText))
[void]$headerBuilder.AppendLine(('# By Encoding     : {0}' -f $encSummaryText))
[void]$headerBuilder.AppendLine('# Total Size      : __TOTAL_SIZE_PLACEHOLDER__')
[void]$headerBuilder.AppendLine()

if ($keyInfraFiles.Count -gt 0) {
    [void]$headerBuilder.AppendLine('## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)')
    foreach ($infraItem in $keyInfraFiles) {
        [void]$headerBuilder.AppendLine(('- {0}' -f $infraItem))
    }
    [void]$headerBuilder.AppendLine()
}

[void]$headerBuilder.AppendLine('## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)')
[void]$headerBuilder.AppendLine()

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$preliminaryContent = $headerBuilder.ToString() + $bodyBuilder.ToString()
$preliminaryBytes = $utf8NoBom.GetByteCount($preliminaryContent)
$estimatedKb = [Math]::Round($preliminaryBytes / 1KB, 1)
$finalContent = $preliminaryContent.Replace('__TOTAL_SIZE_PLACEHOLDER__', ('{0:N1} KB (UTF-8 without BOM)' -f $estimatedKb))
$exactBytes = $utf8NoBom.GetByteCount($finalContent)
$exactKb = [Math]::Round($exactBytes / 1KB, 1)
$finalContent = $preliminaryContent.Replace('__TOTAL_SIZE_PLACEHOLDER__', ('{0:N1} KB ({1:N0} bytes, UTF-8 without BOM)' -f $exactKb, $exactBytes))
[System.IO.File]::WriteAllText($OutputPath, $finalContent, $utf8NoBom)

$actualBytes = (Get-Item -LiteralPath $OutputPath).Length
$actualKb = [Math]::Round($actualBytes / 1KB, 1)

Write-Host ''
Write-Host '=== ソース構造インデックス抽出完了 ===' -ForegroundColor Cyan
Write-Host ('  走査ルート       : {0}' -f $scanRoot)
Write-Host ('  対象ファイル数   : {0} 件（除外ファイル: {1} 件）' -f $sortedFiles.Count, $excludedFileCount)
Write-Host ('  拡張子別内訳     : {0}' -f $extSummaryText)
Write-Host ('  文字コード内訳   : {0}' -f $encSummaryText)
Write-Host ('  出力ファイル     : {0} (UTF-8 BOMなし)' -f $OutputPath)
Write-Host ('  出力サイズ       : {0} KB ({1:N0} bytes)' -f $actualKb, $actualBytes)
Write-Host ''

if ($actualKb -gt 120) {
    Write-Warning (
        "出力ファイルサイズが 120 KB を超えています（現在: $actualKb KB）。`r`n" +
        "Web版 M365 Copilot Chat の内部RAG（チャンク分割）による読み飛ばしを防ぐため、100〜150KB以内への絞り込みを推奨します。`r`n" +
        "巨大モノリスの場合は -TargetSubFolder パラメータで対象プロジェクト単位に分割実行してください。`r`n" +
        "例: .\scripts\Extract-SourceIndex.ps1 -SolutionRoot `"$resolvedSolutionRoot`" -TargetSubFolder `"対象プロジェクト名`""
    )
}

#endregion サマリヘッダ組み立て＆BOMなしUTF-8書き出し

<#
.SYNOPSIS
    M365 Copilot（プロンプト1）から指名された複数のソースファイルを、文字化けのない「UTF-8（BOMなし）.txt」へ一括変換する読み取り専用スクリプト。

.DESCRIPTION
    Web版 Microsoft 365 Copilot Chat に Shift-JIS（CP932）の .cs / .cshtml / .xaml / .js / .resx / .config / .sql 等を
    そのまま添付すると、文字化けや拡張子制限、大容量時の内部RAGチャンク落ちが発生します。
    本スクリプトは元ソースを一切変更せず、文字コードを自動判別して「BOMなしUTF-8」の .txt ファイルに変換します。

    【主な特徴】
    1. 完全読み取り専用・外部モジュール不要・外部通信ゼロ（Windows標準 PowerShell 5.1 のみで動作）
    2. 柔軟なパス入力：配列・パイプラインに加え、Copilotの回答（番号・箇条書き・バッククォート・補足説明付きの複数行テキスト）を
       そのまま貼り付けてもファイルパスを自動抽出（クリップボード直接読込 -FromClipboard も対応）
    3. Fat Controller 対策として `Controllers/OrderController.cs:120-280` のような行範囲スライス指定にも対応
    4. 2つの出力モード：
       ・既定（結合モード）：デスクトップの `nominated_sources_utf8.txt` に `==== FILE: ... ====` 境界ヘッダ＆行番号（L1:〜）付きで1ファイル結合
       ・個別出力（-SplitFiles）：`01_ShipmentController.cs.txt` のように連番付きの個別 .txt ファイルとして出力
    5. Web.config / App.config / appsettings.json 含まれる接続文字列パスワード等の機密値を自動マスク
    6. トークン上限ガード：合計サイズが 100KB / 150KB（M365 Copilot 内部RAGチャンク落ち閾値）を超えた場合に警告表示

    【ExecutionPolicy 制限環境（VDI）でのコンソール直接貼り付け実行方法】
    `& {` に続けて本ファイル全文を貼り付け、`} -Paths $files`（または `} -FromClipboard`）で実行できます。

.PARAMETER Paths
    変換対象ファイルのパス（SolutionRoot からの相対パス、またはフルパス）。複数行文字列やパイプライン入力にも対応。
    末尾に `:開始行-終了行`（例: `OrderController.cs:100-250`）を付けると該当行範囲のみを抜粋します。

.PARAMETER UseClipboard
    クリップボードにコピーした Copilot の指名ファイル一覧テキストからパスを読み取って変換します（別名: -FromClipboard）。

.PARAMETER SolutionRoot
    相対パスの基準となるソリューションまたはプロジェクトのルートフォルダ（別名: -ProjectRoot、既定値：カレントディレクトリ）。

.PARAMETER OutputDirectory
    出力先フォルダ（既定値：デスクトップ）。

.PARAMETER BundleFileName
    結合モード時の出力ファイル名（既定値：nominated_sources_utf8.txt、別名: -BundledFileName）。

.PARAMETER OutputPath
    結合モード時の出力ファイルフルパスを直接指定する場合に使用します（指定時は OutputDirectory + BundledFileName より優先）。

.PARAMETER SplitFiles
    1ファイルに結合せず、`01_<元ファイル名>.txt` のように個別 .txt ファイルとして OutputDirectory に出力します。

.PARAMETER AddLineNumbers
    各行の先頭に `L{行番号}: ` を付与します（既定値：$true）。プロンプト2・3で正確な行番号を引用させるために推奨します。

.PARAMETER NoLineNumbers
    行番号プレフィックスを付与せず生のソース行を出力する場合に指定します。

.PARAMETER MaskSecrets
    .config / .json 等に含まれる接続文字列の Password / Secret 等の機密値を自動マスクします（既定値：$true）。

.EXAMPLE
    $files = @"
    1. `OrderFlow.Web/Controllers/ShipmentController.cs`（POST検証確認）
    2. `OrderFlow.Web/Models/ShipmentEntryViewModel.cs`
    3. `OrderFlow.Web/Views/Shipment/Entry.cshtml`
    "@
    .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -Paths $files

.EXAMPLE
    .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard -SplitFiles
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromPipeline = $true, ValueFromPipelineByPropertyName = $true)]
    [Alias('FullName', 'FilePath')]
    [string[]]$Paths,

    [Parameter()]
    [Alias('FromClipboard')]
    [switch]$UseClipboard,

    [Parameter()]
    [Alias('ProjectRoot')]
    [string]$SolutionRoot = (Get-Location).Path,

    [Parameter()]
    [string]$OutputDirectory = ([Environment]::GetFolderPath('Desktop')),

    [Parameter()]
    [Alias('BundledFileName')]
    [string]$BundleFileName = 'nominated_sources_utf8.txt',

    [Parameter()]
    [string]$OutputPath = '',

    [Parameter()]
    [switch]$SplitFiles,

    [Parameter()]
    [bool]$AddLineNumbers = $true,

    [Parameter()]
    [switch]$NoLineNumbers,

    [Parameter()]
    [bool]$MaskSecrets = $true
)

begin {
    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'
    if ($PSVersionTable.PSVersion.Major -lt 5) { throw "Windows PowerShell 5.1 以上が必要です。" }

    $collectedRawInputs = New-Object System.Collections.Generic.List[string]

    # ==========================================================================
    # 1. ヘルパー関数：文字コード自動判別読み込み
    # ==========================================================================
    function Read-SourceFileAutoEncoding {
        param(
            [Parameter(Mandatory = $true)]
            [string]$LiteralPath
        )

        $bytes = [System.IO.File]::ReadAllBytes($LiteralPath)
        if ($bytes.Length -eq 0) {
            return [PSCustomObject]@{
                Text         = ''
                EncodingName = 'UTF-8 (Empty)'
                IsBinary     = $false
            }
        }

        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            $text = [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-8 (BOM)'; IsBinary = $false }
        }
        if ($bytes.Length -ge 4 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE -and $bytes[2] -eq 0x00 -and $bytes[3] -eq 0x00) {
            $text = [System.Text.Encoding]::UTF32.GetString($bytes, 4, $bytes.Length - 4)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-32 LE'; IsBinary = $false }
        }
        if ($bytes.Length -ge 4 -and $bytes[0] -eq 0x00 -and $bytes[1] -eq 0x00 -and $bytes[2] -eq 0xFE -and $bytes[3] -eq 0xFF) {
            $utf32Be = New-Object System.Text.UTF32Encoding($true, $true)
            $text = $utf32Be.GetString($bytes, 4, $bytes.Length - 4)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-32 BE'; IsBinary = $false }
        }
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
            $text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-16 LE'; IsBinary = $false }
        }
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
            $text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-16 BE'; IsBinary = $false }
        }

        $checkLen = [Math]::Min($bytes.Length, 8192)
        for ($i = 0; $i -lt $checkLen; $i++) {
            if ($bytes[$i] -eq 0x00) {
                return [PSCustomObject]@{ Text = ''; EncodingName = 'Binary'; IsBinary = $true }
            }
        }

        $utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
        try {
            $text = $utf8Strict.GetString($bytes)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'UTF-8 (No BOM)'; IsBinary = $false }
        }
        catch [System.Text.DecoderFallbackException] {
            $cp932 = [System.Text.Encoding]::GetEncoding(932)
            $text = $cp932.GetString($bytes)
            return [PSCustomObject]@{ Text = $text; EncodingName = 'Shift-JIS (CP932)'; IsBinary = $false }
        }
    }

    # ==========================================================================
    # 2. ヘルパー関数：設定ファイル等の接続文字列・パスワード機密マスク
    # ==========================================================================
    function Protect-SensitiveSourceContent {
        param(
            [string]$Content,
            [string]$Extension,
            [string]$FileName
        )

        if ([string]::IsNullOrEmpty($Content)) {
            return $Content
        }

        $masked = $Content

        # すべてのファイル種別で、接続文字列形式の Password=... / Pwd=... / AccountKey=... 等を安全側でマスク
        $masked = [regex]::Replace(
            $masked,
            '(?i)\b(Password|Pwd|ClientSecret|SharedAccessKey|AccountKey)\s*=\s*[^;"''\r\n<>]+',
            '$1=***MASKED***'
        )

        # .config ファイルでは appSettings の機密キー値もマスク
        if ($Extension -eq '.config') {
            $masked = [regex]::Replace(
                $masked,
                '(?i)(<add\s+[^>]*\bkey\s*=\s*["''][^"'']*(?:Password|Pwd|Secret|Token|ApiKey|AccessKey|AccountKey|ConnectionString)[^"'']*["''][^>]*\bvalue\s*=\s*["''])[^"'']*(["''])',
                '${1}***MASKED***${2}'
            )
            $masked = [regex]::Replace(
                $masked,
                '(?i)(<add\s+[^>]*\bvalue\s*=\s*["''])[^"'']*(["''][^>]*\bkey\s*=\s*["''][^"'']*(?:Password|Pwd|Secret|Token|ApiKey|AccessKey|AccountKey|ConnectionString)[^"'']*["''])',
                '${1}***MASKED***${2}'
            )
        }
        # appsettings*.json では機密プロパティ値をマスク
        elseif ($Extension -eq '.json' -and $FileName -match '(?i)appsettings') {
            $masked = [regex]::Replace(
                $masked,
                '(?i)("(?:Password|Pwd|Secret|ClientSecret|ApiKey|Token|AccessKey|AccountKey)"\s*:\s*")[^"]*(")',
                '${1}***MASKED***${2}'
            )
        }
        # .properties ではパスワード・シークレット系キー値をマスク
        elseif ($Extension -eq '.properties') {
            $masked = [regex]::Replace(
                $masked,
                '(?im)^(\s*[^\r\n#=:]*(?:Password|Passwd|Pwd|Secret|ApiKey|Api_Key|Token|AccessKey|Client-Secret)[^\r\n#=:]*\s*[=:]\s*)[^\r\n]+',
                '${1}***MASKED***'
            )
        }
        # .yml / .yaml ではパスワード・シークレット系キー値をマスク
        elseif ($Extension -in '.yml', '.yaml') {
            $masked = [regex]::Replace(
                $masked,
                '(?im)^(\s*[\w\-\.]*(?:Password|Passwd|Pwd|Secret|ApiKey|Api-Key|Token|Access-Key|Client-Secret)[\w\-\.]*\s*:\s*)[^\r\n#]+',
                '${1}***MASKED***'
            )
        }

        return $masked
    }

    # ==========================================================================
    # 3. ヘルパー関数：Copilot回答テキストや複数行文字列からのパス＋行範囲パース
    # ==========================================================================
    function Expand-NominatedPathEntries {
        param(
            [string[]]$RawEntries
        )

        $parsedList = New-Object System.Collections.Generic.List[object]
        $seenKeys = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

        foreach ($rawItem in $RawEntries) {
            if ([string]::IsNullOrWhiteSpace($rawItem)) { continue }

            $subLines = $rawItem -split '\r?\n'
            foreach ($rawLine in $subLines) {
                $candidate = $rawLine.Trim()
                if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
                # コメント行や見出し行をスキップ
                if ($candidate -match '^(?:#+|//|/\*|--|※|【)') { continue }

                # 先頭の箇条書き・番号（"1. ", "- ", "* ", "・", "• ", "[1] " 等）を除去
                $candidate = $candidate -replace '^\s*(?:\[\d+\]|\d+[\.\):]|[-*+・•►▸])\s*', ''
                $candidate = $candidate.Trim()
                if ([string]::IsNullOrWhiteSpace($candidate)) { continue }

                # バッククォートで囲まれたパスが明示されている場合は最優先で抽出
                if ($candidate -match '`([^`]+\.[A-Za-z0-9]{1,10}(?::\d+-\d+)?)`') {
                    $candidate = $Matches[1].Trim()
                }
                else {
                    # Markdown太字や引用符を除去し、末尾の日本語補足（「（確認観点）」「 - 理由」「：説明」等）を切り離す
                    $candidate = $candidate -replace '^\*\*|\*\*$', ''
                    $candidate = $candidate.Trim('"', "'", ' ')
                    $candidate = $candidate -replace '\s*(?:（[^）]*）|\([^\)]*確認[^\)]*\)|[:：]\s+\S.*|\s+[-—―]\s+\S.*)$', ''
                    $candidate = $candidate.Trim('`', '*', '"', "'", ' ', '	')
                }

                if ([string]::IsNullOrWhiteSpace($candidate)) { continue }

                # 末尾の `:開始行-終了行` または `(L100-L200)` 形式のスライス指定を検出
                $startLine = 0
                $endLine = 0
                if ($candidate -match '^(.+?):(\d+)-(\d+)$') {
                    $candidate = $Matches[1].Trim()
                    $startLine = [int]$Matches[2]
                    $endLine   = [int]$Matches[3]
                }
                elseif ($candidate -match '^(.+?)\s*\(\s*L?(\d+)\s*[-~〜]\s*L?(\d+)\s*\)$') {
                    $candidate = $Matches[1].Trim()
                    $startLine = [int]$Matches[2]
                    $endLine   = [int]$Matches[3]
                }

                # 拡張子を持たない純粋な説明文行はスキップ
                if ($candidate -notmatch '\.[A-Za-z0-9]{1,10}$') {
                    continue
                }

                if ($startLine -gt 0 -and $endLine -gt 0 -and $endLine -lt $startLine) {
                    $tmp = $startLine
                    $startLine = $endLine
                    $endLine = $tmp
                }

                $dedupKey = ('{0}|{1}|{2}' -f ($candidate -replace '/', '\'), $startLine, $endLine)
                if ($seenKeys.Add($dedupKey)) {
                    $parsedList.Add([PSCustomObject]@{
                        RawPath   = $candidate
                        StartLine = $startLine
                        EndLine   = $endLine
                    })
                }
            }
        }

        return $parsedList
    }
}

process {
    if ($null -ne $Paths) {
        foreach ($p in $Paths) {
            if (-not [string]::IsNullOrWhiteSpace($p)) {
                $collectedRawInputs.Add($p)
            }
        }
    }
}

end {
    if ($NoLineNumbers) {
        $AddLineNumbers = $false
    }

    if ($UseClipboard -and $collectedRawInputs.Count -eq 0) {
        $clipText = Get-Clipboard -Raw
        if (-not [string]::IsNullOrWhiteSpace($clipText)) {
            $collectedRawInputs.Add($clipText)
        }
    }

    if ($collectedRawInputs.Count -eq 0) {
        throw '変換対象パスが指定されていません。-Paths にファイルパス（またはCopilotの指名リスト文字列）を渡すか、-UseClipboard を指定してください。'
    }

    $resolvedRoot = (Resolve-Path -LiteralPath $SolutionRoot).Path.TrimEnd('\', '/')
    $entries = @(Expand-NominatedPathEntries -RawEntries $collectedRawInputs.ToArray())
    if ($entries.Count -eq 0) {
        throw '入力テキストから有効なファイルパスを抽出できませんでした。拡張子付きのファイルパスが含まれているか確認してください。'
    }

    # フォールバック検索用のファイル一覧キャッシュ（サブフォルダ省略時に遅延構築）
    $repoFileCache = $null

    $resolvedItems = New-Object System.Collections.Generic.List[object]
    $missingPaths  = New-Object System.Collections.Generic.List[string]

    foreach ($entry in $entries) {
        $normRel = ($entry.RawPath -replace '/', '\').TrimStart('\')
        $targetFull = $null

        # 1) フルパス指定の確認
        if ([System.IO.Path]::IsPathRooted($entry.RawPath) -and (Test-Path -LiteralPath $entry.RawPath -PathType Leaf)) {
            $targetFull = (Resolve-Path -LiteralPath $entry.RawPath).Path
        }
        else {
            # 2) SolutionRoot からの相対パス確認
            $candidateFull = Join-Path $resolvedRoot $normRel
            if (Test-Path -LiteralPath $candidateFull -PathType Leaf) {
                $targetFull = (Resolve-Path -LiteralPath $candidateFull).Path
            }
            else {
                # 3) Copilot が先頭プロジェクトフォルダ名を省略した場合の部分一致フォールバック検索
                if ($null -eq $repoFileCache) {
                    $excludedSegs = @('bin', 'obj', 'packages', '.git', '.vs', '.vscode', 'node_modules', 'TestResults', '_tmp', 'target', 'build', '.gradle', '.mvn', '.idea', '.settings', 'out')
                    $repoFileCache = @(
                        Get-ChildItem -LiteralPath $resolvedRoot -Recurse -File | Where-Object {
                            $relSegs = $_.FullName.Substring($resolvedRoot.Length).TrimStart('\', '/') -split '[\\/]'
                            $skip = $false
                            for ($s = 0; $s -lt ($relSegs.Count - 1); $s++) {
                                if ($excludedSegs -contains $relSegs[$s]) { $skip = $true; break }
                            }
                            -not $skip
                        }
                    )
                }

                $suffixPattern = '\' + $normRel
                $matchesFound = @(
                    $repoFileCache | Where-Object {
                        $_.FullName.EndsWith($suffixPattern, [System.StringComparison]::OrdinalIgnoreCase) -or
                        [string]::Equals($_.Name, $normRel, [System.StringComparison]::OrdinalIgnoreCase)
                    }
                )

                if ($matchesFound.Count -eq 1) {
                    $targetFull = $matchesFound[0].FullName
                    Write-Host ('[補完解決] "{0}" -> "{1}"' -f $entry.RawPath, $targetFull.Substring($resolvedRoot.Length).TrimStart('\', '/')) -ForegroundColor DarkCyan
                }
                elseif ($matchesFound.Count -gt 1) {
                    $candidatesMsg = ($matchesFound | ForEach-Object { $_.FullName.Substring($resolvedRoot.Length).TrimStart('\', '/') }) -join ', '
                    Write-Warning ('パス "{0}" に一致するファイルが複数存在するためスキップしました（フル相対パスで指定してください）: {1}' -f $entry.RawPath, $candidatesMsg)
                    $missingPaths.Add(('{0} (複数候補あり: {1})' -f $entry.RawPath, $candidatesMsg))
                    continue
                }
            }
        }

        if ($null -eq $targetFull) {
            Write-Warning ('指名されたファイルが見つかりません（AIのパス推測誤りの可能性あり）: {0}' -f $entry.RawPath)
            $missingPaths.Add($entry.RawPath)
            continue
        }

        $displayRel = if ($targetFull.StartsWith($resolvedRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            $targetFull.Substring($resolvedRoot.Length).TrimStart('\', '/') -replace '\\', '/'
        }
        else {
            $targetFull -replace '\\', '/'
        }

        $resolvedItems.Add([PSCustomObject]@{
            FullPath    = $targetFull
            DisplayPath = $displayRel
            FileName    = [System.IO.Path]::GetFileName($targetFull)
            Extension   = [System.IO.Path]::GetExtension($targetFull).ToLowerInvariant()
            StartLine   = $entry.StartLine
            EndLine     = $entry.EndLine
        })
    }

    if ($resolvedItems.Count -eq 0) {
        throw '有効な変換対象ファイルが1件も見つかりませんでした。-SolutionRoot とファイルパスを確認してください。'
    }

    if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
        New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $fileReports = New-Object System.Collections.Generic.List[object]
    $bundledBlocks = New-Object System.Collections.Generic.List[string]
    $totalBytesOut = 0
    $fileIndex = 0

    foreach ($item in $resolvedItems) {
        $fileIndex++
        $readRes = Read-SourceFileAutoEncoding -LiteralPath $item.FullPath
        if ($readRes.IsBinary) {
            Write-Warning ('バイナリファイルのためスキップしました: {0}' -f $item.DisplayPath)
            continue
        }

        $contentToUse = $readRes.Text
        $wasSecretMasked = $false
        if ($MaskSecrets) {
            $maskedCandidate = Protect-SensitiveSourceContent -Content $contentToUse -Extension $item.Extension -FileName $item.FileName
            if ($maskedCandidate -cne $contentToUse) { $wasSecretMasked = $true }
            $contentToUse = $maskedCandidate
        }

        $allLines = $contentToUse -split '\r?\n'
        $totalLineCount = $allLines.Count
        $sliceStart = 1
        $sliceEnd = $totalLineCount
        $isSliced = $false

        if ($item.StartLine -gt 0 -and $item.EndLine -gt 0) {
            $sliceStart = [Math]::Max(1, [Math]::Min($item.StartLine, $totalLineCount))
            $sliceEnd   = [Math]::Max($sliceStart, [Math]::Min($item.EndLine, $totalLineCount))
            $isSliced   = $true
        }

        $emittedLineCount = ($sliceEnd - $sliceStart) + 1
        $headerLine = if ($isSliced) {
            '==== FILE: {0} [L{1}-L{2}] (Encoding: {3}, Lines: {4}/{5}) ====' -f $item.DisplayPath, $sliceStart, $sliceEnd, $readRes.EncodingName, $emittedLineCount, $totalLineCount
        }
        else {
            '==== FILE: {0} (Encoding: {1}, Lines: {2}{3}) ====' -f $item.DisplayPath, $readRes.EncodingName, $totalLineCount, $(if ($wasSecretMasked) { ', Secrets: Masked' } else { '' })
        }
        $footerLine = '==== END FILE: {0} ====' -f $item.DisplayPath

        $sbBlock = New-Object System.Text.StringBuilder
        [void]$sbBlock.AppendLine($headerLine)
        for ($ln = $sliceStart; $ln -le $sliceEnd; $ln++) {
            $srcLine = $allLines[$ln - 1]
            if ($AddLineNumbers) {
                [void]$sbBlock.AppendLine(('L{0}: {1}' -f $ln, $srcLine))
            }
            else {
                [void]$sbBlock.AppendLine($srcLine)
            }
        }
        [void]$sbBlock.AppendLine($footerLine)
        $blockText = $sbBlock.ToString()
        $blockBytes = $utf8NoBom.GetByteCount($blockText)
        $blockKB = [Math]::Round($blockBytes / 1KB, 1)

        $splitOutFile = ''
        if ($SplitFiles) {
            $safeBaseName = $item.FileName -replace '[\\/:*?"<>|]', '_'
            $splitFileName = '{0:D2}_{1}.txt' -f $fileIndex, $safeBaseName
            $splitOutFile = Join-Path $OutputDirectory $splitFileName
            [System.IO.File]::WriteAllText($splitOutFile, $blockText, $utf8NoBom)
            $actualFileBytes = (Get-Item -LiteralPath $splitOutFile).Length
            $totalBytesOut += $actualFileBytes
            $blockKB = [Math]::Round($actualFileBytes / 1KB, 1)
        }
        else {
            $bundledBlocks.Add($blockText.TrimEnd())
        }

        $rangeLabel = if ($isSliced) { ('L{0}-L{1} ({2})' -f $sliceStart, $sliceEnd, $emittedLineCount) } else { [string]$totalLineCount }
        $fileReports.Add([PSCustomObject]@{
            No          = $fileIndex
            RelativePath = $item.DisplayPath
            Encoding    = $readRes.EncodingName
            Lines       = $rangeLabel
            SizeKB      = $blockKB
            OutputFile  = $splitOutFile
        })
    }

    if (-not $SplitFiles) {
        $targetBundlePath = if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
            [System.IO.Path]::GetFullPath($OutputPath)
        }
        else {
            [System.IO.Path]::GetFullPath((Join-Path $OutputDirectory $BundleFileName))
        }

        $bundleDir = Split-Path -Parent $targetBundlePath
        if (-not [string]::IsNullOrWhiteSpace($bundleDir) -and -not (Test-Path -LiteralPath $bundleDir -PathType Container)) {
            New-Item -ItemType Directory -Path $bundleDir -Force | Out-Null
        }

        $sbBundle = New-Object System.Text.StringBuilder
        [void]$sbBundle.AppendLine('# NOMINATED SOURCE FILES FOR M365 COPILOT (UTF-8 No BOM)')
        [void]$sbBundle.AppendLine(('# Generated At  : {0}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')))
        [void]$sbBundle.AppendLine(('# Solution Root : {0}' -f $resolvedRoot))
        [void]$sbBundle.AppendLine(('# File Count    : {0}' -f $fileReports.Count))
        [void]$sbBundle.AppendLine(('# Line Numbers  : {0}' -f $(if ($AddLineNumbers) { 'Enabled (L{n}: prefix)' } else { 'Disabled' })))
        [void]$sbBundle.AppendLine('# Included Files:')
        foreach ($rep in $fileReports) {
            [void]$sbBundle.AppendLine(('#   [{0:D2}] {1} (Encoding: {2}, Lines: {3}, ~{4:N1} KB)' -f $rep.No, $rep.RelativePath, $rep.Encoding, $rep.Lines, $rep.SizeKB))
        }
        if ($missingPaths.Count -gt 0) {
            [void]$sbBundle.AppendLine('# Missing / Unresolved Paths (Verify for AI Hallucination or Path Typo):')
            foreach ($mp in $missingPaths) {
                [void]$sbBundle.AppendLine(('#   [MISSING] {0}' -f $mp))
            }
        }
        [void]$sbBundle.AppendLine('')
        [void]$sbBundle.Append(($bundledBlocks -join "`r`n`r`n"))
        [void]$sbBundle.AppendLine('')

        [System.IO.File]::WriteAllText($targetBundlePath, $sbBundle.ToString(), $utf8NoBom)
        $totalBytesOut = (Get-Item -LiteralPath $targetBundlePath).Length
    }

    $totalKB = [Math]::Round($totalBytesOut / 1KB, 1)

    Write-Host ''
    Write-Host '=== 変換ファイル内訳 (UTF-8 BOMなし) ===' -ForegroundColor Cyan
    foreach ($rep in $fileReports) {
        Write-Host ('  [{0:D2}] {1} | 元コード: {2} | 行数: {3} | {4:N1} KB' -f $rep.No, $rep.RelativePath, $rep.Encoding, $rep.Lines, $rep.SizeKB)
    }
    Write-Host '----------------------------------------'
    if ($SplitFiles) {
        Write-Host ('[完了] 個別ファイル出力先: {0} ({1} ファイル)' -f $OutputDirectory, $fileReports.Count) -ForegroundColor Green
    }
    else {
        Write-Host ('[完了] 結合ファイル出力先: {0}' -f $targetBundlePath) -ForegroundColor Green
    }
    Write-Host ('       合計出力サイズ    : {0:N1} KB ({1:N0} bytes)' -f $totalKB, $totalBytesOut)

    if ($missingPaths.Count -gt 0) {
        Write-Warning ('未解決のファイルパスが {0} 件ありました: {1}' -f $missingPaths.Count, ($missingPaths -join ', '))
    }

    # M365 Copilot 内部RAGチャンク落ち防止トークンガード（100KB 注意 / 150KB 危険警告）
    if ($totalKB -gt 150) {
        $ragCriticalMsg = (
            "合計出力サイズが {0:N1} KB となり、M365 Copilot の内部RAGチャンク落ち危険閾値（150 KB）を超過しています！`r`n" +
            "このまま投入するとファイル中盤の条件分岐（Lost in the Middle）が読み飛ばされる可能性が高いです。`r`n" +
            "【対処法】1回の投入を優先度の高い 5〜8 ファイルに絞るか、Fat Controller 等は `"Controller.cs:100-280`" のように行範囲スライスで抜粋してください。"
        ) -f $totalKB
        Write-Warning $ragCriticalMsg
    }
    elseif ($totalKB -gt 100) {
        $ragCautionMsg = (
            "合計出力サイズが {0:N1} KB で、注意目安（100 KB）を超えています（上限目安 150 KB 以内）。`r`n" +
            "同時に添付する設計書抜粋やテスト仕様書TSVとの合算が 150 KB を超えないよう注意してください。"
        ) -f $totalKB
        Write-Warning $ragCautionMsg
    }
}

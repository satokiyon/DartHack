# 上流リポジトリと c_core/nethack_jp・c_core/nethack_en の差分を 3 層フィルタリングで自動監査し、
# 過去マージに起因する未反映・欠落・残骸ファイルを抽出するスクリプト
param (
    [ValidateSet("All", "JP", "EN")]
    [string]$Core = "All",

    [ValidateSet(1, 2)]
    [int]$MaxTier = 2,

    [string]$ReportPath = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$DartHackPattern = "DartHack|FLUTTER|WINFLUTTER|ANDROID|AND_GUI|flutter_|set_flutter|SND_|seffect|sound|ambience|bg_music|nh_sound|USER_SOUNDS|play_|jp_|NETHACK_JP|g_language_is_jp|utf8_truncate|normalize_fullwidth|dumplog|auto_save|autosave|perm_invent|perminv|itemactions|VFX|vfx|tile"

function Get-FileTier {
    param([string]$RelPath)
    $parts = $RelPath -split "/"
    if ($parts.Count -eq 1) { return 2 }
    $top = $parts[0]
    if ($top -in @("src", "include", "dat", "util", "nhlua")) { return 1 }
    if ($top -eq "sys" -and $parts.Count -ge 2 -and $parts[1] -eq "share") { return 1 }
    if ($top -in @("win", "doc", "Guidebook", "sound")) { return 2 }
    if ($top -eq "sys") { return 2 }
    return 3
}

function Get-DirBucket {
    param([string]$RelPath)
    $parts = $RelPath -split "/"
    if ($parts.Count -eq 1) { return "(root)" }
    if ($parts[0] -eq "sys" -and $parts.Count -ge 2) { return "sys/$($parts[1])" }
    return $parts[0]
}

function Get-LocallyEditedFileSet {
    param([string]$Prefix)
    # first-parent の非マージコミットのみを辿り、初期再編・サブツリー移行コミットを除外して
    # DartHack 側で直接編集されたファイル集合を高速に構築する
    $set = New-Object "System.Collections.Generic.HashSet[string]"
    $raw = @(git log --first-parent --no-merges --pretty="format:COMMIT:%s" --name-only -- "$Prefix")
    $skipCommit = $false
    foreach ($line in $raw) {
        if ($line -match "^COMMIT:(.*)$") {
            $subj = $Matches[1]
            # 初期インポート・サブツリー移行コミットは「独自編集」から除外
            $skipCommit = ($subj -match "C-core 構造の再編|Git Subtree 管理へ移行|Squashed 'c_core/")
            continue
        }
        if ($skipCommit -or [string]::IsNullOrWhiteSpace($line)) { continue }
        $norm = $line.Trim()
        if ($norm.StartsWith("$Prefix/")) {
            [void]$set.Add($norm.Substring($Prefix.Length + 1))
        }
    }
    return $set
}

function Audit-CoreTarget {
    param(
        [string]$Label,
        [string]$UpstreamRef,
        [string]$Prefix,
        [int]$MaxTierLevel
    )

    Write-Host "========================================================" -ForegroundColor Cyan
    Write-Host " 監査対象: $Label ($UpstreamRef vs HEAD:$Prefix)" -ForegroundColor Cyan
    Write-Host "========================================================" -ForegroundColor Cyan

    $editedSet = Get-LocallyEditedFileSet -Prefix $Prefix
    $nameStatusLines = @(git diff --name-status "$UpstreamRef" "HEAD:$Prefix")

    $tier1Confirmed = New-Object System.Collections.Generic.List[object]
    $tier1Suspicious = New-Object System.Collections.Generic.List[object]
    $tier1DartHackOnly = 0
    $tier2Confirmed = New-Object System.Collections.Generic.List[object]
    $tier2Suspicious = New-Object System.Collections.Generic.List[object]
    $tier2DartHackOnly = 0
    $tier3Items = New-Object System.Collections.Generic.List[object]

    foreach ($line in $nameStatusLines) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $cols = $line -split "`t"
        if ($cols.Count -lt 2) { continue }
        $status = $cols[0].Trim()
        $relPath = $cols[1].Trim()
        # Rename (Rxxx) は 3 列目が新パス
        if ($status.StartsWith("R") -and $cols.Count -ge 3) {
            $relPath = $cols[2].Trim()
        }

        $tier = Get-FileTier -RelPath $relPath
        if ($tier -eq 3 -or $tier -gt $MaxTierLevel) {
            $tier3Items.Add([PSCustomObject]@{
                Bucket = Get-DirBucket -RelPath $relPath
                Status = $status
                Path   = $relPath
            })
            continue
        }

        $isLocallyEdited = $editedSet.Contains($relPath)

        # D: 上流に存在するがローカルに欠落 / A: 上流に無くローカルのみ存在
        if ($status -eq "D" -or $status -eq "A") {
            $entry = [PSCustomObject]@{
                Status = $status
                Path   = $relPath
                Edited = $isLocallyEdited
                Reason = if ($status -eq "D") { "上流に存在するがローカル欠落" } elseif (-not $isLocallyEdited) { "上流で廃止済みの残骸候補（独自編集なし）" } else { "DartHack 独自追加ファイル" }
            }
            if ($status -eq "A" -and $isLocallyEdited) {
                if ($tier -eq 1) { $tier1DartHackOnly++ } else { $tier2DartHackOnly++ }
            } else {
                if ($tier -eq 1) { $tier1Confirmed.Add($entry) } else { $tier2Confirmed.Add($entry) }
            }
            continue
        }

        # M: 両方に存在し差分あり
        if (-not $isLocallyEdited) {
            $entry = [PSCustomObject]@{
                Status = "M"
                Path   = $relPath
                Edited = $false
                Reason = "独自編集履歴なし（過去マージ漏れ／旧版残留確定）"
            }
            if ($tier -eq 1) { $tier1Confirmed.Add($entry) } else { $tier2Confirmed.Add($entry) }
            continue
        }

        # 独自編集履歴あり → 第 3 層: ハンク単位のノイズ除去
        $diffLines = @(git diff "${UpstreamRef}:${relPath}" "HEAD:${Prefix}/${relPath}")
        $diffText = $diffLines -join "`n"
        $hunks = $diffText -split "(?m)^(?=@@ )"
        $totalHunks = 0
        $suspHunks = 0
        $samples = @()

        foreach ($h in $hunks) {
            if (-not $h.StartsWith("@@ ")) { continue }
            $totalHunks++
            $changedLines = @($h -split "`n" | Where-Object { $_ -match "^[+-]" -and $_ -notmatch "^[+-]{3}" })
            $minusLines = @($changedLines | Where-Object { $_ -match "^-" })
            if ($minusLines.Count -eq 0) { continue }
            $changedStr = $changedLines -join "`n"
            if ($changedStr -notmatch $DartHackPattern) {
                $suspHunks++
                $firstMinus = ($minusLines | Where-Object { $_.Trim() -ne "-" } | Select-Object -First 1)
                if ($firstMinus) {
                    $trimmed = $firstMinus.Trim()
                    if ($trimmed.Length -gt 90) { $trimmed = $trimmed.Substring(0, 90) + "..." }
                    $samples += $trimmed
                }
            }
        }

        if ($suspHunks -gt 0) {
            $entry = [PSCustomObject]@{
                Path       = $relPath
                Suspicious = $suspHunks
                Total      = $totalHunks
                Sample     = ($samples | Select-Object -First 1)
            }
            if ($tier -eq 1) { $tier1Suspicious.Add($entry) } else { $tier2Suspicious.Add($entry) }
        } else {
            if ($tier -eq 1) { $tier1DartHackOnly++ } else { $tier2DartHackOnly++ }
        }
    }

    Write-Host ("  [Tier 1] 確定マージ漏れ/欠落/残骸: {0} 件 | 要レビュー(独自編集あり): {1} 件 | DartHack固有のみ: {2} 件" -f $tier1Confirmed.Count, $tier1Suspicious.Count, $tier1DartHackOnly) -ForegroundColor Yellow
    Write-Host ("  [Tier 2] 確定マージ漏れ/欠落/残骸: {0} 件 | 要レビュー(独自編集あり): {1} 件 | DartHack固有のみ: {2} 件" -f $tier2Confirmed.Count, $tier2Suspicious.Count, $tier2DartHackOnly) -ForegroundColor Gray
    Write-Host ("  [Tier 3] 残骸・対象外ファイル合計: {0} 件" -f $tier3Items.Count) -ForegroundColor DarkGray

    return [PSCustomObject]@{
        Label             = $Label
        UpstreamRef       = $UpstreamRef
        Prefix            = $Prefix
        Tier1Confirmed    = $tier1Confirmed
        Tier1Suspicious   = $tier1Suspicious
        Tier1DartHackOnly = $tier1DartHackOnly
        Tier2Confirmed    = $tier2Confirmed
        Tier2Suspicious   = $tier2Suspicious
        Tier2DartHackOnly = $tier2DartHackOnly
        Tier3Items        = $tier3Items
    }
}

$targets = @()
if ($Core -in @("All", "JP")) {
    $targets += @{ Label = "c_core/nethack_jp"; UpstreamRef = "nethack-jp/main"; Prefix = "c_core/nethack_jp" }
}
if ($Core -in @("All", "EN")) {
    $targets += @{ Label = "c_core/nethack_en"; UpstreamRef = "nethack-en/NetHack-5.0"; Prefix = "c_core/nethack_en" }
}

$results = @()
foreach ($t in $targets) {
    $results += Audit-CoreTarget -Label $t.Label -UpstreamRef $t.UpstreamRef -Prefix $t.Prefix -MaxTierLevel $MaxTier
}

if (-not [string]::IsNullOrWhiteSpace($ReportPath)) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("# 上流マージ漏れ自動監査レポート")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("- 生成日時: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("- 監査対象: ``$Core`` / 最大詳細 Tier: ``Tier $MaxTier``")
    [void]$sb.AppendLine("")

    foreach ($r in $results) {
        [void]$sb.AppendLine("---")
        [void]$sb.AppendLine("")
        [void]$sb.AppendLine("## $($r.Label) (``$($r.UpstreamRef)`` vs ``HEAD:$($r.Prefix)``)")
        [void]$sb.AppendLine("")
        [void]$sb.AppendLine("| 区分 | 確定漏れ/欠落/残骸 | 要レビュー (独自編集混在) | DartHack 固有のみ |")
        [void]$sb.AppendLine("| :--- | ---: | ---: | ---: |")
        [void]$sb.AppendLine("| **Tier 1** (src/include/dat/util/sys/share/nhlua) | $($r.Tier1Confirmed.Count) | $($r.Tier1Suspicious.Count) | $($r.Tier1DartHackOnly) |")
        [void]$sb.AppendLine("| **Tier 2** (win/sys/*/doc/root) | $($r.Tier2Confirmed.Count) | $($r.Tier2Suspicious.Count) | $($r.Tier2DartHackOnly) |")
        [void]$sb.AppendLine("| **Tier 3** (残骸・開発補助) | $($r.Tier3Items.Count) (集計のみ) | - | - |")
        [void]$sb.AppendLine("")

        [void]$sb.AppendLine("### Tier 1: 確定マージ漏れ・欠落・残骸（独自編集履歴なし）")
        if ($r.Tier1Confirmed.Count -eq 0) {
            [void]$sb.AppendLine("- なし")
        } else {
            [void]$sb.AppendLine("| 状態 | パス | 判定理由 |")
            [void]$sb.AppendLine("| :--- | :--- | :--- |")
            foreach ($item in $r.Tier1Confirmed) {
                [void]$sb.AppendLine("| ``$($item.Status)`` | ``$($item.Path)`` | $($item.Reason) |")
            }
        }
        [void]$sb.AppendLine("")

        [void]$sb.AppendLine("### Tier 1: 要レビュー（独自編集あり・上流 ``-`` 行を含む疑わしいハンク）")
        if ($r.Tier1Suspicious.Count -eq 0) {
            [void]$sb.AppendLine("- なし")
        } else {
            [void]$sb.AppendLine("| パス | 疑わしいハンク | 代表的な上流 ``-`` 行 |")
            [void]$sb.AppendLine("| :--- | :---: | :--- |")
            foreach ($item in $r.Tier1Suspicious) {
                $samp = if ($item.Sample) { $item.Sample.Replace("|", "\|").Replace("``", "'") } else { "(空行/空白差分)" }
                [void]$sb.AppendLine("| ``$($item.Path)`` | $($item.Suspicious)/$($item.Total) | ``$samp`` |")
            }
        }
        [void]$sb.AppendLine("")

        if ($MaxTier -ge 2) {
            [void]$sb.AppendLine("### Tier 2: 確定マージ漏れ・欠落・残骸（独自編集履歴なし）")
            if ($r.Tier2Confirmed.Count -eq 0) {
                [void]$sb.AppendLine("- なし")
            } else {
                [void]$sb.AppendLine("| 状態 | パス | 判定理由 |")
                [void]$sb.AppendLine("| :--- | :--- | :--- |")
                foreach ($item in $r.Tier2Confirmed) {
                    [void]$sb.AppendLine("| ``$($item.Status)`` | ``$($item.Path)`` | $($item.Reason) |")
                }
            }
            [void]$sb.AppendLine("")

            [void]$sb.AppendLine("### Tier 2: 要レビュー（独自編集あり・上流 ``-`` 行を含む疑わしいハンク）")
            if ($r.Tier2Suspicious.Count -eq 0) {
                [void]$sb.AppendLine("- なし")
            } else {
                [void]$sb.AppendLine("| パス | 疑わしいハンク | 代表的な上流 ``-`` 行 |")
                [void]$sb.AppendLine("| :--- | :---: | :--- |")
                foreach ($item in $r.Tier2Suspicious) {
                    $samp = if ($item.Sample) { $item.Sample.Replace("|", "\|").Replace("``", "'") } else { "(空行/空白差分)" }
                    [void]$sb.AppendLine("| ``$($item.Path)`` | $($item.Suspicious)/$($item.Total) | ``$samp`` |")
                }
            }
            [void]$sb.AppendLine("")
        }

        [void]$sb.AppendLine("### Tier 3: 残骸・対象外ディレクトリ別サマリ")
        if ($r.Tier3Items.Count -eq 0) {
            [void]$sb.AppendLine("- なし")
        } else {
            [void]$sb.AppendLine("| ディレクトリ | ファイル数 | 内訳 (Status) |")
            [void]$sb.AppendLine("| :--- | ---: | :--- |")
            $groups = @($r.Tier3Items | Group-Object Bucket | Sort-Object Count -Descending)
            foreach ($g in $groups) {
                $byStatus = @($g.Group | Group-Object Status | ForEach-Object { "$($_.Name):$($_.Count)" }) -join ", "
                [void]$sb.AppendLine("| ``$($g.Name)`` | $($g.Count) | $byStatus |")
            }
        }
        [void]$sb.AppendLine("")
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($ReportPath, $sb.ToString(), $utf8NoBom)
    Write-Host "===> Markdown レポートを出力しました: $ReportPath" -ForegroundColor Green
}
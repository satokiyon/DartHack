# NetHack 本家リポジトリから c_core/nethack_en へ Git Subtree で更新を取り込むスクリプト
param (
    [string]$Branch = "NetHack-5.0",
    [switch]$VerifyOnly
)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ErrorActionPreference = "Stop"

$preMergeHead = ""
$postMergeHead = ""
$shouldVerify = $false

if ($VerifyOnly) {
    Write-Host "===> -VerifyOnly モード: c_core/nethack_en の整合性・再発防止チェックのみを実行します..." -ForegroundColor Cyan
    $postMergeHead = (git rev-parse HEAD).Trim()
    $parentCheck = git rev-parse --verify --quiet "HEAD^1" 2>$null
    if ($LASTEXITCODE -eq 0 -and $parentCheck) {
        $preMergeHead = $parentCheck.Trim()
    }
    $shouldVerify = $true
} else {
    Write-Host "===> NetHack 本家 のリモートリポジトリを確認中..." -ForegroundColor Cyan
    $remotes = git remote
    if ($remotes -notcontains "nethack-en") {
        Write-Host "リモート 'nethack-en' を追加します: https://github.com/NetHack/NetHack.git" -ForegroundColor Yellow
        git remote add nethack-en https://github.com/NetHack/NetHack.git
    }

    Write-Host "===> NetHack 本家 の最新コミット情報を取得中 (git fetch nethack-en)..." -ForegroundColor Cyan
    git fetch nethack-en

    # git subtree pull の ensure_clean 判定向けに stat キャッシュをリフレッシュ
    git update-index -q --refresh

    $preMergeHead = (git rev-parse HEAD).Trim()

    Write-Host "===> c_core/nethack_en に NetHack 本家 ($Branch ブランチ) の更新をマージ中 (git subtree pull --squash)..." -ForegroundColor Cyan
    git subtree pull --prefix=c_core/nethack_en --squash nethack-en $Branch

    if ($LASTEXITCODE -eq 0) {
        Write-Host "===> 正常に NetHack 本家 の更新を取り込みました！" -ForegroundColor Green
        $postMergeHead = (git rev-parse HEAD).Trim()
        $shouldVerify = $true
    } else {
        Write-Host "===> マージ中にコンフリクトが発生したか、エラーが発生しました。手動で確認してください。" -ForegroundColor Red
        Write-Host "コンフリクト解消・コミット後に 'powershell -ExecutionPolicy Bypass -File c_core/sync_nethack_en.ps1 -VerifyOnly' で整合性チェックを実行してください。" -ForegroundColor Yellow
    }
}

if ($shouldVerify) {
    Write-Host "===> NetHack 本家 との重要ファイル（extern.h）の宣言整合性を検証中..." -ForegroundColor Cyan
    try {
        $upstreamExtern = git show "nethack-en/${Branch}:include/extern.h"
        $localExtern = Get-Content "c_core/nethack_en/include/extern.h" -Raw

        $externMatches = [regex]::Matches($upstreamExtern, "(?m)^extern\s+[^\n;]+;")
        $missingDeclarations = @()
        foreach ($match in $externMatches) {
            $decl = $match.Value.Trim()
            if ($localExtern -notmatch [regex]::Escape($decl)) {
                $missingDeclarations += $decl
            }
        }

        $missingCount = @($missingDeclarations).Count
        if ($missingCount -gt 0) {
            Write-Host "[WARNING] NetHack 本家 に存在するが c_core/nethack_en/include/extern.h に含まれていない extern 宣言が $missingCount 件検出されました！" -ForegroundColor Yellow
            foreach ($m in $missingDeclarations) {
                Write-Host "  - $m" -ForegroundColor Red
            }
            Write-Host "マージコンフリクトの解決時や過去の直接編集により本家の宣言が消去された可能性があります。確認および手動修正を行ってください。" -ForegroundColor Yellow
        } else {
            Write-Host "===> extern.h の宣言チェック完了: 本家からの宣言欠損はありません。" -ForegroundColor Green
        }
    } catch {
        Write-Host "[WARNING] 宣言整合性チェックの実行中にエラーが発生しました: $_" -ForegroundColor Yellow
    }

    Write-Host "===> 再発防止チェック（欠落ファイル・新規 C ソース・宣言実体整合）を実行中..." -ForegroundColor Cyan
    try {
        # 1. 上流の src/*.c・include/*.h に対するローカル欠落ファイル検知
        $upstreamTreeFiles = @(git ls-tree -r --name-only "nethack-en/${Branch}" -- src include | Where-Object { $_ -match "\.(c|h)$" })
        $missingFiles = @()
        foreach ($rel in $upstreamTreeFiles) {
            if (-not (Test-Path (Join-Path "c_core/nethack_en" $rel))) {
                $missingFiles += $rel
            }
        }
        if (@($missingFiles).Count -gt 0) {
            Write-Host "[WARNING] 上流に存在するが c_core/nethack_en に欠落しているファイルが $(@($missingFiles).Count) 件あります:" -ForegroundColor Yellow
            foreach ($mf in $missingFiles) {
                Write-Host "  - $mf" -ForegroundColor Red
            }
        } else {
            Write-Host "===> 欠落ファイルチェック完了: src/*.c・include/*.h の欠落はありません。" -ForegroundColor Green
        }

        # 2. 直近コミットで新規追加された src/*.c の CMake 登録リマインド
        if ($preMergeHead -and $postMergeHead -and ($preMergeHead -ne $postMergeHead)) {
            $addedCFiles = @(git diff --name-only --diff-filter=A $preMergeHead $postMergeHead -- "c_core/nethack_en/src/*.c")
            if (@($addedCFiles).Count -gt 0) {
                Write-Host "[INFO] 新規 C ソースファイルが追加されました（DartHack_private の nethack_core.cmake への登録要否を確認してください）:" -ForegroundColor Yellow
                foreach ($af in $addedCFiles) {
                    Write-Host "  + $af" -ForegroundColor Cyan
                }
            }

            # 3. 直近コミットで extern.h に追加・変更された関数宣言の実体存在チェック（呼び出し行を除外）
            $externDiff = @(git diff $preMergeHead $postMergeHead -- "c_core/nethack_en/include/extern.h")
            $addedFuncNames = @()
            foreach ($line in $externDiff) {
                if ($line -match "^\+extern\s+[^;]*?\b([A-Za-z_][A-Za-z0-9_]*)\s*\(") {
                    $fn = $Matches[1]
                    if ($addedFuncNames -notcontains $fn) {
                        $addedFuncNames += $fn
                    }
                }
            }
            if (@($addedFuncNames).Count -gt 0) {
                $allSrcFiles = @(Get-ChildItem "c_core/nethack_en/src" -Filter "*.c" -File)
                $missingDefs = @()
                foreach ($fn in $addedFuncNames) {
                    # 行頭（インデントなし）の関数定義かつ末尾が ';' でない行のみマッチさせ、関数呼び出し行やプロトタイプ宣言を除外
                    $defPattern = "^(?:[A-Za-z_][A-Za-z0-9_\s\*]*\s+)?" + [regex]::Escape($fn) + "\s*\([^;]*$"
                    $found = Select-String -Path $allSrcFiles.FullName -Pattern $defPattern -Quiet
                    if (-not $found) {
                        $missingDefs += $fn
                    }
                }
                if (@($missingDefs).Count -gt 0) {
                    Write-Host "[WARNING] extern.h に追加・変更された以下の関数定義が c_core/nethack_en/src/*.c 内に見つかりませんでした（未反映・他ポート専用の可能性あり）:" -ForegroundColor Yellow
                    foreach ($md in $missingDefs) {
                        Write-Host "  - $md()" -ForegroundColor Red
                    }
                } else {
                    Write-Host "===> 宣言実体チェック完了: extern.h 追加関数の定義はすべて src/*.c に存在します。" -ForegroundColor Green
                }
            }
        }
    } catch {
        Write-Host "[WARNING] 再発防止チェックの実行中にエラーが発生しました: $_" -ForegroundColor Yellow
    }
}
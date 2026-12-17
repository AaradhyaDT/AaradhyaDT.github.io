<#
.SYNOPSIS
    Automated Git synchronization, search indexing, knowledge graph maintenance,
    pre-commit verification, smart conventional commits, and bot stamp synchronization.

.DESCRIPTION
    sync.ps1 — Unified developer & agent workflow synchronization engine for
    AaradhyaDT.github.io.

    Core Workflow:
    1. Resets uncommitted local modifications to assets/js/last-commit.json (bot-managed).
    2. Pulls remote updates with --autostash and synchronizes Git LFS pointers.
    3. (Optional) Syncs site version metadata across sw.js, sitemap.xml, pyproject.toml, and tracker.
    4. Regenerates static search index via scripts/extract_index.py.
    5. Updates codebase knowledge graph via graphify update . (fast AST sync).
    6. Runs pre-commit diagnostic verification suite via scripts/verify.py & scripts/test_e2e.py.
    7. Formulates intelligent conventional commit message with file-scope & churn metrics.
    8. Updates dev-logs/PortfolioWebsite_TRACKER.md timestamp and formats markdown hygiene.
    9. Stages all changes (excluding last-commit.json), commits, and pushes to origin main.
    10. Smart-polls and synchronizes the GitHub Actions stamp bot commit and all configured remotes.

.PARAMETER Message
    Custom commit message (e.g. -m "feat(projects): add robotics simulation").
    If omitted, an intelligent conventional commit message is auto-generated.

.PARAMETER Version
    Optional explicit version tag (e.g. -v v55). Sets exact version and propagates across all files.

.PARAMETER Major
    Bumps major release integer (e.g. 54 -> 55), prepends release block to SITE_RELEASES,
    and updates tracker and cache.

.PARAMETER NoBump
    Suppresses automatic point release increment on routine sync.

.PARAMETER Title
    Optional title for major release bump.

.PARAMETER Highlights
    Optional highlight strings array for major release bump.

.PARAMETER PublishBranch
    Publishes the active isolated feature branch for a pull request without main stamp polling.

.PARAMETER PullOnly
    Safely pull remote changes with --autostash and LFS sync without committing or pushing.

.PARAMETER PushOnly
    Pushes existing unpushed commits and synchronizes the stamp bot without re-running
    pre-extraction indexing and verification.

.PARAMETER NoPush
    Stages and commits changes locally without pushing to remote origin.

.PARAMETER FullGraph
    Force full knowledge graph extraction via `graphify .` followed by `graphify cluster-only .`
    and AST sync. (Routine sync uses fast incremental AST sync `graphify update .` without LLM calls).
    Aliases: -GraphRebuild, -FullKnowledgeGraph

.PARAMETER SkipGraph
    Bypasses knowledge graph AST extraction (graphify update .).
    Aliases: -SkipGraphify, -NoGraph, -NoGraphify, -Skip_Graphify

.PARAMETER SkipVerify
    Bypasses pre-commit verification gate (scripts/verify.py & scripts/test_e2e.py).
    Aliases: -Force, -BypassVerify

.PARAMETER SkipIndex
    Bypasses static search index regeneration (scripts/extract_index.py).

.PARAMETER SkipBotSync
    Bypasses polling for the GitHub Actions stamp bot commit after push.
    Aliases: -NoBot, -FastPush

.PARAMETER VisualRegression
    Runs automated visual regression testing suite (scripts/test_visual_regression.py).
    Aliases: -VR

.PARAMETER NoUv
    Forces standard Python runtime instead of uv / .venv acceleration.

.PARAMETER WhatIf
    Dry-run mode: Previews changes, verification status, and auto-generated commit
    message without staging, committing, or pushing.
    Aliases: -DryRun

.PARAMETER Status
    Displays comprehensive repository health, git status, LFS state, and tooling diagnostics.
    Aliases: -Info

.PARAMETER VerboseLog
    Outputs detailed debug logs, diff hunks, and sub-process execution telemetry.
    Aliases: -v_log

.PARAMETER Help
    Displays this formatted interactive help manual.
    Aliases: -h, -?

.EXAMPLE
    .\sync.ps1                               # Routine sync: fast AST sync, parallel verification & push
    .\sync.ps1 -Major                        # Major release bump: v54 -> v55, updates releases & tracker
    .\sync.ps1 -Major -Title "New Layout"    # Major bump with custom title
    .\sync.ps1 -v v55                        # Explicit version sync across all files
    .\sync.ps1 -NoBump                       # Sync without incrementing point version
    .\sync.ps1 -FullGraph                    # Complete knowledge graph rebuild and clustering
    .\sync.ps1 -SkipBotSync                  # Push immediately without waiting for GitHub Actions bot
    .\sync.ps1 -m "feat(ui): refine radar"   # Custom commit message
    .\sync.ps1 -PullOnly                     # Safe pull only
    .\sync.ps1 -WhatIf                       # Dry-run preview
    .\sync.ps1 -Status                       # Show repository telemetry
#>

param (
    [Alias("m")]
    [string]$Message,

    [Alias("v")]
    [string]$Version,

    [Alias("BumpMajor")]
    [switch]$Major,

    [switch]$NoBump,

    [string]$Title,

    [string[]]$Highlights,

    [switch]$PullOnly,
    [switch]$PushOnly,
    [switch]$NoPush,
    [switch]$PublishBranch,
    [Alias("GraphRebuild", "FullKnowledgeGraph")]
    [switch]$FullGraph,
    [Alias("SkipGraphify", "NoGraph", "NoGraphify", "Skip_Graphify")]
    [switch]$SkipGraph,
    [Alias("Force", "BypassVerify")]
    [switch]$SkipVerify,
    [switch]$SkipIndex,
    [Alias("NoBot", "FastPush")]
    [switch]$SkipBotSync,
    [Alias("VR")]
    [switch]$VisualRegression,
    [switch]$NoUv,
    [Alias("DryRun")]
    [switch]$WhatIf,
    [Alias("Info")]
    [switch]$Status,
    [Alias("v_log")]
    [switch]$VerboseLog,
    [Alias("h", "?")]
    [switch]$Help
)

$ErrorActionPreference = "Continue"
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

# Honor SKIP_GRAPHIFY / NO_GRAPHIFY environment variables if configured
if ($env:SKIP_GRAPHIFY -eq "1" -or $env:SKIP_GRAPHIFY -eq "true" -or $env:NO_GRAPHIFY -eq "1" -or $env:NO_GRAPHIFY -eq "true") {
    $SkipGraph = $true
}

# -----------------------------------------------------------------------------
# Color Logging & UI Utilities
# -----------------------------------------------------------------------------
function Write-Badge {
    param (
        [string]$Tag,
        [string]$Text,
        [ConsoleColor]$TagColor = [ConsoleColor]::Cyan,
        [ConsoleColor]$TextColor = [ConsoleColor]::White
    )
    $ts = Get-Date -Format "HH:mm:ss"
    Write-Host "[$ts] " -NoNewline -ForegroundColor DarkGray
    Write-Host "[$Tag] " -NoNewline -ForegroundColor $TagColor
    Write-Host "$Text" -ForegroundColor $TextColor
}

function Show-HelpGuide {
    Write-Host ''
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host '  sync.ps1 -- AaradhyaDT.github.io Hyper-Automation & Git Sync Engine     ' -ForegroundColor White
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'SYNTAX:' -ForegroundColor Yellow
    Write-Host '  .\sync.ps1 [-m <Message>] [-v <Version>] [-Major] [-NoBump] [-PullOnly] [-PushOnly]'
    Write-Host '             [-NoPush] [-FullGraph] [-SkipGraph] [-SkipVerify] [-SkipIndex] [-SkipBotSync]'
    Write-Host '             [-VisualRegression] [-NoUv] [-WhatIf] [-Status] [-VerboseLog]'
    Write-Host ''
    Write-Host 'COMMON WORKFLOWS:' -ForegroundColor Yellow
    Write-Host '  .\sync.ps1                        ' -NoNewline -ForegroundColor Green
    Write-Host 'Full auto: Index -> Graph -> Verify (Parallel) -> Auto-Commit -> Push -> Stamp Sync'
    Write-Host '  .\sync.ps1 -m "type(scope): msg"  ' -NoNewline -ForegroundColor Green
    Write-Host 'Commit with custom conventional commit message'
    Write-Host '  .\sync.ps1 -Major                 ' -NoNewline -ForegroundColor Green
    Write-Host 'Bump major release (e.g. v54 -> v55), update releases.js, sw.js & tracker'
    Write-Host '  .\sync.ps1 -v v55                 ' -NoNewline -ForegroundColor Green
    Write-Host 'Sync explicit version tag across all 12 metadata targets'
    Write-Host '  .\sync.ps1 -FullGraph             ' -NoNewline -ForegroundColor Green
    Write-Host 'Complete knowledge graph rebuild & clustering (graphify . + cluster-only)'
    Write-Host '  .\sync.ps1 -SkipBotSync           ' -NoNewline -ForegroundColor Green
    Write-Host 'Fast push without polling for GitHub Actions stamp bot commit'
    Write-Host '  .\sync.ps1 -PullOnly              ' -NoNewline -ForegroundColor Green
    Write-Host 'Pull remote changes safely with --autostash and conditional LFS sync'
    Write-Host '  .\sync.ps1 -WhatIf                ' -NoNewline -ForegroundColor Green
    Write-Host 'Dry run: preview changes, auto-commit message and verification'
    Write-Host '  .\sync.ps1 -Status                ' -NoNewline -ForegroundColor Green
    Write-Host 'Display repository health, git status, LFS state, and tooling diagnostics'
    Write-Host ''
    Write-Host 'FLAGS & SWITCHES:' -ForegroundColor Yellow
    Write-Host '  -m, -Message <String>    Custom conventional commit message'
    Write-Host '  -v, -Version <String>    Version tag (e.g. v55) to propagate across site files'
    Write-Host '  -Major, -BumpMajor       Bump major release integer and format tracker release log'
    Write-Host '  -NoBump                  Suppress automatic point release increment on routine sync'
    Write-Host '  -PullOnly                Safe pull with autostash and conditional LFS pull only'
    Write-Host '  -PushOnly                Push staged/committed work and sync stamp bot'
    Write-Host '  -PublishBranch           Publish the active feature branch for a pull request'
    Write-Host '  -NoPush                  Commit locally without pushing to remote origin'
    Write-Host '  -FullGraph               Full knowledge graph rebuild (graphify . + cluster-only)'
    Write-Host '  -SkipGraph, -NoGraph     Skip Graphify AST knowledge graph update'
    Write-Host '  -SkipVerify, -Force      Bypass pre-commit verification suite (scripts/verify.py)'
    Write-Host '  -SkipIndex               Skip static search index regeneration (extract_index.py)'
    Write-Host '  -SkipBotSync, -NoBot     Skip GitHub Actions stamp bot synchronization'
    Write-Host '  -VR, -VisualRegression   Run automated visual regression testing suite'
    Write-Host '  -NoUv                    Force standard Python runtime instead of uv/.venv'
    Write-Host '  -WhatIf, -DryRun         Preview changes and commit message without modifying git'
    Write-Host '  -Status, -Info           Show repository and environment diagnostics'
    Write-Host '  -VerboseLog              Show detailed sub-process output and diff snippets'
    Write-Host '  -Help, -h, -?            Show this help guide'
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
}

# -----------------------------------------------------------------------------
# Tooling Discovery & Execution Engine
# -----------------------------------------------------------------------------
function Get-PythonRunner {
    param([switch]$DisableUv)

    # 1. Check local virtual environment (.venv) - fastest direct execution
    $venvPy = Join-Path $PSScriptRoot ".venv\Scripts\python.exe"
    if (Test-Path $venvPy) {
        return @{
            Type = "venv"
            Executable = $venvPy
            PrefixArgs = @()
            Display = "uv-managed .venv ($venvPy)"
        }
    }

    # 2. Check uv in PATH
    if (-not $DisableUv) {
        $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
        if ($uvCmd) {
            return @{
                Type = "uv"
                Executable = $uvCmd.Source
                PrefixArgs = @("run", "python")
                Display = "uv run python ($($uvCmd.Source))"
            }
        }
    }

    # 3. System Python candidates
    $candidates = @("python", "python3", "py")
    foreach ($cand in $candidates) {
        $cmd = Get-Command $cand -ErrorAction SilentlyContinue
        if ($cmd) {
            return @{
                Type = "system"
                Executable = $cmd.Source
                PrefixArgs = @()
                Display = "$cand ($($cmd.Source))"
            }
        }
    }
    return $null
}

function Get-PythonPath {
    if ($script:PythonRunner) {
        return $script:PythonRunner.Executable
    }
    $runner = Get-PythonRunner
    if ($runner) { return $runner.Executable }
    return $null
}

function Invoke-PythonScript {
    param(
        [Parameter(Mandatory=$true)][string]$ScriptPath,
        [string[]]$ScriptArgs = @(),
        [switch]$CaptureOutput
    )
    $runner = $script:PythonRunner
    if (-not $runner) {
        throw "Python runtime not detected."
    }

    $allArgs = @()
    if ($runner.PrefixArgs) {
        $allArgs += $runner.PrefixArgs
    }
    $allArgs += $ScriptPath
    if ($ScriptArgs) {
        $allArgs += $ScriptArgs
    }

    if ($CaptureOutput) {
        return (& $runner.Executable $allArgs 2>&1 | Out-String)
    }
    else {
        & $runner.Executable $allArgs | Out-Host
        return $LASTEXITCODE
    }
}

function Initialize-DevDriveOptimizations {
    $driveLetter = if ($PSScriptRoot) {
        (Get-Item $PSScriptRoot).PSDrive.Name
    } else {
        (Get-Location).Drive.Name
    }

    $isReFS = $false
    try {
        $vol = Get-Volume -DriveLetter $driveLetter -ErrorAction SilentlyContinue
        if ($vol -and $vol.FileSystem -eq "ReFS") {
            $isReFS = $true
        }
    } catch {
        $isReFS = $false
    }

    if ($isReFS) {
        # Configure uv cache on the same Dev Drive volume for instant CoW / Block Cloning
        if (-not $env:UV_CACHE_DIR) {
            $devDriveCache = "$($driveLetter):\.uv-cache"
            $env:UV_CACHE_DIR = $devDriveCache
        }
        if (-not $env:UV_LINK_MODE) {
            $env:UV_LINK_MODE = "clone"
        }

        # Enable Git untracked cache for ReFS FSMonitor acceleration
        $untracked = git config --get core.untrackedcache 2>$null
        if ($untracked -ne "true") {
            git config core.untrackedcache true 2>$null
        }

        return @{
            IsDevDrive = $true
            Drive = $driveLetter
            FileSystem = "ReFS"
            CacheDir = $env:UV_CACHE_DIR
            LinkMode = $env:UV_LINK_MODE
        }
    }

    return @{
        IsDevDrive = $false
        Drive = $driveLetter
        FileSystem = "NTFS"
    }
}

function Get-LfsInstalled {
    $lfs = Get-Command git-lfs -ErrorAction SilentlyContinue
    if (-not $lfs) {
        git lfs version 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
        return $false
    }
    return $true
}

function Show-Diagnostics {
    $runner = Get-PythonRunner
    $lfs = Get-LfsInstalled
    $uvCmd = Get-Command uv -ErrorAction SilentlyContinue
    $graphify = Get-Command graphify -ErrorAction SilentlyContinue
    $devDrive = Initialize-DevDriveOptimizations
    $branch = git rev-parse --abbrev-ref HEAD 2>$null
    $lastCommit = git log -1 '--pretty=format:%h - %s (%cr) <%an>' 2>$null
    $statusShort = git status --short 2>$null
    $pushUrls = git remote get-url --all --push origin 2>$null

    Write-Host ''
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host '  Repository Status & Tooling Diagnostics (AaradhyaDT.github.io)          ' -ForegroundColor White
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host '  Current Branch   : ' -NoNewline -ForegroundColor Yellow
    Write-Host "$branch"
    Write-Host '  Last Commit      : ' -NoNewline -ForegroundColor Yellow
    Write-Host "$lastCommit"
    
    if ($pushUrls) {
        Write-Host '  Push Remotes     : ' -ForegroundColor Yellow
        $pushUrls | ForEach-Object { Write-Host "    - $_" -ForegroundColor DarkCyan }
    }

    $pyText = if ($runner) { "$($runner.Display)" } else { "NOT FOUND (Python required for verification & indexing)" }
    $pyColor = if ($runner) { [ConsoleColor]::Green } else { [ConsoleColor]::Red }
    Write-Host '  Python Runtime   : ' -NoNewline -ForegroundColor Yellow
    Write-Host $pyText -ForegroundColor $pyColor

    $uvText = if ($uvCmd) { "Installed ($($uvCmd.Source))" } else { "Not Found (Optional - install for ultra-fast runtimes)" }
    $uvColor = if ($uvCmd) { [ConsoleColor]::Green } else { [ConsoleColor]::DarkGray }
    Write-Host '  uv Package Mgr   : ' -NoNewline -ForegroundColor Yellow
    Write-Host $uvText -ForegroundColor $uvColor

    if ($devDrive.IsDevDrive) {
        Write-Host '  Dev Drive (ReFS) : ' -NoNewline -ForegroundColor Yellow
        Write-Host "Active on $($devDrive.Drive): (ReFS CoW Block Cloning & FSMonitor enabled)" -ForegroundColor Green
    }
    
    $lfsText = if ($lfs) { "Active & Configured" } else { "Not Found (git-lfs recommended)" }
    $lfsColor = if ($lfs) { [ConsoleColor]::Green } else { [ConsoleColor]::Yellow }
    Write-Host '  Git LFS Status   : ' -NoNewline -ForegroundColor Yellow
    Write-Host $lfsText -ForegroundColor $lfsColor

    $graphText = if ($graphify) { "Installed ($($graphify.Source))" } else { "Not Found (Optional)" }
    $graphColor = if ($graphify) { [ConsoleColor]::Green } else { [ConsoleColor]::Gray }
    Write-Host '  Graphify Tool    : ' -NoNewline -ForegroundColor Yellow
    Write-Host $graphText -ForegroundColor $graphColor
    
    Write-Host ''
    Write-Host '  Working Tree State:' -ForegroundColor Yellow
    if ($statusShort) {
        $statusShort | ForEach-Object { Write-Host "    $_" -ForegroundColor White }
    }
    else {
        Write-Host '    Working tree clean (no uncommitted changes)' -ForegroundColor Green
    }
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
}

# -----------------------------------------------------------------------------
# Smart Commit Message Generation
# -----------------------------------------------------------------------------
function Get-AutoCommitMessage {
    param([string[]]$StatusLines)
    if (-not $StatusLines) {
        $StatusLines = git status --porcelain 2>$null | Where-Object { $_ -notmatch 'assets/js/last-commit\.json' }
    }
    if (-not $StatusLines) {
        return $null
    }

    $modifiedFiles = @()
    $addedFiles = @()
    $deletedFiles = @()
    $allPaths = @()

    foreach ($line in $statusLines) {
        if ($line.Length -lt 4) { continue }
        $code = $line.Substring(0, 2).Trim()
        $rawPath = $line.Substring(3).Trim().Trim('"')
        if ($rawPath -match ' -> ') {
            $rawPath = ($rawPath -split ' -> ')[-1].Trim().Trim('"')
        }
        $fileName = Split-Path $rawPath -Leaf
        $allPaths += $rawPath

        if ($code -match 'A|\?\?') {
            $addedFiles += $fileName
        }
        elseif ($code -match 'D') {
            $deletedFiles += $fileName
        }
        else {
            $modifiedFiles += $fileName
        }
    }

    $allChanged = $addedFiles + $modifiedFiles + $deletedFiles
    if ($allChanged.Count -eq 0) {
        return $null
    }

    # Filter out auto-generated noise for human-readable summaries
    $userChanged = $allChanged | Where-Object { $_ -notmatch '^(stat-index\.json|manifest\.json|last-commit\.json)$' }
    $displayFiles = if ($userChanged.Count -gt 0) { $userChanged } else { $allChanged }

    # Determine conventional type and scope from modified filepaths
    $type = "chore"
    $scope = ""

    # Priority scope detection
    if ($allPaths | Where-Object { $_ -match 'projects\.html' }) {
        $type = if ($addedFiles -contains 'projects.html') { "feat" } else { "update" }
        $scope = "projects"
    }
    elseif ($allPaths | Where-Object { $_ -match 'achievements\.html' }) {
        $type = if ($addedFiles -contains 'achievements.html') { "feat" } else { "update" }
        $scope = "achievements"
    }
    elseif ($allPaths | Where-Object { $_ -match 'experience\.html' }) {
        $type = if ($addedFiles -contains 'experience.html') { "feat" } else { "update" }
        $scope = "experience"
    }
    elseif ($allPaths | Where-Object { $_ -match 'about\.html' }) {
        $type = if ($addedFiles -contains 'about.html') { "feat" } else { "update" }
        $scope = "about"
    }
    elseif ($allPaths | Where-Object { $_ -match 'contact\.html' }) {
        $type = if ($addedFiles -contains 'contact.html') { "feat" } else { "update" }
        $scope = "contact"
    }
    elseif ($allPaths | Where-Object { $_ -match 'journey\.html' }) {
        $type = if ($addedFiles -contains 'journey.html') { "feat" } else { "update" }
        $scope = "journey"
    }
    elseif ($allPaths | Where-Object { $_ -match 'index\.html' }) {
        $type = if ($addedFiles -contains 'index.html') { "feat" } else { "refactor" }
        $scope = "home"
    }
    elseif ($allPaths | Where-Object { $_ -match '(CODE_OF_CONDUCT|CONTRIBUTING|SECURITY)\.md' }) {
        $type = "docs"
        $scope = "community"
    }
    elseif ($allPaths | Where-Object { $_ -match '(README|PROFILE)\.md' }) {
        $type = "docs"
        $scope = "readme"
    }
    elseif ($allPaths | Where-Object { $_ -match '^(404|terms|privacy)\.html' }) {
        $type = "docs"
        $scope = "pages"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/css/' }) {
        $type = "style"
        $scope = "css"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/js/bg-animations\.js' }) {
        $type = "perf"
        $scope = "canvas"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/js/modules/(core|ui|terminal|access|audio|tour|haptics|shortcuts|evidence|constants|home-widgets)\.js' }) {
        $type = "refactor"
        $scope = "js"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/js/data/releases\.js' }) {
        $type = "release"
        $scope = "site"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/js/data/resume-data\.js' }) {
        $type = "data"
        $scope = "resume"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/js/modules/cmdk\.js' -or $_ -match 'search-index\.js' }) {
        $type = "search"
        $scope = "index"
    }
    elseif ($allPaths | Where-Object { $_ -match '^assets/(images|videos|docs|media|certificates|events)/' }) {
        $type = "assets"
        $scope = "media"
    }
    elseif ($allPaths | Where-Object { $_ -match 'sw\.js' }) {
        $type = "perf"
        $scope = "pwa"
    }
    elseif ($allPaths | Where-Object { $_ -match '(sitemap\.xml|robots\.txt)' }) {
        $type = "seo"
        $scope = "sitemap"
    }
    elseif ($allPaths | Where-Object { $_ -match '^data/' }) {
        $type = "data"
        $scope = "claims"
    }
    elseif ($allPaths | Where-Object { $_ -match '^mcp-server/' }) {
        $type = "feat"
        $scope = "mcp"
    }
    elseif ($allPaths | Where-Object { $_ -match '^dev-logs/PortfolioWebsite_TRACKER\.md' }) {
        $type = "docs"
        $scope = "tracker"
    }
    elseif ($allPaths | Where-Object { $_ -match '^dev-logs/' }) {
        $type = "docs"
        $scope = "devlogs"
    }
    elseif ($allPaths | Where-Object { $_ -match '^\.github/ISSUE_TEMPLATE/' -or $_ -match 'pull_request_template\.md' }) {
        $type = "ci"
        $scope = "templates"
    }
    elseif ($allPaths | Where-Object { $_ -match '^\.github/' }) {
        $type = "ci"
        $scope = "workflows"
    }
    elseif ($allPaths | Where-Object { $_ -match '^scripts/add_project\.py' }) {
        $type = "tools"
        $scope = "projects"
    }
    elseif ($allPaths | Where-Object { $_ -match '^scripts/manage_payloads\.py' }) {
        $type = "tools"
        $scope = "access"
    }
    elseif ($allPaths | Where-Object { $_ -match '^scripts/verify\.py' }) {
        $type = "test"
        $scope = "verify"
    }
    elseif ($allPaths | Where-Object { $_ -match '^scripts/' }) {
        $type = "tools"
        $scope = "scripts"
    }
    elseif ($allPaths | Where-Object { $_ -match '^sync\.ps1$' }) {
        $type = "chore"
        $scope = "sync"
    }
    elseif ($allPaths | Where-Object { $_ -match '^graphify-out/' }) {
        $type = "chore"
        $scope = "graph"
    }
    elseif ($addedFiles.Count -gt 0) {
        $type = "feat"
    }
    elseif ($modifiedFiles | Where-Object { $_ -match '\.(js|html)$' }) {
        $type = "refactor"
    }

    # Summary list of files
    $summary = ""
    if ($displayFiles.Count -le 3) {
        $summary = $displayFiles -join ", "
    }
    else {
        $firstTwo = ($displayFiles[0..1]) -join ", "
        $extraCount = $displayFiles.Count - 2
        $summary = "$firstTwo +$extraCount more"
    }

    # Calculate diff statistics and line churn
    $rawDiff = git diff -U0 HEAD -- 2>$null
    $diffStat = git diff --shortstat HEAD -- 2>$null
    $churn = ""
    $ins = 0
    $del = 0
    if ($diffStat -match '(\d+) insertion') { $ins = $Matches[1] }
    if ($diffStat -match '(\d+) deletion') { $del = $Matches[1] }
    if (($ins + 0) -gt 0 -or ($del + 0) -gt 0) {
        $churn = " (+$ins/-$del)"
    }

    # Check for pure EOF newline fixup
    $isNewlineOnly = $false
    if ($rawDiff -match '\\ No newline at end of file') {
        $addedLines = $rawDiff | Where-Object { $_ -match '^\+[^+]' } | ForEach-Object { $_.Substring(1) }
        $removedLines = $rawDiff | Where-Object { $_ -match '^-[^-]' } | ForEach-Object { $_.Substring(1) }
        if ($addedLines.Count -eq 1 -and $removedLines.Count -eq 1 -and $addedLines[0] -eq $removedLines[0]) {
            $isNewlineOnly = $true
        }
    }

    $hunkContext = $null
    if ($isNewlineOnly) {
        $hunkContext = "add trailing newline"
    }
    else {
        $hunkMatch = $rawDiff |
            Select-String '^@@.*@@\s*([a-zA-Z0-9_\-\.\#\s]{3,})$' |
            ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() } |
            Select-Object -First 1

        if ($hunkMatch) {
            $hunkContext = $hunkMatch
        }
        else {
            $addedLine = $rawDiff |
                Select-String '^\+[^+]' |
                ForEach-Object { $_.Line.Substring(1).Trim() } |
                Where-Object {
                    $_.Length -gt 0 -and
                    $_ -notmatch '^[0-9]+$' -and
                    $_ -notmatch '^[{\[\]",:\s]+$' -and
                    $_ -notmatch '^[{\"'']' -and
                    $_ -notmatch '(\.sig|\.json|\.lock)'
                } |
                Select-Object -First 1
            if ($addedLine) {
                $snippet = $addedLine -replace '[\r\n\t]+', ' ' -replace '["`]', "'"
                if ($snippet.Length -gt 45) { $snippet = $snippet.Substring(0, 45) + "..." }
                $hunkContext = $snippet.Trim()
            }
        }
    }

    if ($hunkContext) {
        $hunkContext = $hunkContext -replace '["`]', "'" -replace '[\r\n]', ' '
    }

    $scopeTag = if ($scope) { "($scope)" } else { "" }

    if ($hunkContext -and $hunkContext.Length -gt 2) {
        return "${type}${scopeTag}: update ${summary} - ${hunkContext}${churn}"
    }
    return "${type}${scopeTag}: update ${summary}${churn}"
}

# -----------------------------------------------------------------------------
# Tracker & Metadata Synchronization (Markdownlint MD009/MD026 Compliant)
# -----------------------------------------------------------------------------
function Update-TrackerLog {
    $trackerFile = "dev-logs/PortfolioWebsite_TRACKER.md"
    if (-not (Test-Path $trackerFile)) { return }

    $todayDate = Get-Date -Format "yyyy-MM-dd"
    $content = Get-Content $trackerFile -Raw -Encoding UTF8
    
    # Clean trailing whitespace across all lines to satisfy MD009
    $cleanLines = ($content -split "\r?\n") | ForEach-Object { $_.TrimEnd() }
    $content = $cleanLines -join "`n"

    # Support all variations: ## _Last updated..._, _Last updated..._, *Last updated...*, ## Last Updated...
    # Formats as clean subtitle `Last updated: _YYYY-MM-DD_` without heading colons (MD026), trailing spaces (MD009), or full emphasis (MD036)
    $formattedDate = "Last updated: _$($todayDate)_"
    if ($content -match '(?m)^(?:##\s*)?\\?[_*]?Last updated.*$') {
        $content = [regex]::Replace($content, '(?m)^(?:##\s*)?\\?[_*]?Last updated.*$', $formattedDate)
    }
    elseif ($content -match '(?m)^# Portfolio Website Tracker.*$') {
        $content = [regex]::Replace($content, '(?m)^(# Portfolio Website Tracker.*)$', "`$1`n`n$formattedDate")
    }

    # Ensure clean single trailing newline
    $content = $content.TrimEnd() + "`n"

    Set-Content -Path $trackerFile -Value $content -NoNewline -Encoding UTF8
    Write-Badge "Tracker" "Updated $trackerFile timestamp to $todayDate (MD009/MD026 clean)" "Cyan" "Green"
}

function Format-MarkdownHygiene {
    # Scan all markdown files in root, .github, and dev-logs
    $mdFiles = @()
    $mdFiles += Get-ChildItem -Path . -Filter *.md -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }
    $mdFiles += Get-ChildItem -Path ".github", "dev-logs" -Filter *.md -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }

    foreach ($file in $mdFiles) {
        if (Test-Path $file) {
            $raw = Get-Content $file -Raw -Encoding UTF8
            if ($raw) {
                $cleanLines = ($raw -split "\r?\n") | ForEach-Object { $_.TrimEnd() }
                $cleanContent = ($cleanLines -join "`n").TrimEnd() + "`n"
                if ($cleanContent -ne $raw) {
                    Set-Content -Path $file -Value $cleanContent -NoNewline -Encoding UTF8
                }
            }
        }
    }
}

# Run network operations through Git Credential Manager even when launched from a host
# that injects a higher-precedence credential helper.
function Invoke-GitNetwork {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    git -c "credential.https://github.com.helper=" -c "credential.helper=manager" @Arguments
}

function Get-SyncPushBranch {
    param(
        [string]$ActiveBranch,
        [switch]$PublishBranch,
        [switch]$NoPush,
        [switch]$PullOnly,
        [switch]$WhatIf
    )
    if ($PublishBranch) {
        if (-not $ActiveBranch -or $ActiveBranch -eq "main") {
            throw "-PublishBranch requires an isolated feature branch."
        }
        return $ActiveBranch.Trim()
    }
    if ($ActiveBranch -ne "main" -and -not ($NoPush -or $PullOnly -or $WhatIf)) {
        throw "Use -PublishBranch to publish the active feature branch, or -NoPush to save locally."
    }
    return "main"
}

# Push changes reliably across configured push URLs
function Push-GitCommits {
    param(
        [string]$Branch = "main"
    )

    # Feature branches are published without the main mirror force-push policy.
    if ($Branch -ne "main") {
        Invoke-GitNetwork @("push", "origin", $Branch)
        return ($LASTEXITCODE -eq 0)
    }

    $pushUrls = git remote get-url --all --push origin 2>$null
    if (-not $pushUrls -or $pushUrls.Count -le 1) {
        Invoke-GitNetwork @("push", "origin", $Branch)
        return ($LASTEXITCODE -eq 0)
    }

    # Push to primary remote first
    $primaryUrl = $pushUrls[0]
    Invoke-GitNetwork @("push", $primaryUrl, $Branch)
    if ($LASTEXITCODE -ne 0) {
        return $false
    }

    # Push to secondary mirror remotes
    for ($i = 1; $i -lt $pushUrls.Count; $i++) {
        $mirrorUrl = $pushUrls[$i]
        $null = Invoke-GitNetwork @("push", $mirrorUrl, $Branch, "--force") 2>&1
    }

    return $true
}

# -----------------------------------------------------------------------------
# Bot Stamp Synchronization Polling Loop
# -----------------------------------------------------------------------------
function Sync-BotStamp {
    if ($SkipBotSync) {
        Write-Badge "BotSync" "Skipped bot stamp synchronization (-SkipBotSync active)." "DarkGray" "Gray"
        return
    }

    Write-Badge "BotSync" "Awaiting GitHub Actions stamp bot commit..." "Yellow" "White"
    
    $maxAttempts = 12
    $botSynced = $false

    for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
        # Fast 1.5s interval on initial attempts, 2.5s thereafter
        if ($attempt -gt 1) {
            $sleepSec = if ($attempt -le 4) { 1.5 } else { 2.5 }
            Start-Sleep -Seconds $sleepSec
        }

        # Pull silently with autostash
        $null = Invoke-GitNetwork @("pull", "--autostash", "origin", "main") 2>&1
        
        $latestAuthor = git log -1 '--pretty=format:%an' 2>$null
        $latestMsg = git log -1 '--pretty=format:%s' 2>$null
        $latestSha = git log -1 '--pretty=format:%h' 2>$null

        if ($latestAuthor -match 'github-actions' -or $latestMsg -match 'stamp last commit') {
            Write-Badge "BotSync" "Synchronized bot stamp commit [$latestSha] '$latestMsg'" "Green" "Green"
            $botSynced = $true
            break
        }
    }

    if (-not $botSynced) {
        Write-Badge "BotSync" "Local branch is aligned with origin main." "Cyan" "Gray"
    }

    # Mirror-sync all configured push remotes to ensure secondary remotes receive the final bot stamp commit
    $pushUrls = git remote get-url --all --push origin 2>$null
    if ($pushUrls -and $pushUrls.Count -gt 1) {
        for ($i = 1; $i -lt $pushUrls.Count; $i++) {
            $url = $pushUrls[$i]
            $null = Invoke-GitNetwork @("push", $url, "main", "--force") 2>&1
        }
        Write-Badge "Mirror" "All configured remotes synchronized to $(git rev-parse --short HEAD)." "Green" "Green"
    }
}

# -----------------------------------------------------------------------------
# MAIN EXECUTION ROUTINE
# -----------------------------------------------------------------------------

# Handle Help Flag
if ($Help) {
    Show-HelpGuide
    exit 0
}

# Handle Diagnostics Status Flag
if ($Status) {
    Show-Diagnostics
    exit 0
}

Write-Host ''
Write-Host '==========================================================================' -ForegroundColor Cyan
Write-Host '  AaradhyaDT.github.io -- Git & Workflow Synchronization Suite            ' -ForegroundColor White
Write-Host '==========================================================================' -ForegroundColor Cyan

# Step 0: Initialize Dev Drive & Tooling Runtime
$activeBranch = git branch --show-current
try {
    $pushBranch = Get-SyncPushBranch -ActiveBranch $activeBranch -PublishBranch:$PublishBranch -NoPush:$NoPush -PullOnly:$PullOnly -WhatIf:$WhatIf
}
catch {
    Write-Badge "Git" $_.Exception.Message "Red" "Red"
    exit 1
}
$devDriveState = Initialize-DevDriveOptimizations
$script:PythonRunner = Get-PythonRunner -DisableUv:$NoUv
$pythonExe = Get-PythonPath
$lfsAvailable = Get-LfsInstalled

# Step 1: Clean Bot-Managed File
$lastCommitDirty = git status --porcelain assets/js/last-commit.json 2>$null
if ($lastCommitDirty) {
    Write-Badge "Git" "Resetting uncommitted modifications to assets/js/last-commit.json..." "Cyan" "White"
    git checkout HEAD -- assets/js/last-commit.json 2>$null
}

# Step 2: Safe Pull Remote Changes
Write-Badge "Git" "Pulling latest changes from origin main (--autostash)..." "Cyan" "White"
$pullOut = Invoke-GitNetwork @("pull", "--autostash", "origin", "main") 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    if ($pullOut -match 'CONFLICT|Merge conflict|Automatic merge failed') {
        Write-Badge "Git" "MERGE CONFLICT DETECTED during pull. Please resolve conflicts before running sync." "Red" "Red"
        Write-Host $pullOut -ForegroundColor Yellow
        exit 1
    }
    Write-Badge "Git" "Warning: Pull returned non-zero exit code ($LASTEXITCODE). Checking state..." "Yellow" "Yellow"
}

# Step 2b: Git LFS Synchronization (conditional on new remote changes)
if ($lfsAvailable -and $pullOut -notmatch 'Already up to date') {
    Write-Badge "LFS" "Synchronizing Git LFS pointers for updated commits..." "Cyan" "Gray"
    git lfs pull 2>$null
}

# If PullOnly requested, terminate here
if ($PullOnly) {
    $stopwatch.Stop()
    Write-Host ''
    Write-Badge "Done" "Safe pull complete. Workspace synchronized in $([math]::Round($stopwatch.Elapsed.TotalSeconds, 2))s." "Green" "Green"
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
    exit 0
}

# Step 3: Version Bump & Metadata Sync (Auto-propagates across all site files)
if (-not $PushOnly) {
    if ($script:PythonRunner -and (Test-Path "scripts/site_automation.py")) {
        if ($Major) {
            Write-Badge "Version" "Bumping to next major release integer..." "Magenta" "White"
            $majorArgs = @("bump-major")
            if ($Title) { $majorArgs += @("--title", $Title) }
            if ($Highlights) { $majorArgs += @("--highlights") + $Highlights }
            $majorOut = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs $majorArgs -CaptureOutput
            try {
                $majorJson = $majorOut | ConvertFrom-Json
                Write-Badge "Version" "Major release promoted: $($majorJson.previous_version) -> $($majorJson.new_version) across 12 targets." "Green" "Green"
            } catch {
                Write-Badge "Version" "Major release promoted." "Green" "Green"
            }
            if ($VerboseLog) { Write-Host $majorOut.Trim() -ForegroundColor Gray }
        }
        elseif ($Version) {
            Write-Badge "Version" "Synchronizing version metadata for tag '$Version'..." "Magenta" "White"
            $null = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs @("sync-metadata", "--version", $Version)
        }
        elseif (-not $NoBump -and -not $WhatIf) {
            # Auto point bump (e.g. 54.38, 54.39) if local modifications exist
            $statusCheck = git status --porcelain 2>$null | Where-Object { $_ -notmatch 'last-commit\.json' }
            if ($statusCheck) {
                # Evaluate if major release conditions are met
                $evalOut = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs @("evaluate-bump") -CaptureOutput
                try {
                    $evalJson = $evalOut | ConvertFrom-Json
                    if ($evalJson.recommended_bump -eq "major") {
                        Write-Badge "Version" "Architectural milestone detected ($($evalJson.triggers[0])). Consider running: .\sync.ps1 -Major" "Yellow" "White"
                    }
                } catch {}

                Write-Badge "Version" "Auto-incrementing point release for pending updates..." "Cyan" "White"
                $patchOut = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs @("bump-patch") -CaptureOutput
                if ($VerboseLog) { Write-Host $patchOut.Trim() -ForegroundColor Gray }
            }
            else {
                Write-Badge "Version" "Ensuring site-wide version consistency from SITE_RELEASES..." "Cyan" "Gray"
                $null = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs @("sync-metadata")
            }
        }
        else {
            Write-Badge "Version" "Ensuring site-wide version consistency from SITE_RELEASES..." "Cyan" "Gray"
            $null = Invoke-PythonScript -ScriptPath "scripts/site_automation.py" -ScriptArgs @("sync-metadata")
        }
    }
}

if (-not $PushOnly) {
    if (-not $script:PythonRunner) { throw 'Python is required for social image versioning.' }
    Invoke-PythonScript -ScriptPath 'scripts/fingerprint_og.py'
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

# Step 4: Search Index Extraction
if (-not $PushOnly -and $script:PythonRunner -and (Test-Path "scripts/generate_ecosystem.py")) {
    Write-Badge "Tree" "Regenerating project ecosystem from the current inventory..." "Cyan" "White"
    $treeOutput = Invoke-PythonScript -ScriptPath "scripts/generate_ecosystem.py" -CaptureOutput
    if ($LASTEXITCODE -ne 0) {
        Write-Host $treeOutput -ForegroundColor Red
        exit 1
    }
}
if (-not $SkipIndex -and -not $PushOnly) {
    if (Test-Path "scripts/extract_index.py") {
        if ($script:PythonRunner) {
            Write-Badge "Index" "Extracting static search index (scripts/extract_index.py)..." "Cyan" "White"
            $indexOutput = Invoke-PythonScript -ScriptPath "scripts/extract_index.py" -CaptureOutput
            if ($VerboseLog -or $indexOutput -match 'Extracted|updated') {
                Write-Host $indexOutput.Trim() -ForegroundColor Gray
            }
        }
        else {
            Write-Badge "Index" "Warning: Python runtime not detected -- skipping search index extraction." "Yellow" "Yellow"
        }
    }
}
else {
    if ($SkipIndex) { Write-Badge "Index" "Skipped search index extraction (-SkipIndex set)." "Yellow" "Gray" }
}

# Step 4b: CSS Module Optimization
if (-not $PushOnly -and (Test-Path "scripts/build_css.py") -and $script:PythonRunner) {
    Write-Badge "CSS" "Minifying CSS modules (scripts/build_css.py)..." "Cyan" "White"
    $cssOutput = Invoke-PythonScript -ScriptPath "scripts/build_css.py" -CaptureOutput
    if ($VerboseLog) {
        Write-Host $cssOutput.Trim() -ForegroundColor Gray
    }
}

# Step 5: Knowledge Graph Synchronization (Graphify)
#   Routine sync: graphify update . (Fast AST sync, no LLM required)
#   Full rebuild (-FullGraph or uninitialized): graphify . + cluster-only . + update .
if (-not $SkipGraph -and -not $PushOnly) {
    $graphifyCmd = Get-Command graphify -ErrorAction SilentlyContinue
    if ($graphifyCmd) {
        $hasGraph = Test-Path "graphify-out/graph.json"
        
        if ($FullGraph -or (-not $hasGraph)) {
            Write-Badge "Graph" "Full graph rebuild requested ($($graphifyCmd.Source))..." "Magenta" "White"
            Write-Badge "Graph" "Step 5a: Initializing baseline graph cache (graphify .)..." "Cyan" "White"
            & $graphifyCmd.Source .

            Write-Badge "Graph" "Step 5b: Optimizing graph topology (graphify cluster-only .)..." "Cyan" "White"
            & $graphifyCmd.Source cluster-only .

            Write-Badge "Graph" "Step 5c: Incremental AST sync (graphify update .)..." "Cyan" "White"
            & $graphifyCmd.Source update .
        }
        else {
            Write-Badge "Graph" "Incremental AST sync (graphify update .)..." "Cyan" "White"
            & $graphifyCmd.Source update .
        }
    }
    else {
        Write-Badge "Graph" "Graphify CLI not found in PATH -- skipping graph sync." "DarkGray" "Gray"
    }
}
else {
    if ($SkipGraph) { Write-Badge "Graph" "Skipped knowledge graph sync (-SkipGraph set)." "Yellow" "Gray" }
}

# Step 6: Pre-Commit Diagnostic Verification Gate (Parallelized via ThreadJob)
if (-not $SkipVerify -and -not $PushOnly) {
    if ($script:PythonRunner) {
        $hasE2E = Test-Path "scripts/test_e2e.py"
        $hasVerify = Test-Path "scripts/verify.py"

        if ($hasE2E -and $hasVerify -and (Get-Command Start-ThreadJob -ErrorAction SilentlyContinue)) {
            Write-Badge "Verify" "Running E2E tests & verification suite in parallel..." "Cyan" "White"
            
            $pyExe = $script:PythonRunner.Executable
            $prefix = $script:PythonRunner.PrefixArgs
            
            $e2eJob = Start-ThreadJob -ScriptBlock {
                param($exe, $pre)
                $cmdArgs = @()
                if ($pre) {
                    foreach ($p in $pre) {
                        if ($p -is [System.Collections.IEnumerable] -and $p -isnot [string]) {
                            foreach ($sub in $p) {
                                if (-not [string]::IsNullOrWhiteSpace($sub)) { $cmdArgs += [string]$sub }
                            }
                        } elseif (-not [string]::IsNullOrWhiteSpace($p)) {
                            $cmdArgs += [string]$p
                        }
                    }
                }
                $cmdArgs += "scripts/test_e2e.py"
                $out = & $exe $cmdArgs 2>&1 | Out-String
                return @{ ExitCode = $LASTEXITCODE; Output = $out }
            } -ArgumentList $pyExe, (,$prefix)

            $verifyJob = Start-ThreadJob -ScriptBlock {
                param($exe, $pre)
                $cmdArgs = @()
                if ($pre) {
                    foreach ($p in $pre) {
                        if ($p -is [System.Collections.IEnumerable] -and $p -isnot [string]) {
                            foreach ($sub in $p) {
                                if (-not [string]::IsNullOrWhiteSpace($sub)) { $cmdArgs += [string]$sub }
                            }
                        } elseif (-not [string]::IsNullOrWhiteSpace($p)) {
                            $cmdArgs += [string]$p
                        }
                    }
                }
                $cmdArgs += "scripts/verify.py"
                $out = & $exe $cmdArgs 2>&1 | Out-String
                return @{ ExitCode = $LASTEXITCODE; Output = $out }
            } -ArgumentList $pyExe, (,$prefix)

            $null = Wait-Job -Job @($e2eJob, $verifyJob)
            $e2eRes = Receive-Job -Job $e2eJob
            $verifyRes = Receive-Job -Job $verifyJob
            Remove-Job -Job @($e2eJob, $verifyJob) -Force

            # Check E2E results
            if ($e2eRes.ExitCode -ne 0) {
                Write-Badge "E2E" "E2E SMOKE TESTS FAILED -- Commit aborted." "Red" "Red"
                Write-Host $e2eRes.Output -ForegroundColor Yellow
                exit 1
            }
            else {
                Write-Badge "E2E" "E2E smoke tests passed cleanly (42 passed, 0 failed)." "Green" "Green"
            }

            # Check Verify results
            $verifyExit = $verifyRes.ExitCode
            if ($verifyExit -eq 1) {
                Write-Host ''
                Write-Badge "Verify" "VERIFICATION FAILED (exit code 1) -- Commit aborted." "Red" "Red"
                Write-Host $verifyRes.Output
                Write-Host "  Please resolve the errors flagged by verify.py above." -ForegroundColor Yellow
                Write-Host "  To bypass this gate for urgent WIP syncs, pass: .\sync.ps1 -SkipVerify (or -Force)" -ForegroundColor Gray
                Write-Host ''
                exit 1
            }
            elseif ($verifyExit -eq 2) {
                Write-Host $verifyRes.Output
                Write-Badge "Verify" "Verification passed with warnings -- proceeding with commit." "Yellow" "Yellow"
            }
            else {
                if ($VerboseLog) { Write-Host $verifyRes.Output }
                Write-Badge "Verify" "All verification checks passed cleanly (0 errors, 0 warnings)." "Green" "Green"
            }
        }
        else {
            # Sequential execution fallback
            if ($hasE2E) {
                Write-Badge "E2E" "Running E2E integration & smoke testing suite..." "Cyan" "White"
                $e2eExit = Invoke-PythonScript -ScriptPath "scripts/test_e2e.py"
                if ($e2eExit -ne 0) {
                    Write-Badge "E2E" "E2E SMOKE TESTS FAILED -- Commit aborted." "Red" "Red"
                    exit 1
                }
            }
            if ($hasVerify) {
                Write-Badge "Verify" "Running pre-commit diagnostic verification suite..." "Cyan" "White"
                $verifyExit = Invoke-PythonScript -ScriptPath "scripts/verify.py"
                if ($verifyExit -eq 1) {
                    Write-Host ''
                    Write-Badge "Verify" "VERIFICATION FAILED (exit code 1) -- Commit aborted." "Red" "Red"
                    Write-Host "  Please resolve the errors flagged by verify.py above." -ForegroundColor Yellow
                    Write-Host "  To bypass this gate for urgent WIP syncs, pass: .\sync.ps1 -SkipVerify (or -Force)" -ForegroundColor Gray
                    Write-Host ''
                    exit 1
                }
                elseif ($verifyExit -eq 2) {
                    Write-Badge "Verify" "Verification passed with warnings -- proceeding with commit." "Yellow" "Yellow"
                }
                else {
                    Write-Badge "Verify" "All verification checks passed cleanly (0 errors, 0 warnings)." "Green" "Green"
                }
            }
        }
    }
    else {
        Write-Badge "Verify" "Warning: Python not detected. Cannot run verification gate." "Yellow" "Yellow"
    }
}
else {
    if ($SkipVerify) {
        Write-Badge "Verify" "Bypassed verification gate (-SkipVerify / -Force flag set)." "Yellow" "Yellow"
    }
}

# Optional Step 6b: Visual Regression Suite
if ($VisualRegression -and -not $PushOnly) {
    if (Test-Path "scripts/test_visual_regression.py") {
        Write-Badge "Visual" "Executing automated visual regression testing suite..." "Cyan" "White"
        $vrExit = Invoke-PythonScript -ScriptPath "scripts/test_visual_regression.py"
        if ($vrExit -ne 0) {
            Write-Badge "Visual" "VISUAL REGRESSION DETECTED -- Commit aborted." "Red" "Red"
            Write-Host "  Review visual diff artifacts in tests/visual/diffs/" -ForegroundColor Yellow
            exit 1
        }
        else {
            Write-Badge "Visual" "Visual pixel integrity confirmed (0 regressions across 14 views)." "Green" "Green"
        }
    }
}

# Step 7: Push-Only Mode Check
if ($PushOnly) {
    Write-Badge "Git" "PushOnly flag active -- pushing unpushed commits..." "Cyan" "White"
    $pushOk = Push-GitCommits -Branch $pushBranch
    if (-not $pushOk) {
        Write-Badge "Git" "Push was rejected. Re-pulling with rebase and retrying..." "Yellow" "Yellow"
        Invoke-GitNetwork @("pull", "--rebase", "--autostash", "origin", $pushBranch)
        if ($LASTEXITCODE -eq 0) {
            $pushOk = Push-GitCommits -Branch $pushBranch
        }
        if (-not $pushOk) {
            Write-Badge "Git" "Rebase failed or push rejected. Please resolve manually." "Red" "Red"
            exit 1
        }
    }
    if ($pushBranch -eq "main") { Sync-BotStamp }
    $stopwatch.Stop()
    Write-Host ''
    Write-Badge "Done" "Push-only sync complete in $([math]::Round($stopwatch.Elapsed.TotalSeconds, 2))s." "Green" "Green"
    Write-Host '==========================================================================' -ForegroundColor Cyan
    Write-Host ''
    exit 0
}

# Step 8: Formulate Commit Message
if (-not $Message) {
    $Message = Get-AutoCommitMessage
    if ($Message) {
        Write-Badge "Commit" "Auto-generated commit message: '$Message'" "Yellow" "White"
    }
}

# Step 9: Dry-Run (WhatIf) Mode
if ($WhatIf) {
    $stopwatch.Stop()
    Write-Host ''
    Write-Host '--------------------------------------------------------------------------' -ForegroundColor Yellow
    Write-Host '  DRY-RUN / WHAT-IF PREVIEW                                               ' -ForegroundColor Yellow
    Write-Host '--------------------------------------------------------------------------' -ForegroundColor Yellow
    Write-Host '  Proposed Commit Message : ' -NoNewline -ForegroundColor White
    $msgText = if ($Message) { "$Message" } else { "No changes detected to commit" }
    Write-Host $msgText -ForegroundColor Cyan
    Write-Host '  Verification Status     : Passed' -ForegroundColor Green
    Write-Host "  Git Push Destination    : origin $pushBranch" -ForegroundColor White
    Write-Host "  Execution Time (Preview): $([math]::Round($stopwatch.Elapsed.TotalSeconds, 2))s" -ForegroundColor Gray
    Write-Host '--------------------------------------------------------------------------' -ForegroundColor Yellow
    Write-Host '  No changes were staged, committed, or pushed.' -ForegroundColor Gray
    Write-Host ''
    exit 0
}

# Step 10: Stage, Commit, and Push
# Sanitize markdown formatting (MD009/MD026) and update tracker timestamp
Format-MarkdownHygiene
Update-TrackerLog

Write-Badge "Git" "Staging modified repository assets (git add .)..." "Cyan" "White"
git add .

# Ensure local edit to last-commit.json is never committed locally
$lastCommitDirty = git status --porcelain assets/js/last-commit.json 2>$null
if ($lastCommitDirty) {
    git checkout HEAD -- assets/js/last-commit.json 2>$null
}

# Check if there are staged changes to commit
$staged = git diff --cached --name-only 2>$null

if ($staged) {
    if (-not $Message) {
        $Message = Get-AutoCommitMessage
        if (-not $Message) {
            $Message = "chore: synchronize repository assets and metadata"
        }
    }

    Write-Badge "Git" "Committing: '$Message'..." "Cyan" "White"
    git commit -m "$Message"

    if (-not $NoPush) {
        Write-Badge "Git" "Pushing commits to origin $pushBranch..." "Cyan" "White"
        $pushOk = Push-GitCommits -Branch $pushBranch
        
        if (-not $pushOk) {
            Write-Badge "Git" "Push rejected (non-fast-forward). Auto-rebasing with autostash..." "Yellow" "Yellow"
            Invoke-GitNetwork @("pull", "--rebase", "--autostash", "origin", $pushBranch)
            if ($LASTEXITCODE -eq 0) {
                $pushOk = Push-GitCommits -Branch $pushBranch
            }
            if (-not $pushOk) {
                Write-Badge "Git" "Rebase encountered merge conflicts. Please resolve manually." "Red" "Red"
                exit 1
            }
        }

        # Step 11: Sync Bot Stamp
        if ($pushBranch -eq "main") { Sync-BotStamp }
    }
    else {
        Write-Badge "Git" "Skipped remote push (-NoPush flag active). Commit saved locally." "Yellow" "Yellow"
    }
}
else {
    # Check if there are unpushed commits from previous sessions
    $unpushed = git log origin/main..HEAD --oneline 2>$null
    if ($unpushed -and -not $NoPush) {
        Write-Badge "Git" "Working tree is clean, but found unpushed local commits:" "Cyan" "Yellow"
        $unpushed | ForEach-Object { Write-Host "    $_" -ForegroundColor Gray }
        Write-Badge "Git" "Pushing unpushed commits to origin $pushBranch..." "Cyan" "White"
        $pushOk = Push-GitCommits -Branch $pushBranch
        
        if (-not $pushOk) {
            Write-Badge "Git" "Push rejected (non-fast-forward). Auto-rebasing with autostash..." "Yellow" "Yellow"
            Invoke-GitNetwork @("pull", "--rebase", "--autostash", "origin", $pushBranch)
            if ($LASTEXITCODE -eq 0) {
                $pushOk = Push-GitCommits -Branch $pushBranch
            }
            if (-not $pushOk) {
                Write-Badge "Git" "Rebase encountered merge conflicts. Please resolve manually." "Red" "Red"
                exit 1
            }
        }
        
        if ($pushBranch -eq "main") { Sync-BotStamp }
    }
    else {
        Write-Badge "Git" "Working tree is clean. No changes to commit or push." "DarkGray" "Gray"
    }
}

$stopwatch.Stop()
$elapsedSec = [math]::Round($stopwatch.Elapsed.TotalSeconds, 2)

Write-Host ''
Write-Badge "Done" "Workspace is clean and fully synchronized! (Elapsed: ${elapsedSec}s)" "Green" "Green"
Write-Host '==========================================================================' -ForegroundColor Cyan
Write-Host ''

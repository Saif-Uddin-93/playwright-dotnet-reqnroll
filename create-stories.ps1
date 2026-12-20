#Requires -Version 7.0
<#
.SYNOPSIS
    Creates GitHub issues from a CSV file and adds them to a GitHub Project.

.DESCRIPTION
    CSV columns: title, body, labels, assignee
      labels   comma-separated inside the field
      assignee GitHub username (comma-separated for several, @me for yourself).
               Leave blank to leave the issue unassigned. The column is optional.
    Works with PowerShell 7 on macOS, Windows and Linux.

    One-time setup:
      macOS:    brew install gh powershell
      Windows:  winget install GitHub.cli Microsoft.PowerShell
      Then:     gh auth login --git-protocol ssh --web --scopes project

.PARAMETER ProjectTitle
    The exact title of your GitHub Project, as shown at the top of the board.

.PARAMETER CsvPath
    Path to the CSV file. Defaults to stories.csv in the current folder.

.PARAMETER DryRun
    Print what would be created without creating anything.

.EXAMPLE
    pwsh ./create-stories.ps1 "Your Project Title"

.EXAMPLE
    pwsh ./create-stories.ps1 "Your Project Title" other.csv -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$ProjectTitle,

    [Parameter(Position = 1)]
    [string]$CsvPath = "stories.csv",

    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# --- Preflight ---------------------------------------------------------------
if (-not (Test-Path -LiteralPath $CsvPath)) {
    throw "CSV file '$CsvPath' not found."
}

if (-not $DryRun -and -not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "The GitHub CLI (gh) is not installed. macOS: brew install gh. Windows: winget install GitHub.cli."
}

function Split-List([string]$Value) {
    if (-not $Value) { return @() }
    return @($Value -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

# --- Read the CSV ------------------------------------------------------------
$allRows = @(Import-Csv -LiteralPath $CsvPath -Encoding UTF8)
if ($allRows.Count -eq 0) {
    throw "No rows found in '$CsvPath'."
}

$columns = $allRows[0].PSObject.Properties.Name
$missing = @("title", "body") | Where-Object { $columns -notcontains $_ }
if ($missing) {
    throw "CSV is missing column(s): $($missing -join ', ')"
}

$stories = @($allRows | Where-Object { $_.title -and $_.title.Trim() })
if ($stories.Count -eq 0) {
    throw "No stories with a title found in '$CsvPath'."
}

Write-Host ">> Read $($stories.Count) stories from $CsvPath"

# --- Create any labels that don't exist yet ----------------------------------
$wanted = @($stories | ForEach-Object { Split-List $_.labels } | Sort-Object -Unique)

if ($wanted.Count -gt 0) {
    $existing = @()
    if (-not $DryRun) {
        $json = & gh label list --limit 1000 --json name
        if ($LASTEXITCODE -ne 0) { throw "Could not list labels. Run this from inside your repo and check 'gh auth status'." }
        $existing = @(($json | ConvertFrom-Json).name)
    }

    foreach ($label in $wanted) {
        if ($existing -notcontains $label) {
            Write-Host ">> Creating label '$label'"
            if ($DryRun) {
                Write-Host "DRY RUN: gh label create $label"
            }
            else {
                & gh label create $label
                if ($LASTEXITCODE -ne 0) { throw "Failed to create label '$label'." }
            }
        }
    }
}

# --- Create the issues and add them to the project ---------------------------
Write-Host ">> Creating issues and adding them to project '$ProjectTitle'"

$number = 0
foreach ($story in $stories) {
    $number++
    $title = $story.title.Trim()
    $body = [string]$story.body

    $ghArgs = @("issue", "create", "--title", $title, "--project", $ProjectTitle, "--body-file", "-")
    foreach ($label in (Split-List $story.labels)) {
        $ghArgs += @("--label", $label)
    }

    # Blank assignee means the issue stays unassigned
    foreach ($user in (Split-List $story.assignee)) {
        if ($user -ne "@me") { $user = $user.TrimStart("@") }
        $ghArgs += @("--assignee", $user)
    }

    if ($DryRun) {
        Write-Host "DRY RUN: gh $($ghArgs -join ' ')"
        continue
    }

    # The body is piped through stdin so multi-line text survives on every platform
    $body | & gh @ghArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Failed on story $number ('$title'). Stories before it were already created."
    }
}

Write-Host "Done. Open your project board to see the new cards."

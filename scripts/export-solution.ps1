[CmdletBinding()]
param(
    [string]$ConfigPath,
    # Export only this solution (unique name). Default: every solution in the config.
    [string]$Solution
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $ConfigPath) { $ConfigPath = Join-Path $repoRoot 'solution.config.json' }

$config = Get-Content $ConfigPath -Raw | ConvertFrom-Json
$EnvironmentUrl = $config.environment.url
$ProfileName = $config.environment.profileName
$solutions = @($config.solutions)

if ($EnvironmentUrl -like '*CHANGE_ME*' -or $ProfileName -like 'CHANGE_ME*' -or
    ($solutions | Where-Object { $_.name -like 'CHANGE_ME*' -or $_.appShortName -like 'CHANGE_ME*' })) {
    throw "Edit solution.config.json before running."
}

if ($Solution) {
    $solutions = @($solutions | Where-Object { $_.name -eq $Solution })
    if (-not $solutions) { throw "Solution '$Solution' is not listed in solution.config.json." }
}

foreach ($tool in 'pac', 'git') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Required tool '$tool' was not found on PATH. See Prerequisites in README.md."
    }
}

# pac often exits 0 on failure, so check the output as well as the exit code.
function Invoke-Pac {
    $output = & pac @args 2>&1 | ForEach-Object { "$_" }
    $output | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0 -or ($output | Where-Object { $_ -match '^\s*Error:' })) {
        throw "pac $($args -join ' ') failed."
    }
}

# Find an existing pac profile by name, then by environment URL, so one profile can serve many solutions.
function Select-PacProfile {
    $lines = (& pac auth list 2>&1 | ForEach-Object { "$_" })
    $url = $EnvironmentUrl.TrimEnd('/')
    foreach ($line in $lines) {
        if ($line -match '^\s*\*?\s*\[(\d+)\]') {
            $index = $Matches[1]
            if ($line -match [regex]::Escape($ProfileName) -or $line -match [regex]::Escape($url)) {
                Invoke-Pac auth select --index $index
                return
            }
        }
    }
    Write-Host "No pac profile for $url. Creating '$ProfileName' - complete the browser sign-in when prompted."
    Write-Host "If no prompt appears, run 'pac auth create --name $ProfileName --environment $EnvironmentUrl' in a normal terminal first."
    Invoke-Pac auth create --name $ProfileName --environment $EnvironmentUrl
}

Select-PacProfile

New-Item -ItemType Directory -Force (Join-Path $repoRoot 'out') | Out-Null

foreach ($s in $solutions) {
    $name = $s.name
    $solutionDir = Join-Path $repoRoot "solutions\$name"
    $srcDir = Join-Path $solutionDir 'src'
    $canvasDir = Join-Path $solutionDir 'canvas-apps'
    $zip = Join-Path $repoRoot "out\$name.zip"

    Write-Host "== Exporting $name =="
    if (Test-Path $zip) { Remove-Item $zip -Force }
    Invoke-Pac solution export --name $name --path $zip --managed false --overwrite
    if (-not (Test-Path $zip)) { throw "Export of '$name' produced no zip." }
    Invoke-Pac solution unpack --zipfile $zip --folder $srcDir --packagetype Unmanaged --allowDelete

    # Recreate canvas app sources so deleted apps/files don't linger. Folder names keep the app's schema prefix.
    if (Test-Path $canvasDir) { Remove-Item $canvasDir -Recurse -Force }
    Get-ChildItem (Join-Path $srcDir 'CanvasApps') -Filter '*_DocumentUri.msapp' -ErrorAction SilentlyContinue | ForEach-Object {
        $app = $_.Name -replace '_[0-9a-f]+_DocumentUri\.msapp$', ''
        Invoke-Pac canvas unpack --msapp $_.FullName --sources (Join-Path $canvasDir $app)
    }
}

Write-Host "Export complete. Review changes with: git status"
Write-Host "Note: the selected pac profile is now your active profile."

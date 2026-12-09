<#
.SYNOPSIS
  One-time import of the verified source ZIP for Godot prototype 0.7.
.EXAMPLE
  .\scripts\import-v07.ps1 -ArchivePath "C:\Users\You\Downloads\thirteenth_voice_godot_demo_v0.7.zip"
#>
param(
    [Parameter(Mandatory=$true)]
    [string]$ArchivePath
)
$ErrorActionPreference = 'Stop'
$archive = (Resolve-Path $ArchivePath).Path
$repoRoot = (& git rev-parse --show-toplevel).Trim()
if ($LASTEXITCODE -ne 0 -or -not $repoRoot) { throw 'Run this from inside the cloned ThirteenthVoice Git repository.' }
Push-Location $repoRoot
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("thirteenthvoice-" + [Guid]::NewGuid().ToString('N'))
try {
    $dirty = & git status --porcelain
    if ($LASTEXITCODE -ne 0) { throw 'Could not read Git status.' }
    if ($dirty) { throw 'Git working tree is not clean. Commit or stash changes before import.' }
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    Expand-Archive -LiteralPath $archive -DestinationPath $tmp -Force
    $project = Get-ChildItem -Path $tmp -Filter project.godot -File -Recurse | Select-Object -First 1
    if (-not $project) { throw 'The ZIP does not contain project.godot.' }
    $src = $project.Directory.FullName
    foreach ($item in @('project.godot','assets','scenes','scripts','story','tests','reference','BUILD_NOTES.md')) {
        $from = Join-Path $src $item
        if (Test-Path -LiteralPath $from) {
            $target = Join-Path $repoRoot $item
            if ((Get-Item -LiteralPath $from).PSIsContainer) {
                New-Item -ItemType Directory -Path $target -Force | Out-Null
                Get-ChildItem -LiteralPath $from -Force | Copy-Item -Destination $target -Recurse -Force
            } else { Copy-Item -LiteralPath $from -Destination $target -Force }
        }
    }
    & git add -- project.godot assets scenes scripts story tests reference BUILD_NOTES.md
    if ($LASTEXITCODE -ne 0) { throw 'Could not stage project files.' }
    & git commit -m "feat: import initial Godot House Varen v0.7 source and assets"
    if ($LASTEXITCODE -ne 0) { throw 'Commit failed; inspect git status.' }
    & git push
    if ($LASTEXITCODE -ne 0) { throw 'Push failed. Local commit exists; try git push after resolving authorization.' }
    Write-Host 'Godot v0.7 source and assets are now in GitHub. CI is running.' -ForegroundColor Green
} finally {
    Pop-Location
    if (Test-Path $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}

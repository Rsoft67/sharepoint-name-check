<#
.SYNOPSIS
  Reads a list of files and says what SharePoint or OneDrive will refuse, with one action per cause.
.DESCRIPTION
  One bad folder name makes every file below it fail. The script gives one line for the folder,
  not one line per file. It proposes a new name only when that name is free in the same folder;
  otherwise it asks. It reads a list and renames nothing.
.EXAMPLE
  .\Get-NameIssue.ps1 -Path shares.csv -Library 'sites/Finance/Shared Documents' | Format-Table -Wrap
.EXAMPLE
  .\Get-NameIssue.ps1 -Path shares.csv -MaxPath 260    # when an older version accepts shorter paths
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,      # CSV with a column RelativePath, separator /
    [string]$Library = '',                    # site and library: they count in the length
    [int]$MaxPath = 400
)
Set-StrictMode -Version 2
$reserved = '^(CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])$'

function Get-Fix([string]$Name, [bool]$AtRoot) {
    # Returns the reason and the proposed name; an empty name means "do not copy this file".
    if ($Name -like '~$*') { return 'temporary Office file', '' }
    if ($Name -in 'desktop.ini', '.lock', '.ds_store') { return 'file of the computer, not a document', '' }
    $new = $Name; $why = @()
    if ($new -match '["*:<>?\\|]') { $why += 'forbidden character'; $new = $new -replace '["*:<>?\\|]', '-' }
    if ($new -ne $new.Trim()) { $why += 'space at the start or the end'; $new = $new.Trim() }
    if ($new -match '_vti_') { $why += '_vti_ in the name'; $new = $new -replace '_vti_', '-vti-' }
    if ($new -match $reserved -or ($AtRoot -and $new -eq 'forms')) { $why += 'reserved name'; $new += '_' }
    if ($new.Length -gt 255) { $why += 'name over 255 characters'; $e = [IO.Path]::GetExtension($new); $new = $new.Substring(0, 255 - $e.Length).TrimEnd() + $e }
    return ($why -join ', '), $new
}

# Every folder and file, once, with the names already used in each folder
$items = @{}; $used = @{}
foreach ($r in Import-Csv -Path $Path -Encoding UTF8) {
    $parts = $r.RelativePath.Split('/'); $parent = ''
    foreach ($p in $parts) {
        $full = if ($parent) { "$parent/$p" } else { $p }
        $isFolder = $full.Length -lt $r.RelativePath.Length
        if (-not $items.ContainsKey($full)) {
            $items[$full] = [pscustomobject]@{ Parent = $parent; Name = $p; Below = [int]$isFolder }
            $used["$parent/$p".ToLowerInvariant()] = 1
        } elseif ($isFolder) { $items[$full].Below++ }
        $parent = $full
    }
}

$clean = @{ '' = '' }      # old path -> path after the proposed names
$long = @{}
foreach ($full in $items.Keys | Sort-Object { $_.Split('/').Count }, { $_ }) {
    $i = $items[$full]
    if (-not $clean.ContainsKey($i.Parent)) { continue }
    $why, $new = Get-Fix $i.Name ($i.Parent -eq '')
    if ($why -and -not $new) {
        [pscustomobject]@{ Action = 'Leave out'; Item = $full; Reason = $why; NewName = ''; FilesBelow = $i.Below }
        continue
    }
    if ($why) {
        $key = "$($i.Parent)/$new".ToLowerInvariant()
        $action = if ($used.ContainsKey($key)) { 'Ask' } else { 'Rename' }
        $shown = $new; if ($action -eq 'Ask') { $why += "; '$new' already exists here"; $shown = '' }
        $used[$key] = 1
        [pscustomobject]@{ Action = $action; Item = $full; Reason = $why; NewName = $shown; FilesBelow = $i.Below }
    }
    $clean[$full] = if ($i.Parent) { "$($clean[$i.Parent])/$new" } else { $new }
    $over = $Library.Trim('/').Length + 1 + $clean[$full].Length - $MaxPath
    if ($over -gt 0 -and $i.Below -eq 0) {
        if (-not $long.ContainsKey($i.Parent)) { $long[$i.Parent] = @{ Over = 0; Count = 0 } }
        $long[$i.Parent].Count++; $long[$i.Parent].Over = [math]::Max($long[$i.Parent].Over, $over)
    }
}
foreach ($f in $long.Keys | Sort-Object) {
    [pscustomobject]@{ Action = 'Shorten'; Item = $f; Reason = "path over $MaxPath characters: remove at least $($long[$f].Over)"; NewName = ''; FilesBelow = $long[$f].Count }
}

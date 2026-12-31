# 60 INVENTED shares of 3,000 files. Lines to read before and after, then every proposed name is applied and checked again.
$r = New-Object System.Random 5; $tmp = Join-Path $env:TEMP 'names_trial.csv'
$words = 'Budget', 'Projects', 'Contracts', 'Minutes', 'Offers', 'Photos', 'Archive', 'Clients', 'Training', 'Reports', 'Orders', 'Plans'
$bad = '["*:<>?\\|]|^ | $|_vti_'
function New-Name([double]$Rate) {
    $n = $words[$r.Next(12)] + ' ' + $r.Next(1, 60)
    if ($r.NextDouble() -lt $Rate) { switch ($r.Next(4)) { 0 { $n = $n.Replace(' ', ': ') } 1 { $n += '?' } 2 { $n += ' ' } 3 { $n = ' ' + $n } } }
    $n
}
$sum = [ordered]@{ files = 0; filesRefused = 0; lines = 0; rename = 0; ask = 0; stillBad = 0; lost = 0 }
foreach ($s in 1..60) {
    $dirs = New-Object System.Collections.ArrayList; [void]$dirs.Add((New-Name .02))
    while ($dirs.Count -lt 250) { $d = New-Name .02; if ($r.Next(10)) { $d = $dirs[$r.Next($dirs.Count)] + '/' + $d }; [void]$dirs.Add($d) }
    $set = @{}; while ($set.Count -lt 3000) { $set[$dirs[$r.Next(250)] + '/' + (New-Name .01) + '.docx'] = 1 }
    $files = @($set.Keys)
    $files | ForEach-Object { [pscustomobject]@{ RelativePath = $_ } } | Export-Csv $tmp -NoTypeInformation -Encoding UTF8
    $out = @(& "$PSScriptRoot\Get-NameIssue.ps1" -Path $tmp)
    $new = @{}; $ask = @{}
    foreach ($o in $out) { if ($o.Action -eq 'Rename') { $new[$o.Item.ToLowerInvariant()] = $o.NewName } elseif ($o.Action -eq 'Ask') { $ask[$o.Item.ToLowerInvariant()] = 1 } }
    $seen = @{}
    foreach ($f in $files) {
        $old = ''; $res = @(); $left = $false; $wrong = $false
        foreach ($p in $f.Split('/')) {
            if ($p -match $bad) { $wrong = $true }
            $old = if ($old) { "$old/$p" } else { $p }; $k = $old.ToLowerInvariant()
            if ($ask[$k]) { $left = $true }
            $q = if ($new.ContainsKey($k)) { $new[$k] } else { $p }
            if ($q -match $bad -and -not $ask[$k]) { $sum.stillBad++ }
            $res += $q
        }
        if ($wrong) { $sum.filesRefused++ }
        $t = ($res -join '/').ToLowerInvariant(); if ($seen[$t] -and -not $left) { $sum.lost++ }; $seen[$t] = 1
    }
    $sum.files += $files.Count; $sum.lines += $out.Count
    $sum.rename += @($out | Where-Object Action -eq 'Rename').Count; $sum.ask += @($out | Where-Object Action -eq 'Ask').Count
}
Remove-Item $tmp; [pscustomobject]$sum | Format-List

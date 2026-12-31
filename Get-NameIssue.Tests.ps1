$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Describe 'Get-NameIssue' {
    $out = @(& "$here\Get-NameIssue.ps1" -Path "$here\shares.csv")
    It 'writes one line for a bad folder, not one per file' {
        $l = @($out | Where-Object { $_.Item -like '*Q1*' }); $l.Count | Should Be 1
        $l[0].NewName | Should Be 'Q1- forecast'; $l[0].FilesBelow | Should Be 3
    }
    It 'asks when the corrected name is already taken' {
        ($out | Where-Object { $_.Item -eq 'Budget 2026/offer?.docx' }).Action | Should Be 'Ask'
        ($out | Where-Object { $_.Item -eq 'Projects ' }).Action | Should Be 'Ask'
    }
    It 'accepts # and %, and refuses "Forms" only at the root' {
        @($out | Where-Object { $_.Item -like '*C#*' -or $_.Item -eq 'Projects/Forms' }).Count | Should Be 0
        ($out | Where-Object { $_.Item -eq 'Forms' }).NewName | Should Be 'Forms_'
    }
    It 'counts the site and the library in the length' {
        $t = Join-Path $env:TEMP 'names_test.csv'; $f = ('a' * 200) + '/' + ('b' * 190) + '.txt'
        [pscustomobject]@{ RelativePath = $f } | Export-Csv $t -NoTypeInformation -Encoding UTF8
        @(& "$here\Get-NameIssue.ps1" -Path $t).Count | Should Be 0
        $l = @(& "$here\Get-NameIssue.ps1" -Path $t -Library 'sites/Finance/Shared Documents'); Remove-Item $t
        $l[0].Action | Should Be 'Shorten'; $l[0].Reason | Should Match 'at least 26'
    }
}

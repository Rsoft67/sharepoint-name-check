# sharepoint-name-check

A PowerShell script that reads a list of files and says, before they are copied to SharePoint or OneDrive, which names will be refused. It writes **one line per cause**, not one line per file.

```powershell
.\Get-NameIssue.ps1 -Path shares.csv | Format-Table -Wrap

Action    Item                     Reason                                           NewName      FilesBelow
------    ----                     ------                                           -------      ----------
Rename    Forms                    reserved name                                    Forms_                1
Ask       'Projects '              space at the start or the end; 'Projects' already exists here          1
Leave out Budget 2026/~$total.xlsx temporary Office file                                                  0
Ask       Budget 2026/offer?.docx  forbidden character; 'offer-.docx' already exists here                 0
Rename    Budget 2026/Q1: forecast forbidden character                              Q1- forecast          3
```

Two things it takes care of:

- one bad folder name makes every file below it fail. The script gives one line for the folder;
- a corrected name can already exist in the same folder. The script then writes `Ask` and proposes nothing, so that no file replaces another.

It also adds the site and the library to the length of the path (400 characters at most in Microsoft 365), and groups the paths that are too long by folder. The limit is a parameter.

The rules come from Microsoft's page "Restrictions and limitations in OneDrive and SharePoint", read on 31 December 2026.

It reads a list. It does not connect to SharePoint and renames nothing.

## Trial

60 **invented** shares of 3,000 files, with bad names planted at random (`.\Measure-Trial.ps1`): 18,139 files of 180,000 would be refused. The script writes 1,608 lines: 1,602 new names and 6 questions. When the new names are applied, no forbidden name is left and no file takes the name of another one.

The number of bad names is my choice. On a real share, the gain depends on where they are: high in the tree or on single files. Long paths and reserved names are covered by the tests, not by this trial.

## Limits

- Never tried on the share of a real company.
- Blocked file types, permissions and links between files are not checked. A renamed Excel file can break a link in another file.

`Invoke-Pester` runs the 4 tests (Windows PowerShell 5.1, Pester 3.4).

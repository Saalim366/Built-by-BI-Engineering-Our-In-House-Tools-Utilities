#requires -Version 5.1
<#
.SYNOPSIS
Read-only audit of the SEC-309 temporary export guard on RDL drill-through links.
# Handles SUBST drives, VB trailing comments and incomplete directory scans.

.DESCRIPTION
Recursively scans RDL files and inspects drill-through actions that forward
pConnectionString or pHostConnectionString. Reports whether the drill-through
ReportName expression is a recognized IIF/If that returns Nothing for all five
export renderers: EXCEL, EXCELOPENXML, PDF, WORD and WORDOPENXML.

This is a CONSERVATIVE static check. VB apostrophe comments outside quoted strings
are ignored, so old expressions commented out after a valid fix do not cause
false REVIEW results. Other expression shapes remain REVIEW.
A PASS_STATIC result means only that this temporary ReportName condition is
present. It does NOT remove credentials from report parameters, protect HTML,
or satisfy the permanent SEC-309 acceptance criteria.

Outputs affected reports/actions only, plus scan summary and errors. The input
RDLs are never modified. No Excel COM, modules, or network access is used.

.EXAMPLE
.\Test-SEC309TemporaryFix_v4.ps1
.EXAMPLE
.\Test-SEC309TemporaryFix_v4.ps1 -RootFolder 'C:\Users\Saalim.Wani\Documents\SEC309_Affected_RDLs_ByCompany_20261109_170904'
.EXAMPLE
.\Test-SEC309TemporaryFix_v4.ps1 -InputCsv '.\RDL__Sec_Issue_Saalim.csv'
.EXAMPLE
.\Test-SEC309TemporaryFix_v4.ps1 -RootFolder 'C:\Users\Saalim.Wani\Documents\reporting-catalog' -CompanyCsv '.\RDL__Sec_Issue_Saalim.csv'
.EXAMPLE
.\Test-SEC309TemporaryFix_v4.ps1 -SelfTest
.EXAMPLE
# Run while inside the fixed reports folder (company folders named Name (GUID))
.\Test-SEC309TemporaryFix_v4.ps1 -RootFolder '.' -OutputFolder '.'
#>
[CmdletBinding()]
param(
    [string]$RootFolder = "$env:USERPROFILE\Documents\reporting-catalog",
    [string]$OutputFolder = "$env:USERPROFILE\Documents",
    [string]$CompanyCsv = '',
    [string]$InputCsv = '',
    [switch]$SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq

$requiredFormats = @('EXCEL', 'EXCELOPENXML', 'PDF', 'WORD', 'WORDOPENXML')
$formatLabels = @{
    EXCEL = 'XLS'; EXCELOPENXML = 'XLSX'; PDF = 'PDF'
    WORD = 'DOC'; WORDOPENXML = 'DOCX'
}

function Split-IifArguments {
    param([string]$Body)
    $parts = New-Object 'System.Collections.Generic.List[string]'
    $depth = 0
    $inString = $false
    $start = 0

    for ($i = 0; $i -lt $Body.Length; $i++) {
        $ch = $Body[$i]
        if ($ch -eq '"') {
            if ($inString -and $i + 1 -lt $Body.Length -and $Body[$i + 1] -eq '"') {
                $i++ # escaped double quote within a VB string
                continue
            }
            $inString = -not $inString
            continue
        }
        if ($inString) { continue }
        if ($ch -eq '(') { $depth++; continue }
        if ($ch -eq ')') {
            $depth--
            if ($depth -lt 0) { return @() }
            continue
        }
        if ($ch -eq ',' -and $depth -eq 0) {
            $parts.Add($Body.Substring($start, $i - $start).Trim())
            $start = $i + 1
        }
    }
    if ($inString -or $depth -ne 0) { return @() }
    $parts.Add($Body.Substring($start).Trim())
    return $parts.ToArray()
}

# Strip VB comment text beginning with apostrophe OUTSIDE double-quoted strings.
# Keep apostrophes within names such as "O'Brien Detail" and escaped VB quotes ("").
# Respect end-of-line: code on later lines is still parsed and cannot be hidden.
function Remove-VbLineComments {
    param([AllowNull()][string]$Expression)
    if ([string]::IsNullOrEmpty($Expression)) {
        return [pscustomobject]@{ Text = ''; HadComment = $false }
    }
    $builder = New-Object System.Text.StringBuilder
    $inString = $false
    $inComment = $false
    $hadComment = $false

    for ($i = 0; $i -lt $Expression.Length; $i++) {
        $ch = $Expression[$i]
        if ($inComment) {
            if ($ch -eq "`r" -or $ch -eq "`n") {
                $inComment = $false
                [void]$builder.Append($ch)
            }
            continue
        }
        if ($ch -eq '"') {
            if ($inString -and $i + 1 -lt $Expression.Length -and $Expression[$i + 1] -eq '"') {
                [void]$builder.Append('""')
                $i++
                continue
            }
            $inString = -not $inString
            [void]$builder.Append($ch)
            continue
        }
        if (-not $inString -and $ch -eq "'") {
            $inComment = $true
            $hadComment = $true
            continue
        }
        [void]$builder.Append($ch)
    }
    return [pscustomobject]@{ Text = $builder.ToString().Trim(); HadComment = $hadComment }
}

function Test-ReportNameGuard {
    param([string]$Expression)

    $emptyResult = [pscustomobject]@{
        Status = 'REVIEW'; ProtectedFormats = ''; MissingFormats = 'UNKNOWN'
        TargetReport = ''; Reason = 'Unrecognized ReportName expression'
        CommentIgnored = $false
    }
    if ([string]::IsNullOrWhiteSpace($Expression)) {
        $emptyResult.Status = 'NEEDS_FIX'
        $emptyResult.MissingFormats = 'XLS, XLSX, PDF, DOC, DOCX'
        $emptyResult.Reason = 'No ReportName expression'
        return $emptyResult
    }

    $clean = Remove-VbLineComments -Expression $Expression
    $emptyResult.CommentIgnored = $clean.HadComment
    $expr = $clean.Text
    if ([string]::IsNullOrWhiteSpace($expr)) {
        $emptyResult.Reason = 'Expression is empty after removing VB comments'
        return $emptyResult
    }
    if ($expr -notmatch '^=') {
        $emptyResult.Status = 'NEEDS_FIX'
        $emptyResult.MissingFormats = 'XLS, XLSX, PDF, DOC, DOCX'
        if ($expr -match '(?i)password|user\s*id|data\s*source|connectionstring') {
            $emptyResult.TargetReport = '<redacted>'
        } else {
            $emptyResult.TargetReport = $expr
        }
        $emptyResult.Reason = 'Literal target with no export-format guard'
        return $emptyResult
    }

    $iifStart = [regex]::Match($expr, '(?is)^=\s*(?:IIF|If)\s*\(')
    if (-not $iifStart.Success -or -not $expr.EndsWith(')')) {
        $emptyResult.Reason = 'Not a recognized IIF/If expression; inspect manually'
        return $emptyResult
    }
    $inner = $expr.Substring($iifStart.Length, $expr.Length - $iifStart.Length - 1)
    $arguments = @(Split-IifArguments -Body $inner)
    if ($arguments.Count -ne 3) {
        $emptyResult.Reason = 'Cannot safely parse IIF/If arguments'
        return $emptyResult
    }
    if ($arguments[1].Trim() -notmatch '(?i)^Nothing$') {
        $emptyResult.Reason = 'IIF/If true branch does not return Nothing'
        return $emptyResult
    }

    # Accept only positive OR/OrElse equality tests against RenderFormat.Name.
    # Unknown operators/conditions are REVIEW, never marked protected.
    $tokens = [regex]::Split($arguments[0], '(?i)\s+OR(?:ELSE)?\s+')
    if ($tokens.Count -eq 0) { return $emptyResult }
    $protected = @{}
    foreach ($token in $tokens) {
        $part = $token.Trim().Trim([char[]]@('(', ')', ' '))
        $forward = [regex]::Match($part, '(?i)^Globals\s*!\s*RenderFormat\s*\.\s*Name\s*=\s*"([A-Z0-9_]+)"$')
        $reverse = [regex]::Match($part, '(?i)^"([A-Z0-9_]+)"\s*=\s*Globals\s*!\s*RenderFormat\s*\.\s*Name$')
        if ($forward.Success) { $format = $forward.Groups[1].Value.ToUpperInvariant() }
        elseif ($reverse.Success) { $format = $reverse.Groups[1].Value.ToUpperInvariant() }
        else {
            $emptyResult.Reason = 'IIF/If condition contains an unrecognized test/operator'
            return $emptyResult
        }
        $protected[$format] = $true
    }

    $covered = @($requiredFormats | Where-Object { $protected.ContainsKey($_) })
    $missing = @($requiredFormats | Where-Object { -not $protected.ContainsKey($_) })
    $emptyResult.ProtectedFormats = (@($covered | ForEach-Object { $formatLabels[$_] }) -join ', ')
    $emptyResult.MissingFormats = (@($missing | ForEach-Object { $formatLabels[$_] }) -join ', ')
    $emptyResult.Status = if ($missing.Count -eq 0) { 'PASS_STATIC' } else { 'NEEDS_FIX' }
    $emptyResult.Reason = if ($missing.Count -eq 0) {
        'Recognized IIF/If returning Nothing for all five export formats'
    } else { 'Export guard does not cover every required format' }
    if ($arguments[2] -match '^"(.*)"$') { $emptyResult.TargetReport = $Matches[1] }
    else { $emptyResult.TargetReport = '<dynamic target>' }
    if ($emptyResult.CommentIgnored) { $emptyResult.Reason += ' (VB comment ignored)' }
    return $emptyResult
}

function Get-XmlElementText {
    param($Node, [string]$Name)
    if ($null -eq $Node) { return '' }
    foreach ($child in $Node.Elements()) {
        if ($child.Name.LocalName -eq $Name) { return [string]$child.Value }
    }
    return ''
}

function Get-XmlNameAttribute {
    param($Node)
    if ($null -eq $Node) { return '' }
    $attr = $Node.Attribute([System.Xml.Linq.XName]::Get('Name'))
    if ($null -ne $attr) { return [string]$attr.Value }
    return ''
}

function Get-ReportItem {
    param($Drillthrough)
    foreach ($ancestor in $Drillthrough.Ancestors()) {
        if ($ancestor.Name.LocalName -in @('Textbox', 'Image', 'Chart', 'Map', 'GaugePanel', 'Rectangle', 'Tablix')) {
            $name = Get-XmlNameAttribute $ancestor
            if ($name) { return [pscustomobject]@{ Name = $name; Type = $ancestor.Name.LocalName } }
        }
    }
    return [pscustomobject]@{ Name = '<unknown>'; Type = '<unknown>' }
}

function Get-CompanyInfo {
    param([string]$FullPath)
    $id = ''
    $name = ''
    $parts = $FullPath -split '[\\/]'

    # Original reporting catalog: custom-templates\<GUID>\<ReportName>\file.rdl
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        if ($parts[$i] -match '^(?i:custom-templates|CustomTemplates)$' -and
            $parts[$i + 1] -match '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$') {
            $id = $parts[$i + 1].ToLowerInvariant()
            break
        }
    }

    # Fixed archive: <Company Name> (<GUID>)\<file.rdl>
    # Company folder might be under one or several enclosing directories.
    for ($i = $parts.Length - 2; $i -ge 0; $i--) {
        if ($parts[$i] -match '^(.+?)\s+\(([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})\)$') {
            if (-not $id) { $id = $Matches[2].ToLowerInvariant() }
            $name = $Matches[1].Trim()
            break
        }
    }

    if (-not $name -and $id -and $script:CompanyNames.ContainsKey($id)) {
        $name = $script:CompanyNames[$id]
    }
    if (-not $name -and $script:CopyMode -and $script:RootResolved -and
        $FullPath.StartsWith($script:RootResolved, [System.StringComparison]::OrdinalIgnoreCase)) {
        $rel = $FullPath.Substring($script:RootResolved.Length).TrimStart([char[]]@('\', '/'))
        $segments = $rel -split '[\\/]'
        if ($segments.Length -gt 1) { $name = $segments[0] }
    }
    return [pscustomobject]@{ CompanyID = $id; CompanyName = $name }
}

if ($SelfTest) {
    $ok = '=IIF(Globals!RenderFormat.Name = "EXCEL" OR Globals!RenderFormat.Name = "EXCELOPENXML" OR Globals!RenderFormat.Name = "PDF" OR Globals!RenderFormat.Name = "WORD" OR Globals!RenderFormat.Name = "WORDOPENXML", Nothing, "Work In Progress(dd) Detail")'
    $partial = '=IIF(Globals!RenderFormat.Name="EXCEL" OR Globals!RenderFormat.Name="EXCELOPENXML",Nothing,"Percentage Billed Details")'
    # Textbox277 contains a complete fix followed by an apostrophe-commented old IIF.
    $commentedFix = $ok + ' ' + [char]39 + 'IIF(Globals!RenderFormat.Name="EXCEL",Nothing,IIF(True,"old","route"))'
    $literalApostrophe = $ok.Replace('Work In Progress(dd) Detail', "O'Brien Detail")
    $fakeGuardInComment = $partial + ' ' + [char]39 + ' PDF WORD WORDOPENXML'
    $nestedTarget = $ok.Replace('"Work In Progress(dd) Detail"', 'IIF(Parameters!UseClass.Value, "DetailClass", "Detail")')
    $alternateIf = $ok.Replace('=IIF(', '=If(')
    $checks = @(
        @{ Name='All five'; Expression=$ok; Expect='PASS_STATIC'; Comment=$false },
        @{ Name='Textbox277 trailing old IIF'; Expression=$commentedFix; Expect='PASS_STATIC'; Comment=$true },
        @{ Name='Apostrophe within report title'; Expression=$literalApostrophe; Expect='PASS_STATIC'; Comment=$false },
        @{ Name='Nested dynamic target'; Expression=$nestedTarget; Expect='PASS_STATIC'; Comment=$false },
        @{ Name='VB If expression'; Expression=$alternateIf; Expect='PASS_STATIC'; Comment=$false },
        @{ Name='Excel only'; Expression=$partial; Expect='NEEDS_FIX'; Comment=$false },
        @{ Name='Missing formats in comment'; Expression=$fakeGuardInComment; Expect='NEEDS_FIX'; Comment=$true },
        @{ Name='No guard'; Expression='Percentage Billed Details'; Expect='NEEDS_FIX'; Comment=$false },
        @{ Name='Complex expression'; Expression='=Switch(True,"Target")'; Expect='REVIEW'; Comment=$false },
        @{ Name='Additional AND condition'; Expression='=IIF((Globals!RenderFormat.Name="EXCEL" OR Globals!RenderFormat.Name="EXCELOPENXML" OR Globals!RenderFormat.Name="PDF" OR Globals!RenderFormat.Name="WORD" OR Globals!RenderFormat.Name="WORDOPENXML") AND FALSE, Nothing, "Target")'; Expect='REVIEW'; Comment=$false }
    )
    foreach ($check in $checks) {
        $actual = Test-ReportNameGuard -Expression $check.Expression
        if ($actual.Status -ne $check.Expect -or [bool]$actual.CommentIgnored -ne [bool]$check.Comment) {
            throw "Self-test $($check.Name) failed: expected $($check.Expect) / comment $($check.Comment), got $($actual.Status) / comment $($actual.CommentIgnored)"
        }
        Write-Host "PASS: $($check.Name) -> $($actual.Status)"
    }
    return
}

if (-not $InputCsv -and -not (Test-Path -LiteralPath $RootFolder)) {
    throw "Input folder/file not found: $RootFolder"
}
$script:RootResolved = ''
if (Test-Path -LiteralPath $RootFolder) {
    $resolved = (Resolve-Path -LiteralPath $RootFolder).Path
    # Preserve R:\ instead of trimming to R: (which means the current directory on R:).
    if ($resolved -match '^[A-Za-z]:\\$') {
        $script:RootResolved = $resolved
    } else {
        $script:RootResolved = $resolved.TrimEnd([char[]]@('\', '/'))
    }
}
$script:CopyMode = [bool]($script:RootResolved -and (Split-Path $script:RootResolved -Leaf) -match '(?i)^(SEC309_Affected_RDLs_ByCompany|Drillthrough-Reports-By-Company-Fixed)')
if ($InputCsv) {
    if (-not (Test-Path -LiteralPath $InputCsv -PathType Leaf)) { throw "Input CSV not found: $InputCsv" }
    if (-not $CompanyCsv) { $CompanyCsv = $InputCsv }
}
if (-not (Test-Path -LiteralPath $OutputFolder -PathType Container)) {
    [void](New-Item -ItemType Directory -Path $OutputFolder -Force)
}
$script:CompanyNames = @{}
if (-not $CompanyCsv) {
    foreach ($candidate in @(
        (Join-Path (Get-Location).Path 'RDL__Sec_Issue_Saalim.csv'),
        (Join-Path "$env:USERPROFILE\Documents" 'RDL__Sec_Issue_Saalim.csv')
    )) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $CompanyCsv = $candidate; break }
    }
}
if ($CompanyCsv) {
    if (-not (Test-Path -LiteralPath $CompanyCsv -PathType Leaf)) { throw "Company lookup CSV not found: $CompanyCsv" }
    $mappingRows = @(Import-Csv -LiteralPath $CompanyCsv)
    foreach ($mapRow in $mappingRows) {
        $guid = ([string]$mapRow.CompanyID).Trim().Trim([char[]]@('{', '}')).ToLowerInvariant()
        $companyName = ([string]$mapRow.CompanyName).Trim()
        if ($guid -and $companyName -and -not $script:CompanyNames.ContainsKey($guid)) {
            $script:CompanyNames[$guid] = $companyName
        }
    }
    Write-Host ("Company lookup loaded: {0} IDs from {1}" -f $script:CompanyNames.Count, $CompanyCsv)
}

$script:FilesChecked = 0
$script:CandidatesParsed = 0
$script:ActionRows = New-Object 'System.Collections.Generic.List[object]'
$script:ReportRows = New-Object 'System.Collections.Generic.List[object]'
$script:Errors = New-Object 'System.Collections.Generic.List[object]'

function Scan-Rdl {
    param([System.IO.FileInfo]$File)
    $script:FilesChecked++
    if ($script:FilesChecked % 250 -eq 0) {
        $message = "Checked $($script:FilesChecked) | XML candidates $($script:CandidatesParsed) | Affected reports $($script:ReportRows.Count)"
        Write-Progress -Activity 'SEC-309 temporary fix verification' -Status $message
        Write-Host $message
    }
    try {
        $raw = [System.IO.File]::ReadAllText($File.FullName)
        if ($raw -notmatch '(?i)Drillthrough' -or $raw -notmatch '(?i)p(?:Host)?ConnectionString') { return }
        $script:CandidatesParsed++

        $settings = New-Object System.Xml.XmlReaderSettings
        $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $reader = [System.Xml.XmlReader]::Create(([System.IO.StringReader]::new($raw)), $settings)
        try { $doc = [System.Xml.Linq.XDocument]::Load($reader, [System.Xml.Linq.LoadOptions]::SetLineInfo) }
        finally { $reader.Close() }

        $company = Get-CompanyInfo $File.FullName
        $fileActions = New-Object 'System.Collections.Generic.List[object]'
        foreach ($drill in $doc.Descendants()) {
            if ($drill.Name.LocalName -ne 'Drillthrough') { continue }
            $sensitiveParams = New-Object 'System.Collections.Generic.List[string]'
            foreach ($map in $drill.Descendants()) {
                if ($map.Name.LocalName -ne 'Parameter') { continue }
                if ($null -eq $map.Parent -or $map.Parent.Name.LocalName -ne 'Parameters') { continue }
                $dest = Get-XmlNameAttribute $map
                $source = Get-XmlElementText $map 'Value'
                if ($dest -match '^(?i:pConnectionString|pHostConnectionString)$') {
                    $sensitiveParams.Add($dest)
                }
                elseif ($source -match '(?i)Parameters\s*!\s*(pConnectionString|pHostConnectionString)\b') {
                    $sensitiveParams.Add("$dest <= $($Matches[1])")
                }
            }
            if ($sensitiveParams.Count -eq 0) { continue }

            $item = Get-ReportItem $drill
            $reportName = Get-XmlElementText $drill 'ReportName'
            $guard = Test-ReportNameGuard -Expression $reportName
            $xmlLine = 0
            $lineInfo = $drill -as [System.Xml.IXmlLineInfo]
            if ($null -ne $lineInfo) { $xmlLine = $lineInfo.LineNumber }
            $record = [pscustomobject][ordered]@{
                CompanyID = $company.CompanyID
                CompanyName = $company.CompanyName
                FileName = $File.Name
                ReportItem = $item.Name
                ItemType = $item.Type
                TargetReport = $guard.TargetReport
                ConnectionMappings = (@($sensitiveParams | Sort-Object -Unique) -join ', ')
                ProtectedFormats = $guard.ProtectedFormats
                MissingFormats = $guard.MissingFormats
                Status = $guard.Status
                Reason = $guard.Reason
                CommentIgnored = $guard.CommentIgnored
                XMLLine = $xmlLine
                FullPath = $File.FullName
            }
            $fileActions.Add($record)
            $script:ActionRows.Add($record)
        }
        if ($fileActions.Count -eq 0) { return }

        $needFix = @($fileActions | Where-Object { $_.Status -eq 'NEEDS_FIX' }).Count
        $review = @($fileActions | Where-Object { $_.Status -eq 'REVIEW' }).Count
        $pass = @($fileActions | Where-Object { $_.Status -eq 'PASS_STATIC' }).Count
        $overall = if ($needFix -gt 0) { 'NEEDS_FIX' }
                   elseif ($review -gt 0) { 'REVIEW' }
                   else { 'PASS_STATIC' }
        $items = @($fileActions | ForEach-Object { $_.ReportItem } | Sort-Object -Unique)
        $reviewItems = @($fileActions | Where-Object { $_.Status -eq 'REVIEW' } | ForEach-Object { $_.ReportItem } | Sort-Object -Unique)
        $fixItems = @($fileActions | Where-Object { $_.Status -eq 'NEEDS_FIX' } | ForEach-Object { $_.ReportItem } | Sort-Object -Unique)
        $commentItems = @($fileActions | Where-Object { $_.CommentIgnored } | ForEach-Object { $_.ReportItem } | Sort-Object -Unique)
        $missing = @($fileActions | ForEach-Object { $_.MissingFormats -split ',\s*' } | Where-Object { $_ -and $_ -ne 'UNKNOWN' } | Sort-Object -Unique)
        if ($review -gt 0) { $missing += 'UNKNOWN' }
        $script:ReportRows.Add([pscustomobject][ordered]@{
            CompanyID = $company.CompanyID
            CompanyName = $company.CompanyName
            FileName = $File.Name
            AffectedActions = $fileActions.Count
            PassStatic = $pass
            NeedsFix = $needFix
            ManualReview = $review
            AffectedTextboxes = ($items -join ', ')
            ReviewTextboxes = ($reviewItems -join ', ')
            NeedsFixTextboxes = ($fixItems -join ', ')
            CommentIgnoredTextboxes = ($commentItems -join ', ')
            MissingFormats = ($missing -join ', ')
            Status = $overall
            FullPath = $File.FullName
        })
    }
    catch {
        $script:Errors.Add([pscustomobject]@{ FileName = $File.Name; FullPath = $File.FullName; Error = $_.Exception.Message })
    }
}

if ($InputCsv) {
    Write-Host "Input CSV: $InputCsv (only listed FullPath files will be checked)"
    $seenPaths = @{}
    $csvRows = @(Import-Csv -LiteralPath $InputCsv)
    if ($csvRows.Count -gt 0 -and -not ($csvRows[0].PSObject.Properties.Name -contains 'FullPath')) {
        throw 'Input CSV must contain a FullPath column.'
    }
    foreach ($row in $csvRows) {
        $src = ([string]$row.FullPath).Trim()
        if (-not $src) { continue }
        $key = $src.ToLowerInvariant()
        if ($seenPaths.ContainsKey($key)) { continue }
        $seenPaths[$key] = $true
        if (-not (Test-Path -LiteralPath $src -PathType Leaf)) {
            $script:Errors.Add([pscustomobject]@{ FileName = (Split-Path $src -Leaf); FullPath = $src; Error = 'Source file not found' })
            continue
        }
        Scan-Rdl (Get-Item -LiteralPath $src)
    }
}
else {
    Write-Host "Input:  $($script:RootResolved)"
    Write-Host 'Checking RDLs recursively (affected drill-throughs only will be output).'
    if (Test-Path -LiteralPath $script:RootResolved -PathType Leaf) {
        $oneFile = Get-Item -LiteralPath $script:RootResolved
        if ($oneFile.Extension -ne '.rdl') { throw 'Single-file input must be an .rdl file.' }
        Scan-Rdl $oneFile
    }
    else {
        # A single inaccessible/too-long directory must not throw away all audit output.
        # Any enumeration failure is logged and makes the overall scan INCOMPLETE.
        $enumerationErrors = @()
        try {
            Get-ChildItem -LiteralPath $script:RootResolved -Filter '*.rdl' -File -Recurse `
                -ErrorAction Continue -ErrorVariable +enumerationErrors |
                ForEach-Object { Scan-Rdl $_ }
        }
        catch {
            $enumerationErrors += $_
        }
        foreach ($entry in $enumerationErrors) {
            $location = $script:RootResolved
            if ($null -ne $entry.TargetObject -and [string]$entry.TargetObject) {
                $location = [string]$entry.TargetObject
            }
            $script:Errors.Add([pscustomobject]@{
                FileName = '<directory enumeration>'
                FullPath = $location
                Error = ([string]$entry.Exception.Message)
            })
        }
    }
}
Write-Progress -Activity 'SEC-309 temporary fix verification' -Completed

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$prefix = Join-Path $OutputFolder "SEC309_TempFix_Check_$stamp"
$reportCsv = "${prefix}_AffectedReports.csv"
$actionCsv = "${prefix}_AffectedActions.csv"
$errorCsv = "${prefix}_Errors.csv"
$summaryTxt = "${prefix}_Summary.txt"

if ($script:ReportRows.Count -gt 0) {
    $script:ReportRows | Export-Csv -LiteralPath $reportCsv -NoTypeInformation -Encoding UTF8
} else {
    'CompanyID,CompanyName,FileName,AffectedActions,PassStatic,NeedsFix,ManualReview,AffectedTextboxes,ReviewTextboxes,NeedsFixTextboxes,CommentIgnoredTextboxes,MissingFormats,Status,FullPath' |
        Set-Content -LiteralPath $reportCsv -Encoding UTF8
}
if ($script:ActionRows.Count -gt 0) {
    $script:ActionRows | Export-Csv -LiteralPath $actionCsv -NoTypeInformation -Encoding UTF8
} else {
    'CompanyID,CompanyName,FileName,ReportItem,ItemType,TargetReport,ConnectionMappings,ProtectedFormats,MissingFormats,Status,Reason,CommentIgnored,XMLLine,FullPath' |
        Set-Content -LiteralPath $actionCsv -Encoding UTF8
}
if ($script:Errors.Count -gt 0) {
    $script:Errors | Export-Csv -LiteralPath $errorCsv -NoTypeInformation -Encoding UTF8
}
$actionPass = @($script:ActionRows | Where-Object { $_.Status -eq 'PASS_STATIC' }).Count
$actionFail = @($script:ActionRows | Where-Object { $_.Status -eq 'NEEDS_FIX' }).Count
$actionReview = @($script:ActionRows | Where-Object { $_.Status -eq 'REVIEW' }).Count
$commentActions = @($script:ActionRows | Where-Object { $_.CommentIgnored }).Count
$commentPassed = @($script:ActionRows | Where-Object { $_.CommentIgnored -and $_.Status -eq 'PASS_STATIC' }).Count
$reportPass = @($script:ReportRows | Where-Object { $_.Status -eq 'PASS_STATIC' }).Count
$reportFail = @($script:ReportRows | Where-Object { $_.Status -eq 'NEEDS_FIX' }).Count
$reportReview = @($script:ReportRows | Where-Object { $_.Status -eq 'REVIEW' }).Count
$fileReadFailures = @($script:Errors | Where-Object { $_.FileName -ne '<directory enumeration>' }).Count
$filesWithoutForwarding = [math]::Max(0, ($script:FilesChecked - $script:ReportRows.Count - $fileReadFailures))
$summary = @(
    "Source: $(if ($InputCsv) { $InputCsv } else { $script:RootResolved })"
    "RDL files checked: $($script:FilesChecked)"
    "Candidate XMLs parsed: $($script:CandidatesParsed)"
    "Affected RDL files: $($script:ReportRows.Count)"
    "PASS_STATIC reports: $reportPass"
    "NEEDS_FIX reports: $reportFail"
    "REVIEW reports: $reportReview"
    "Files with no sensitive forwarding found: $filesWithoutForwarding"
    "Affected drill-through actions: $($script:ActionRows.Count)"
    "PASS_STATIC actions: $actionPass"
    "NEEDS_FIX actions: $actionFail"
    "REVIEW actions: $actionReview"
    "Actions with VB comments ignored: $commentActions"
    "PASS_STATIC actions with VB comments ignored: $commentPassed"
    "Read/XML/enumeration errors: $($script:Errors.Count)"
    "Scan completeness: $(if ($script:Errors.Count -eq 0) { 'COMPLETE_NO_REPORTED_ERRORS' } else { 'INCOMPLETE_OR_ERRORS_REVIEW_ERRORS_CSV' })"
    ''
    'PASS_STATIC = recognized IIF/If ReportName guard covers XLS/XLSX/PDF/DOC/DOCX.'
    'REVIEW = unusual/complex ReportName expression; cannot automatically prove coverage.'
    'ReviewTextboxes lists only items needing review; CommentIgnoredTextboxes highlights old commented-out expressions.'
    'Only RDLs with credential-forwarding drill-through actions are included in action/report CSVs.'
    'Files without detected forwarding are not automatically proof of complete security.'
    'This validates only the temporary export mitigation, not the permanent SEC-309 fix.'
    "Affected report CSV: $reportCsv"
    "Affected action CSV: $actionCsv"
)
$summary | Set-Content -LiteralPath $summaryTxt -Encoding UTF8
$summary | ForEach-Object { Write-Host $_ }
if ($script:Errors.Count -gt 0) { Write-Warning "SCAN INCOMPLETE OR HAS ERRORS: some RDLs/directories could not be checked. See $errorCsv. Do not treat scan as fully verified." }

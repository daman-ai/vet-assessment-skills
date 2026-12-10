<#
.SYNOPSIS
  The gate for an MVC Letter of Offer and Written Agreement. Exit 1 = do not issue.

.DESCRIPTION
  Re-derives the dates, fees and payment plan from offer.json and the MVC profile
  and compares them with what the finished letter says; checks the MVC-CMS footer
  against MVC's register; and checks the agreement carries every term the law and
  MVC's published policies require (National Code 2018 Std 3, 7 as amended, 8,
  9, 10; ESOS Act and the Calculation of Refund Instrument 2024; SRTO 2025 Std
  2.1/2.2; the Schedule 1 privacy notice; visa condition 8105) and none of the
  superseded wording the old MVC letter carried.
.PARAMETER Docx
  The built letter.
.PARAMETER Offer
  The offer.json it was built from.
#>
param(
  [Parameter(Mandatory)][string]$Docx,
  [Parameter(Mandatory)][string]$Offer
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
. (Join-Path $PSScriptRoot 'Loo-Word.ps1')
$offerDoc = Read-OfferJson $Offer; $prof = Get-LooProfile $offerDoc
$profCourses = @($prof.courses | % { $_ })
$courseList = @()
foreach ($oc in @($offerDoc.courses | % { $_ })) {
  $pc = @($profCourses | ? { $_.code -eq $oc.code })[0]
  foreach ($prop in $pc.PSObject.Properties) { if (-not $oc.PSObject.Properties[$prop.Name] -or "$($oc.($prop.Name))" -eq '') { $oc | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value -Force } }
  if (-not $oc.initialPayment) { $oc | Add-Member -NotePropertyName initialPayment -NotePropertyValue $prof.initialPayment -Force }
  $courseList += $oc
}
$offerDoc.courses = $courseList
$checks = New-Object System.Collections.Generic.List[object]
function Add-Check([string]$name, [bool]$ok, [string]$detail) { $checks.Add([pscustomobject]@{ result = $(if ($ok) { 'PASS' } else { 'FAIL' }); check = $name; detail = $detail }) }

$word = New-Object -ComObject Word.Application; $word.Visible = $false; $word.DisplayAlerts = 0
try {
  $doc = $word.Documents.Open((Resolve-Path -LiteralPath $Docx).Path, $false, $true)
  $body = $doc.Content.Text -replace '[\r\a\v]+', ' ' -replace '\s{2,}', ' '
  $ftr = ''; foreach ($sec in $doc.Sections) { foreach ($hf in $sec.Footers) { $ftr += $hf.Range.Text } }
  $issue = ConvertTo-LooDate $offerDoc.issueDate
  $fullName = Get-StudentFullName $offerDoc

  $ph = @([regex]::Matches($body, '\[[A-Z][^\]]{0,60}\]') | % { $_.Value } | Select-Object -Unique)
  Add-Check 'No template placeholders left' ($ph.Count -eq 0) ($ph -join ', ')
  Add-Check 'Date of offer and 14-day validity' ($body.Contains($issue.ToString('d MMMM yyyy', $AUD)) -and $body.Contains($issue.AddDays([int]$prof.offerValidDays).ToString('d MMMM yyyy', $AUD))) ''
  Add-Check 'Salutation uses first name' ($body -match [regex]::Escape("Dear $($offerDoc.student.firstName),")) ''
  $nt = @(Find-Tables $doc 'STUDENT')
  Add-Check 'Student name printed in the acceptance' (@($nt | ? { (Get-RowValueText $_ 'Student Name (printed)') -eq $fullName }).Count -eq 1) $fullName

  # course summary and dates
  $sum = @(Find-Tables $doc 'YOUR COURSE')
  Add-Check 'Course summary table present' ($sum.Count -eq 1) "$($sum.Count) found"
  foreach ($co in $courseList) {
    $row = $null; if ($sum.Count) { for ($ri = 1; $ri -le $sum[0].Rows.Count; $ri++) { if ($sum[0].Rows($ri).Cells.Count -ge 6 -and (Get-CellText $sum[0].Cell($ri, 1)) -eq $co.code) { $row = $ri } } }
    $ok = $row -and (Get-CellText $sum[0].Cell($row, 2)) -eq $co.cricos -and (Get-CellText $sum[0].Cell($row, 5)) -eq $co.startDate -and (Get-CellText $sum[0].Cell($row, 6)) -eq $co.endDate
    Add-Check "$($co.code): code, CRICOS, start and end date in the summary" ([bool]$ok) "$($co.cricos) $($co.startDate)-$($co.endDate)"
    Add-Check "$($co.code): end date = start + weeks x 7" ((Format-LooDate (Get-LooEndDate (ConvertTo-LooDate $co.startDate) ([int]$co.durationWeeks))) -eq $co.endDate -or $co.endDateOverride) ''
    Add-Check "$($co.code): course details and units" (@(Find-Tables $doc "COURSE DETAILS  |  $($co.code)").Count -eq 1 -and @(Find-Tables $doc "UNITS OF COMPETENCY  |  $($co.code)").Count -eq 1) ''
  }

  # fees: the published total, itemised; the initial payment within the caps
  $ft = @(Find-Tables $doc 'COURSE FEES')
  foreach ($co in $courseList) {
    $fee = Get-CourseFees $co; $row = $null
    if ($ft.Count) { for ($ri = 1; $ri -le $ft[0].Rows.Count; $ri++) { if ((Get-CellText $ft[0].Cell($ri, 1)) -like "$($co.code)*") { $row = $ri } } }
    $ok = $row -and (Get-CellText $ft[0].Cell($row, 2)) -eq (Format-Aud $fee.tuition) -and (Get-CellText $ft[0].Cell($row, 3)) -eq (Format-Aud $fee.materials) -and (Get-CellText $ft[0].Cell($row, 4)) -eq (Format-Aud $fee.admin) -and (Get-CellText $ft[0].Cell($row, 5)) -eq (Format-Aud $fee.total)
    Add-Check "$($co.code): fee row = tuition + materials + application fee" ([bool]$ok) (Format-Aud $fee.total)
    if ($offerDoc.feeBasis -ne 'negotiated') { Add-Check "$($co.code): total is MVC's published fee" ($fee.total -eq [decimal]$co.publishedTotal) "$(Format-Aud $fee.total) vs published $(Format-Aud ([decimal]$co.publishedTotal))" }
    Add-Check "$($co.code): initial payment no more than `$1,500 and 50% of tuition" ($fee.initial -le 1500 -and ($fee.initialTuition -le $fee.tuition / 2 -or $offerDoc.studentChoseToPayMore)) (Format-Aud $fee.initial)
  }
  # payment schedule
  $plan = Get-PaymentPlan $offerDoc
  [decimal]$planTotal = ($plan | % { [decimal]$_.amount } | Measure-Object -Sum).Sum
  [decimal]$feeTotal = ($courseList | % { (Get-CourseFees $_).total } | Measure-Object -Sum).Sum
  $pt = @(Find-Tables $doc 'YOUR PAYMENT SCHEDULE')
  $shown = if ($pt.Count) { Get-CellText $pt[0].Cell($pt[0].Rows.Count, 4) } else { '' }
  Add-Check 'Payment schedule total = all course fees' ($pt.Count -eq 1 -and $planTotal -eq $feeTotal -and $shown -eq (Format-Aud $feeTotal)) "$shown"
  foreach ($co in $courseList) {
    $rows = @($plan | ? { $_.code -eq $co.code -and $_.number -gt 0 })
    $rule = Get-RuleInstalments $offerDoc $co
    Add-Check "$($co.code): instalment count follows the rule" ($rows.Count -eq $(if ([int]$co.instalments -gt 0) { [int]$co.instalments } else { $rule })) "$($rows.Count)"
    Add-Check "$($co.code): instalments on the 1st, after the start, before the end" (@($rows | ? { $_.dueDate.Day -ne 1 -or $_.dueDate -le (ConvertTo-LooDate $co.startDate) -or $_.dueDate -gt (ConvertTo-LooDate $co.endDate) }).Count -eq 0) ''
  }

  # MVC-CMS register
  $key = @($courseList | % { $_.code }) -join '+'; $dc = $prof.docControl.$key
  Add-Check "Footer carries the MVC-CMS number for $key" ($dc -and $ftr -match "Doc#\s*$($dc.cmsDocNumber)\b" -and $ftr -match "Ver#\s*$([regex]::Escape($dc.cmsRevision))\b") $(if ($dc) { "Doc# $($dc.cmsDocNumber) Ver# $($dc.cmsRevision)" } else { 'none recorded: ask the user' })
  Add-Check 'Footer names MVC (RTO 45039, CRICOS 03551M)' ($ftr -match '45039' -and $ftr -match '03551M') ''

  # terms the law and MVC's policies require (National Code Std 3, SRTO 2.1/2.2, ESOS, privacy)
  $need = [ordered]@{
    'Australian Consumer Law statement' = 'does not affect the rights of the student to take action under the Australian Consumer Law'
    'ESOS s19 disclosure' = 'designated authorities'
    'Tuition Protection Service' = 'www.tps.gov.au'
    'Overseas Students Ombudsman' = 'Overseas Students Ombudsman'
    'SA Skills Commission' = 'South Australian Skills Commission'
    'Work limit 48 hours (condition 8105)' = '48 hours a fortnight'
    'Transfer restriction 12 months to 30 June 2027' = '12 months of your principal course'
    'Transfer restriction 6 months from 1 July 2027' = 'from 1 July 2027'
    'Visa refusal before start: lesser of 5% or $500' = 'smaller of 5% of those fees or $500'
    'Withdrawal 28+ days: 85%' = '85% of the tuition fees paid'
    'Withdrawal under 28 days: 50%' = '50% of the tuition fees paid'
    'Visa refusal after start: pro-rata' = 'weekly tuition fee x weeks in the default period'
    'Provider default within 14 days' = 'within 14 days either offer you a place'
    'Refunds paid within 4 weeks' = 'within 4 weeks'
    'Cooling-off' = 'cooling-off'
    'Deferral, suspension, cancellation: 20 working days' = 'you have 20 working days to appeal'
    'Transfer decision within 10 working days' = 'MVC decides within 10 working days'
    'Onshore transfer commission ban' = 'pays no commission'
    'Course progress: more than 50%' = 'more than 50% of the units'
    'Complaints lodged within 20 working days, assessed within 10' = 'starts assessing it within 10 working days'
    'Credential within 30 calendar days' = 'within 30 calendar days'
    'USI' = 'Unique Student Identifier'
    'LLND review before enrolment (Std 2.2)' = 'Before MVC confirms your enrolment or takes any fee'
    'Third-party arrangements stated' = 'MVC delivers all training and assessment itself'
    'Agents cannot collect fees' = 'education agents are not authorised to collect fees'
    'No card payments or surcharge' = 'MVC does not take card payments'
    'Minimum age 18' = 'does not enrol students under 18'
    'Schedule 1: NCVER as data custodian' = 'NCVER is the National VET Data Custodian'
    'Schedule 1: DEWR notice' = 'dewr.gov.au/national-vet-data/vet-privacy-notice'
    'Schedule 1: contact' = 'ask a question about this Privacy Notice'
    'APP 5.2(e): consequences' = 'If you do not give us the information we ask for'
  }
  foreach ($k in $need.Keys) { Add-Check "Contains: $k" ($body.Contains($need[$k])) '' }
  $stale = @('40 hours', 'Data Provision Requirements 2012', 'ESOS Act 2012', 'Standards for RTOs 2015', 'Training Advocate', '1.5% surcharge', 'Specification 2014', 'Regulations 2001', 'Medibank cover arranged', 'Insurance Access', 'Moderation on appeal', 'designated bank account') | ? { $body.Contains($_) }
  Add-Check 'No superseded or contradicted wording from the old MVC letter' ($stale.Count -eq 0) ($stale -join '; ')

  $totalPages = $doc.ComputeStatistics(2)
  $blank = @(); for ($pg = 1; $pg -le $totalPages; $pg++) { $r = $doc.GoTo(1, 1, $pg); $e = if ($pg -lt $totalPages) { $doc.GoTo(1, 1, $pg + 1).Start } else { $doc.Content.End }; if (-not ($doc.Range($r.Start, $e).Text -replace '[\s\a\f]', '')) { $blank += $pg } }
  Add-Check 'No blank pages' ($blank.Count -eq 0) "$totalPages pages"
  $doc.Close(0)
} finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }

$checks | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Output
$failed = @($checks | ? { $_.result -eq 'FAIL' }).Count
Write-Output "pages: $totalPages   checks: $($checks.Count)   failed: $failed"
if ($failed) { Write-Output 'GATE: FAIL - do not issue'; exit 1 } else { Write-Output 'GATE: PASS' }

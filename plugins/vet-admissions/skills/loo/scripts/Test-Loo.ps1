<#
.SYNOPSIS
  Gate for a finished Letter of Offer. Reads the .docx back and checks it
  against offer.json and the SRTO 2025 / National Code 2018 contents list.
  Exit code 0 = every check passed. Any FAIL blocks issue.
#>
param(
  [Parameter(Mandatory)][string]$Docx,
  [Parameter(Mandatory)][string]$Offer
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
$offerDoc = Read-OfferJson $Offer; $prof = Get-LooProfile $offerDoc
Complete-OfferFees $offerDoc $prof
$courseList = @($offerDoc.courses)
$fullName = Get-StudentFullName $offerDoc
$planRows = Get-PaymentPlan $offerDoc
$EMDASH = [string][char]0x2014

$results = New-Object System.Collections.Generic.List[object]
function Add-Check([string]$name, [bool]$ok, [string]$detail = '') {
  $results.Add([pscustomobject]@{ result = $(if ($ok) { 'PASS' } else { 'FAIL' }); check = $name; detail = $detail })
}
function Get-CellText($cellObj) { return ($cellObj.Range.Text -replace '[\r\a]+', ' ').Trim() }
function Get-RowValue($tb, [string]$label) {
  for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) {
    $rowObj = $tb.Rows($ri)
    if ($rowObj.Cells.Count -ge 2 -and (Get-CellText $rowObj.Cells(1)) -like "$label*") { return (Get-CellText $rowObj.Cells(2)) }
  }
  return $null
}
function Find-Tables($docObj, [string]$prefix) {
  $found = @(); foreach ($tb in $docObj.Tables) { if ((Get-CellText $tb.Range.Cells(1)) -like "$prefix*") { $found += $tb } }; return $found
}

function Find-OfferHeader($docObj) {
  $found = @(); foreach ($tb in $docObj.Tables) { if ($tb.Cell(1, 1).Range.Text -like '*Bush Tukka Pty Ltd  |  RTO 45797*') { $found += $tb } }; return $found
}
$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
try {
  $doc = $word.Documents.Open((Resolve-Path $Docx).Path, $false, $true)
  $body = $doc.Content.Text

  # placeholders and removed content
  $ph = [regex]::Matches($body, '\[[A-Z][A-Z0-9 /(),.]+\]') | % { $_.Value } | Select-Object -Unique
  Add-Check 'No template placeholders left' (@($ph).Count -eq 0) ($ph -join ', ')
  $cc = [regex]::Matches($body, '(?i)credit card|surcharge') | % { $_.Value } | Select-Object -Unique
  Add-Check 'No credit card payment option or surcharge' (@($cc).Count -eq 0) ($cc -join ', ')
  $oleLeft = 0
  foreach ($ish in @($doc.InlineShapes)) { try { if ($ish.OLEFormat.ProgID) { $oleLeft++ } } catch {} }
  foreach ($shp in @($doc.Shapes)) { if ($shp.Type -eq 7) { $oleLeft++ } }
  Add-Check 'No embedded Excel objects (stale fee previews)' ($oleLeft -eq 0) "$oleLeft left"
  Add-Check 'Cites Standards for RTOs 2025, not 2015' ($body -notmatch 'Standards for RTOs 2015') ''
  $j5 = ([regex]::Matches($body, "J5 $EMDASH (NCVER|National VET Privacy Notice)")).Count
  Add-Check 'J5/J6 appear once' ($j5 -eq 1) "$j5 J5 headings"

  # p1
  $t1 = @(Find-OfferHeader $doc)[0]
  $issue = ConvertTo-LooDate $offerDoc.issueDate
  # offer header: all six lines kept, no blank spacer lines
  $hdLines = @($t1.Cell(1, 1).Range.Paragraphs | % { ($_.Range.Text -replace '[\r\a]', '').Trim() })
  $need = @($prof.tradingName, 'Bush Tukka Pty Ltd*ABN 88 627 373 586', 'Level 10 West, 50 Grenfell Street, Adelaide SA 5000', "08 7001 6145*$($prof.website)", '*Committed to Excellence*', 'CONDITIONAL LETTER OF OFFER FOR ENROLMENT AND WRITTEN AGREEMENT')
  $missing = @($need | ? { $pat = $_; -not ($hdLines | ? { $_ -like $pat }) })
  Add-Check 'Offer header: every line kept, no blank spacer lines' ($missing.Count -eq 0 -and @($hdLines | ? { -not $_ }).Count -eq 0) $(if ($missing) { "missing: $($missing -join '; ')" } else { "$($hdLines.Count) lines" })
  # a letter for one college must not carry the other college's name or website
  $others = @(Get-ChildItem (Join-Path $PSScriptRoot '..\assets\profiles\*.json') | % { [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json } | ? { $_.id -ne $prof.id })
  # allowed: the template's joint 'T/A Adelaide Culinary Institute, Adelaide Construction Institute' return line and the shared admissions@/info@ mailboxes
  $scan = $body.Replace('T/A Adelaide Culinary Institute, Adelaide Construction Institute', '')
  $leak = @(); foreach ($op in $others) { foreach ($needle in $op.tradingName, $op.website) { if ($scan.Contains($needle)) { $leak += $needle } } }
  $ftrText = ''; foreach ($sec in $doc.Sections) { foreach ($hf in $sec.Footers) { $ftrText += $hf.Range.Text } }
  # NovaCore number and revision for this course or package (profile docControl), when the college keeps a register
  if ($prof.docControl) {
    $dcKey = @($offerDoc.courses | % { $_.code }) -join '+'; $dcE = $prof.docControl.$dcKey
    Add-Check "Footer carries the NovaCore number for $dcKey" ($dcE -and $ftrText -match "Doc #:\s*$($dcE.cmsDocNumber)\b" -and $ftrText -match "Revision:\s*$([regex]::Escape($dcE.cmsRevision))\b") $(if ($dcE) { "Doc $($dcE.cmsDocNumber) rev $($dcE.cmsRevision)" } else { 'none recorded: ask the user' })
  }
  Add-Check "Only $($prof.tradingName) named (body and footer)" ($leak.Count -eq 0 -and $ftrText.Contains($prof.tradingName)) (($leak | Select-Object -Unique) -join ', ')
  # college email addresses: only info@ and admissions@culinaryadelaide, in either brand
  $allMail = $body + $ftrText; foreach ($sec in $doc.Sections) { foreach ($hf in $sec.Headers) { $allMail += $hf.Range.Text } }
  $collegeMail = @([regex]::Matches($allMail, '[A-Za-z0-9._-]+@(?:constructionadelaide|culinaryadelaide)\.sa\.edu\.au') | % { $_.Value.ToLower() } | Select-Object -Unique)
  $badMail = @($collegeMail | ? { $COLLEGE_MAILBOXES -notcontains $_ })
  Add-Check 'College emails are only info@ and admissions@culinaryadelaide.sa.edu.au' ($badMail.Count -eq 0) $(if ($badMail) { $badMail -join ', ' } else { $collegeMail -join ', ' })
  Add-Check 'p1 date of issue' ((Get-RowValue $t1 'Date:') -eq (Format-LooDate $issue)) (Get-RowValue $t1 'Date:')
  Add-Check 'p1 offer expiry = issue + 28 days' ((Get-RowValue $t1 'Offer Valid Until:') -like "$(Format-LooDate $issue.AddDays(28))*") (Get-RowValue $t1 'Offer Valid Until:')

  # p4
  Add-Check 'Salutation uses first name' ($body -match [regex]::Escape("Dear $($offerDoc.student.firstName),")) ''
  $t8 = @(Find-Tables $doc 'STUDENT PERSONAL DETAILS')[0]
  Add-Check 'Personal details: family name' ((Get-RowValue $t8 'Family Name') -eq $offerDoc.student.familyName) (Get-RowValue $t8 'Family Name')
  $expectGiven = if ($offerDoc.student.givenNames.Trim()) { $offerDoc.student.givenNames } else { 'One name only' }
  Add-Check 'Personal details: given names' ((Get-RowValue $t8 'First Name(s)') -eq $expectGiven) (Get-RowValue $t8 'First Name(s)')
  $blankRows = @()
  for ($ri = 1; $ri -le $t8.Rows.Count; $ri++) { $rowObj = $t8.Rows($ri); if ($rowObj.Cells.Count -ge 2 -and -not (Get-CellText $rowObj.Cells(2))) { $blankRows += (Get-CellText $rowObj.Cells(1)) } }
  Add-Check 'Personal details: no blank value' ($blankRows.Count -eq 0) ($blankRows -join ', ')
  Add-Check 'Personal details: USI row present (A3 refers to it)' ($null -ne (Get-RowValue $t8 'Unique Student Identifier')) ''

  # training product table
  $tp = @(Find-Tables $doc 'TRAINING PRODUCT')
  Add-Check 'Training Product table present' ($tp.Count -eq 1 -and $tp[0].Rows.Count -eq $courseList.Count + 2) "$($tp.Count) found"
  if ($tp.Count -eq 1) {
    for ($k = 0; $k -lt $courseList.Count; $k++) {
      $co = $courseList[$k]
      $rowTxt = @(1..6 | % { Get-CellText $tp[0].Cell($k + 3, $_) })
      Add-Check "Training Product $($co.code): start/end dates" ($rowTxt[0] -eq $co.code -and $rowTxt[4] -eq $co.startDate -and $rowTxt[5] -eq $co.endDate) ($rowTxt -join ' | ')
      $expectEnd = Format-LooDate (Get-LooEndDate (ConvertTo-LooDate $co.startDate) ([int]$co.durationWeeks))
      Add-Check "$($co.code): end date = start + weeks x 7 (or override noted)" ($co.endDate -eq $expectEnd -or $co.endDateOverride) "expected $expectEnd"
    }
  }

  # p5
  $t11 = @(Find-Tables $doc 'REGISTRATION AND ORIENTATION')[0]
  Add-Check 'Orientation date = first day of training' ((Get-RowValue $t11 'Date') -eq $courseList[0].startDate) (Get-RowValue $t11 'Date')
  Add-Check 'Default Course Start Date' ((Get-RowValue $t11 'Default Course Start Date') -eq $courseList[0].startDate) ''
  Add-Check 'Expected Course End Date' ((Get-RowValue $t11 'Expected Course End Date') -eq $courseList[-1].endDate) ''
  $lead = ((ConvertTo-LooDate $courseList[0].startDate) - $issue).Days
  Add-Check 'Start date leaves time to accept, pay and get a CoE (>= 14 days after issue)' ($lead -ge 14 -or $offerDoc.startDateAccepted) "$lead days"

  # fees
  [decimal]$grand = 0; [decimal]$grandInit = 0
  foreach ($co in $courseList) {
    $fee = Get-CourseFees $co; $grand += $fee.total; $grandInit += $fee.initial
    $ft = @(Find-Tables $doc "COURSE FEES  |  $($co.code)")
    $hit = $ft.Count -eq 1 -and (Get-RowValue $ft[0] 'Tuition fee') -eq (Format-Aud $fee.tuition) -and (Get-RowValue $ft[0] 'Materials fee') -eq (Format-Aud $fee.materials) -and (Get-RowValue $ft[0] 'Administration fee') -eq (Format-Aud $fee.admin) -and (Get-RowValue $ft[0] 'Total course fees') -eq (Format-Aud $fee.total)
    Add-Check "$($co.code): tuition + materials + admin = total in the fees table" $hit (Format-Aud $fee.total)
    Add-Check "$($co.code): initial payment no more than $(Format-Aud $INITIAL_CAP)" ($fee.initial -le $INITIAL_CAP) (Format-Aud $fee.initial)
    Add-Check "$($co.code): pre-start tuition <= 50% (ESOS Act s27)" ($fee.initialTuition -le $fee.tuition / 2 -or $offerDoc.studentChoseToPayMore) "$(Format-Aud $fee.initialTuition) of $(Format-Aud $fee.tuition)"
    if ($fee.noInitial) { Add-Check "$($co.code): no initial payment table (noInitialPayment)" (@(Find-Tables $doc "INITIAL PAYMENT  |  $($co.code)").Count -eq 0) '' }
    Add-Check "$($co.code): refund table names the admin fee" ($body -match [regex]::Escape("Administration Fee of $(Format-Aud $fee.admin)")) ''
  }

  # the price list in force on the date of issue by default (Get-PriceBasis: the profile's
  # priceLists, or promotional to its validTo then standard); a negotiated figure must say
  # what was agreed and by whom
  $basis = [string]$offerDoc.feeBasis
  $due = Get-PriceBasis $prof (ConvertTo-LooDate $offerDoc.issueDate)
  Add-Check "Fee basis recorded ($((Get-PriceBases $prof) -join ', '), or negotiated with a note)" ($basis -in (Get-PriceBases $prof) -or ($basis -eq 'negotiated' -and ([string]$offerDoc.negotiationNote).Trim())) "$basis $($offerDoc.negotiationNote)"
  if ($basis -ne 'negotiated') {
    Add-Check "Fee basis is the price list in force on the date of issue ($due)" ($basis -eq $due) $basis
    foreach ($co in $courseList) { Add-Check "$($co.code): fees are the profile's $basis fees" (Test-FeesMatchProfile $prof $co $basis) '' }
  }

  # payment plan
  $pt = @(Find-Tables $doc 'YOUR PAYMENT SCHEDULE')
  Add-Check 'Payment plan table present' ($pt.Count -eq 1) ''
  [decimal]$planSum = 0; foreach ($pr in $planRows) { $planSum += $pr.amount }
  Add-Check 'Payment plan totals the full fees' ($planSum -eq $grand) "$(Format-Aud $planSum) vs $(Format-Aud $grand)"
  if ($pt.Count -eq 1) {
    # row 1 title, row 2 column headings, then one row per payment, then the total
    $colDue = 0; $colAmt = 0
    for ($ci = 1; $ci -le $pt[0].Rows(2).Cells.Count; $ci++) { $hd = Get-CellText $pt[0].Cell(2, $ci); if ($hd -eq 'Due date') { $colDue = $ci }; if ($hd -like 'Amount*') { $colAmt = $ci } }
    Add-Check 'Payment plan rows match the computed plan' ($pt[0].Rows.Count -eq $planRows.Count + 3 -and $colDue -and $colAmt) "$($pt[0].Rows.Count - 3) rows in doc, $($planRows.Count) computed"
    $bad = @()
    for ($ri = 3; $ri -le [Math]::Min($pt[0].Rows.Count - 1, $planRows.Count + 2); $ri++) {
      $exp = $planRows[$ri - 3]
      if ((Get-CellText $pt[0].Cell($ri, $colDue)) -ne $exp.due -or (Get-CellText $pt[0].Cell($ri, $colAmt)) -ne (Format-Aud $exp.amount)) { $bad += "row $($ri - 2)" }
    }
    Add-Check 'Payment plan dates and amounts as computed' ($bad.Count -eq 0) ($bad -join ', ')
  }

  # page 1 summary repeats figures from the pages above, so it must agree with them
  $gl = @(Find-Tables $doc 'YOUR OFFER AT A GLANCE')
  # the summary sits on the cover under the banner
  Add-Check 'Offer at a glance on the cover (page 1)' ($gl.Count -eq 1 -and $gl[0].Range.Information(3) -eq 1) $(if ($gl.Count) { "page $($gl[0].Range.Information(3))" })
  if ($gl.Count -eq 1) {
    Add-Check 'At a glance: student name' ((Get-RowValue $gl[0] 'Student') -eq $fullName) ''
    Add-Check 'At a glance: initial payment = initial payment table' ((Get-RowValue $gl[0] 'Due with your signed acceptance') -eq (Format-Aud (Get-CourseFees $courseList[0]).initial)) (Get-RowValue $gl[0] 'Due with your signed acceptance')
    Add-Check 'At a glance: accept-by = offer expiry' ((Get-RowValue $gl[0] 'Accept this offer by') -like ($issue.AddDays(28).ToString('dddd d MMMM yyyy', $AUD) + '*')) (Get-RowValue $gl[0] 'Accept this offer by')
    foreach ($co in $courseList) {
      $pre = if ($courseList.Count -gt 1) { "$($co.code) " } else { '' }
      $fee = Get-CourseFees $co
      Add-Check "At a glance: $($co.code) total fees" ((Get-RowValue $gl[0] "${pre}Total course fees") -like "$(Format-Aud $fee.total) *") ''
      $mine = @($planRows | ? { $_.code -eq $co.code -and $_.number -gt 0 })
      Add-Check "At a glance: $($co.code) instalments" ((Get-RowValue $gl[0] "${pre}Monthly instalments") -like "$($mine.Count) x $(Format-Aud $mine[0].amount) * $($mine[0].due) to $($mine[-1].due)*") (Get-RowValue $gl[0] "${pre}Monthly instalments")
    }
  }
  Add-Check 'Next steps present' (@(Find-Tables $doc 'YOUR NEXT STEPS').Count -eq 1) ''

  # cover page
  $ban = @(Find-Tables $doc 'CONDITIONAL LETTER OF OFFER FOR ENROLMENT AND WRITTEN AGREEMENT')
  Add-Check 'Cover banner on page 1' ($ban.Count -eq 1 -and $ban[0].Range.Information(3) -eq 1) ''
  if ($ban.Count -eq 1) {
    $banText = $ban[0].Range.Text
    Add-Check 'Cover names the student and every course' ($banText.Contains($fullName) -and @($courseList | ? { -not $banText.Contains($_.title) }).Count -eq 0) ''
    Add-Check 'Cover course photo present (when the course has one)' ($ban[0].Range.InlineShapes.Count -ge 1 -or @($courseList | ? { $_.image }).Count -eq 0) "$($ban[0].Range.InlineShapes.Count) picture(s)"
  }
  $hdr = @(Find-OfferHeader $doc)
  Add-Check 'Offer header starts page 2' ($hdr.Count -eq 1 -and $hdr[0].Range.Information(3) -eq 2) $(if ($hdr.Count) { "page $($hdr[0].Range.Information(3))" })
  if ($hdr.Count -eq 1) {
    $before = $doc.Range($hdr[0].Range.Start, $hdr[0].Range.Start).Paragraphs(1).Previous()
    Add-Check 'No blank lines above the offer header on page 2' ($before -and $before.Range.Text.Contains([string][char]12)) ''
  }
  $ct = @(Find-Tables $doc ("CONTACT " + $prof.tradingName.ToUpper()))
  if ($courseList.Count -gt 1) {   # a package carries the contact details inside the QR box
    $ct = @(Find-Tables $doc 'VIEW YOUR COURSES ONLINE')
    $ctText = if ($ct.Count) { $ct[0].Range.Text } else { '' }
    Add-Check 'College phone and email on page 1 (in the QR box)' ($ct.Count -eq 1 -and $ct[0].Range.Information(3) -eq 1 -and $ctText -match '08 \d{4} \d{4}' -and $ctText -match 'admissions@' -and $ctText -match 'info@') $(if ($ct.Count) { "page $($ct[0].Range.Information(3))" })
  } else {
  
Add-Check 'College phone and email at the foot of page 1' ($ct.Count -eq 1 -and $ct[0].Range.Information(3) -eq 1 -and (Get-RowValue $ct[0] 'Phone') -match '^08 ' -and (Get-RowValue $ct[0] 'Email') -match 'admissions@.*info@') $(if ($ct.Count) { "page $($ct[0].Range.Information(3))" })
  }
  $feeT = @(Find-Tables $doc 'Fee Item')
  Add-Check 'Part H fee table on one page' ($feeT.Count -eq 1 -and $feeT[0].Rows(1).Range.Information(3) -eq $feeT[0].Rows($feeT[0].Rows.Count).Range.Information(3)) $(if ($feeT.Count) { "rows on p$($feeT[0].Rows(1).Range.Information(3))-p$($feeT[0].Rows($feeT[0].Rows.Count).Range.Information(3))" })
  $qrFields = @($doc.Fields | ? { $_.Code.Text -match 'DISPLAYBARCODE' })
  $qrOff = @($courseList | ? { $code = $_.code.ToLower(); -not @($qrFields | ? { $_.Code.Text -match ('/course/' + $code + '-') }).Count })
  Add-Check 'Each QR code opens the page of a course in this letter' ($qrOff.Count -eq 0 -and $qrFields.Count -eq $courseList.Count) $(if ($qrOff) { 'no QR for: ' + (($qrOff | % { $_.code }) -join ', ') } else { ($qrFields | % { ([regex]::Match($_.Code.Text, '"([^"]+)"')).Groups[1].Value }) -join ' ' })
  Add-Check 'One QR code per course on the cover' ($qrFields.Count -eq $courseList.Count -and @($qrFields | ? { $_.Result.Information(3) -eq 1 }).Count -eq $courseList.Count) "$($qrFields.Count) QR field(s)"
  # cover uses only the template's font
  $odd = @(); foreach ($tb in @($ban) + @($gl)) { if ($tb) { foreach ($wd in $tb.Range.Words) { if ($wd.Font.Name -and $wd.Font.Name -ne 'Arial') { $odd += $wd.Font.Name } } } }
  Add-Check 'Cover set in the template font (Arial) only' ($odd.Count -eq 0) (($odd | Select-Object -Unique) -join ', ')

  # highlights the user asked for
  if ($tp.Count -eq 1) { Add-Check 'Training Product box highlighted (orange band)' ($tp[0].Cell(1, 1).Shading.BackgroundPatternColor -ne $tp[0].Cell(3, 1).Shading.BackgroundPatternColor -and $tp[0].Borders.Item(-1).LineWidth -ge 12) '' }
  $signBoxes = 0
  $everyT = New-Object System.Collections.Generic.List[object]
  foreach ($tb in $doc.Tables) { $everyT.Add($tb); foreach ($inner in $tb.Tables) { $everyT.Add($inner) } }
  foreach ($tb in $everyT) { for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) { $rw = $tb.Rows($ri)
      if ($rw.Cells.Count -eq 2 -and (Get-CellText $rw.Cells(1)) -match '^(Student Signature|Signature$|Date$|Date Signed$)' -and $rw.Cells(2).Borders.Item(-1).LineWidth -ge 12) { $signBoxes++ } } }
  Add-Check 'Signature and date boxes highlighted (OSHC consent, acknowledgement, Part K, Part L)' ($signBoxes -ge 8) "$signBoxes boxes"
  $po = @(Find-Tables $doc 'Payment Option')
  $pdHead = $null; foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Text.Trim() -eq 'Payment Details') { $pdHead = $pa; break } }
  Add-Check 'Payment Details heading on the same page as the Payment Option table' ($po.Count -eq 1 -and $pdHead -and $pdHead.Range.Information(3) -eq $po[0].Range.Information(3)) $(if ($pdHead -and $po.Count) { "heading p$($pdHead.Range.Information(3)), table p$($po[0].Range.Information(3))" })
  foreach ($co in $courseList) {
    $mine = @($planRows | ? { $_.code -eq $co.code -and $_.number -gt 0 })
    $start = ConvertTo-LooDate $co.startDate; $end = ConvertTo-LooDate $co.endDate
    $rule = Get-RuleInstalments $offerDoc $co
    Add-Check "$($co.code): instalment count follows the rule (5 <= 26 wks, 10 >= 52 wks, else the profile)" ($rule -eq 0 -or $mine.Count -eq $rule -or $co.instalmentsOverride) "$($mine.Count) for $($co.durationWeeks) weeks"
    if ($co.firstInstalmentDate) {
      # user-set first instalment (on the 1st, on or after the start date)
      $fi = ConvertTo-LooDate $co.firstInstalmentDate
      Add-Check "$($co.code): instalments on the 1st from the set first instalment $($co.firstInstalmentDate)" ($mine[0].dueDate -eq $fi -and $fi -ge $start -and @($mine | ? { $_.dueDate.Day -ne 1 }).Count -eq 0) $mine[0].due
    } else {
      Add-Check "$($co.code): instalments on the 1st, after the start date" (@($mine | ? { $_.dueDate.Day -ne 1 -or $_.dueDate -le $start }).Count -eq 0) ''
    }
    Add-Check "$($co.code): last instalment before the course end date" ($mine[-1].dueDate -le $end) $mine[-1].due
  }

  # course details
  $cd = @(Find-Tables $doc 'COURSE DETAILS'); $ud = @(Find-Tables $doc 'Course Description')
  Add-Check 'One Course Details block per course' ($cd.Count -eq $courseList.Count -and $ud.Count -eq $courseList.Count) "$($cd.Count) blocks"
  for ($k = 0; $k -lt [Math]::Min($cd.Count, $courseList.Count); $k++) {
    $co = $courseList[$k]
    Add-Check "$($co.code): course details header and CRICOS" ((Get-CellText $cd[$k].Cell(1, 1)) -like "*$($co.code)*$($co.cricos)*" -and (Get-RowValue $cd[$k] 'CRICOS Course Code') -eq $co.cricos) ''
    $nUnits = $ud[$k].Rows.Count - 2
    Add-Check "$($co.code): unit rows = units on the website" ($nUnits -eq @($co.units).Count) "$nUnits rows"
    $core = @($co.units | ? { $_.type -eq 'Core' }).Count; $elec = @($co.units | ? { $_.type -eq 'Elective' }).Count
    Add-Check "$($co.code): Course Structure matches the unit list" ((Get-RowValue $cd[$k] 'Course Structure') -match "$($core + $elec) units.*$core core.*$elec elective") (Get-RowValue $cd[$k] 'Course Structure')
    # advanced standing (culinary SIT40521 after SIT30821, SIT50422 after SIT40521)
    $std = Get-AdvancedStanding $prof $co $courseList
    if ($std) {
      Add-Check "$($co.code): advanced standing from $($std.from) is satisfied (earlier in the package, or evidenced)" $std.satisfied $(if ($std.inPackage) { 'in package' } elseif ($std.satisfied) { 'evidence recorded' } else { "add $($std.from) before it, or courses[].advancedStanding.evidence" })
      Add-Check "$($co.code): Advanced Standing row in the course details" ([string](Get-RowValue $cd[$k] 'Advanced Standing') -like "*$($std.from)*") ''
      Add-Check "$($co.code): duration is the advanced-standing length ($($std.weeks) weeks)" ([int]$co.durationWeeks -eq [int]$std.weeks) "$($co.durationWeeks) weeks"
    }
  }

  # printed names
  $nt = @(Find-Tables $doc 'Student Name (printed)')
  $pages = @($nt | % { $_.Range.Information(3) })
  # NCVER privacy declaration page (user, 27 Nov 2026): own page, before Part K, this college named, signing table
  $ncv = $null; foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Text.Trim() -eq "Privacy Declaration $EMDASH NCVER") { $ncv = $pa; break } }
  $ncvT = @(Find-Tables $doc 'APPLICANT PRIVACY DECLARATION')
  Add-Check 'NCVER privacy declaration: own page before Part K, college named, signed' ([bool]$ncv -and $ncv.PageBreakBefore -and $body.Contains("$($prof.tradingName) is required to collect personal information about me") -and $ncvT.Count -eq 1 -and (Get-RowValue $ncvT[0] 'Student Name') -eq $fullName -and $body.IndexOf("Privacy Declaration $EMDASH NCVER") -lt $body.IndexOf("Part K $EMDASH")) $(if ($ncv) { "page $($ncv.Range.Information(3))" } else { 'missing' })
  Add-Check 'Student name printed in the Offer Acknowledgement and Part K' ($nt.Count -eq 2 -and @($nt | ? { (Get-RowValue $_ 'Student Name (printed)') -eq $fullName }).Count -eq 2) "pages $($pages -join ', ')"

  # SRTO 2025 / National Code 2018 Std 3 contents
  $must = [ordered]@{
    'Australian Consumer Law statement' = 'Australian Consumer Law'
    'Refund policy (student and provider default)' = 'Provider Default'
    'Tuition Protection Service' = 'Tuition Protection Service'
    'Complaints and appeals, internal and external' = 'Commonwealth Ombudsman'
    'Course progress and attendance' = 'Attendance Requirements'
    'OSHC' = 'Overseas Student Health Cover'
    'ESOS s19 government disclosure notice' = 'designated authorities'
    'Privacy collection notice' = 'PRIVACY COLLECTION NOTICE'
    'USI' = 'Unique Student Identifier'
    'Transfer between providers (Std 7)' = 'Transfer to Another Provider'
    'Deferral, suspension, cancellation (Std 9)' = 'Deferral, Suspension and Cancellation'
    'Additional fees listed' = 'Additional Fees and Charges'
    'Contact details to be updated within 7 days' = 'within 7 days'
    'Student declaration and provider acceptance' = 'Provider Acceptance'
  }
  foreach ($key in $must.Keys) { Add-Check "Contains: $key" ($body -match [regex]::Escape($must[$key])) '' }
  # the published Student Policies and National Code Std 7 as amended 2 Oct 2026 (Loo-Policy.ps1)
  Add-Check 'Policy: transfer restriction 12 months to 30 June 2027, then 6' ($body -match 'first 12 months of the principal course' -and $body -match 'from 1 July 2027') ''
  $stale = @('attendance of at least 80', 'minimum attendance rate', 'Release Letter', 'DHA via PRISMS', 'Home Affairs via PRISMS', 'within 28 days of receipt', 'Moderation on appeal', 'non-refundable under all circumstances', 'Agent commissions paid', 'Data Provision Requirements 2012', 'Overseas Students Regulations 2001') | ? { $body -match [regex]::Escape($_) }
  Add-Check 'Policy: no wording the published policies contradict' ($stale.Count -eq 0) ($stale -join '; ')
  # J5 is the national VET privacy notice in the Schedule 1 form (NVETR Data Provision Requirements Instrument 2020 s6H)
  $sched1 = @('so we can process and manage your enrolment in a vocational education and training (VET) course', 'NCVER is the National VET Data Custodian', 'VET data system operators', 'dewr.gov.au/national-vet-data/vet-privacy-notice', 'opt out of the survey at the time of being contacted', 'ask a question about this Privacy Notice', 'If you do not give us the information we ask for') | ? { -not $body.Contains($_) }
  Add-Check 'Privacy: J5 is the Schedule 1 national VET privacy notice' ($sched1.Count -eq 0) ($sched1 -join '; ')  # an unescaped "$300" in a build string expands to nothing and leaves "keeps only  if" (found 29 Oct 2026)
  $lostAmt = @([regex]::Matches($body, '(?i)(keeps only|fee of|charge of|surcharge of)\s+(if|is|and|when|for)\b') | % { $_.Value })
  Add-Check 'No amount dropped from the text (keeps only $300)' ($body -match 'keeps only \$300' -and $lostAmt.Count -eq 0) ($lostAmt -join '; ')
  # every page must carry something (a hard break after a full page prints an empty one)
  $totalPages = $doc.ComputeStatistics(2)
  $inked = @{}
  foreach ($pa in $doc.Paragraphs) { if (($pa.Range.Text -replace '[\s\a\f]', '') -or $pa.Range.InlineShapes.Count -or $pa.Range.Fields.Count) { $inked[[int]$pa.Range.Information(3)] = 1 } }
  $emptyPages = @(1..$totalPages | ? { -not $inked.ContainsKey($_) })
  Add-Check 'No blank pages' ($emptyPages.Count -eq 0) $(if ($emptyPages) { "blank: $($emptyPages -join ', ')" } else { "$totalPages pages" })
  $doc.Close($false)
} finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }   # never leave a hidden Word holding the letter

$results | Format-Table -AutoSize -Wrap | Out-String -Width 200
$fails = @($results | ? { $_.result -eq 'FAIL' })
"pages: $totalPages   checks: $($results.Count)   failed: $($fails.Count)"
if ($fails.Count) { "GATE: FAIL - do not issue"; exit 1 } else { "GATE: PASS"; exit 0 }

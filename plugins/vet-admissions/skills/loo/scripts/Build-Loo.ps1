<#
.SYNOPSIS
  Builds one student's Letter of Offer and Written Agreement from the ACI
  template and a confirmed offer.json, and saves it as .docx and .pdf.

.DESCRIPTION
  Edits the template in Word (COM) so its headers, footers, numbering and
  styles survive. Every value comes from offer.json; nothing is typed here.
  What it changes, by template page:
    p1   Date of issue and the offer expiry date
    p4   "Dear <first name>", the Student Personal Details table (+ USI and
         OSHC rows), and the Training Product table (replaces the embedded
         Excel object with a Word table: code, CRICOS, title, weeks, default
         start date, end date)
    p5   Orientation date (= first course start date), Default Course Start
         Date, Expected Course End Date
    p6   Course fees breakdown (replaces the embedded Excel object): tuition,
         materials and the non-refundable administration fee per course, the
         materials itemisation, what the student supplies, and the initial
         payment; the Credit Card payment option is removed
    p7   Payment Plan table: instalments on the 1st of each month after the
         start date (5 for <= 26 weeks, 10 for >= 52 weeks)
    p8-9 Course Details and Units of Competency, from offer.json (taken from
         the college website); one block per course in a package
    p10  Student Name (printed) in the Letter of Offer Acknowledgement
    p11+ Parts A, B, E-J: policy wording aligned with ACI's published Student
         Policies and the 12-month transfer restriction (Loo-Policy.ps1)
    p15  Refund table: the non-refundable fee amount
    p17  Part H: Credit card surcharge row removed
    p19+ Standards for RTOs 2015 -> 2025; the duplicated J5/J6 page removed
    p23  Student Name (printed) in the Part K Student Declaration
.PARAMETER Offer
  Path to the confirmed offer.json.
.PARAMETER Template
  The template .docx (default: the skill's assets copy).
.PARAMETER OutDir
  Folder for the finished files.
#>
param(
  [Parameter(Mandatory)][string]$Offer,
  [string]$Template,   # default: the college profile's template
  [Parameter(Mandatory)][string]$OutDir,
  [switch]$SkipUrlCheck   # only when offline; the QR then points at an unverified page
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
. (Join-Path $PSScriptRoot 'Loo-Policy.ps1')

$offerDoc = Read-OfferJson $Offer
$prof = Get-LooProfile $offerDoc   # trading name, website, template, photos
Complete-OfferFees $offerDoc $prof  # fees left out of offer.json come from the profile's price list
if (-not $Template) { $Template = Join-Path $PSScriptRoot "..\assets\$($prof.template)" }
$fullName = Get-StudentFullName $offerDoc
$planRows = Get-PaymentPlan $offerDoc
$courseList = @($offerDoc.courses)
# course page and photo: offer.json wins; otherwise the website's own pattern and
# the photo cached from it in assets\photos (downloaded from the course page)
foreach ($co in $courseList) {
  if (-not $co.url) {
    $slug = ("$($co.code) $($co.title)".ToLower() -replace '[^a-z0-9]+', '-').Trim('-')
    $co | Add-Member -NotePropertyName url -NotePropertyValue "$($prof.siteRoot)/course/$slug/" -Force
  }
  if (-not $co.image) {
    $cached = Join-Path $PSScriptRoot "..\assets\photos\$($co.code.ToLower()).jpg"
    $co | Add-Member -NotePropertyName image -NotePropertyValue $(if (Test-Path $cached) { (Resolve-Path $cached).Path } else { $null }) -Force
  }
}
# the cover QR code must open the page for the course in this letter: check it is live and names the course code
if (-not $SkipUrlCheck) {
  foreach ($co in $courseList) {
    try { $resp = Invoke-WebRequest -UseBasicParsing -Uri $co.url -TimeoutSec 30 } catch { throw "QR target for $($co.code) does not open: $($co.url) ($($_.Exception.Message)). Set courses[].url to the course page." }
    if ($resp.Content -notmatch [regex]::Escape($co.code)) { throw "QR target $($co.url) does not mention $($co.code); it is not this course's page." }
  }
}
$EMDASH = [string][char]0x2014
New-Item -ItemType Directory -Force $OutDir | Out-Null
$codes = ($courseList | % { $_.code }) -join ' + '
$baseName = ("{0} {1}" -f $offerDoc.student.familyName.Trim().ToUpper(), $offerDoc.student.givenNames.Trim()).Trim() + (" - Letter of Offer - {0} - {1}" -f $codes, (ConvertTo-LooDate $offerDoc.issueDate).ToString('yyyy-MM-dd'))
$docxOut = Join-Path (Resolve-Path $OutDir) "$baseName.docx"
$pdfOut = [IO.Path]::ChangeExtension($docxOut, '.pdf')
Copy-Item (Resolve-Path $Template) $docxOut -Force

. (Join-Path $PSScriptRoot 'Loo-Word.ps1')


$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
$report = New-Object System.Collections.Generic.List[string]
try {
  $doc = $word.Documents.Open($docxOut, $false, $false)
  $doc.TrackRevisions = $false

  # controlled-document footer: the letter's NovaCore number from the profile (docControl), then any
  # offer.json footer (e.g. a newer revision the user supplied) over the template's properties
  $docCtl = Get-DocControl $prof @($courseList | % { $_.code })
  if ($docCtl -or $offerDoc.footer) {
    $bf = [System.Reflection.BindingFlags]
    foreach ($cp in $doc.CustomDocumentProperties) {
      $name = [System.__ComObject].InvokeMember('Name', $bf::GetProperty, $null, $cp, $null)
      $val = if ($offerDoc.footer.$name) { $offerDoc.footer.$name } elseif ($docCtl) { $docCtl.props.$name } else { $null }
      if ($val) { [void][System.__ComObject].InvokeMember('Value', $bf::SetProperty, $null, $cp, @([string]$val)); $report.Add("Footer $name = $val") }
    }
  }

  $look = Get-LooLook $doc

  # ---- package: one Course Details block per course (copy before indexing)
  if ($courseList.Count -gt 1) {
    $head = Find-Paragraph $doc 'Course Details'
    $descT = Find-Table $doc 'Course Description'
    $src = $doc.Range($head.Range.Start, $descT.Range.End)
    for ($k = 2; $k -le $courseList.Count; $k++) {
      $lastDesc = @(Find-Tables $doc 'Course Description')[-1]
      $dst = $doc.Range($lastDesc.Range.End, $lastDesc.Range.End)
      $dst.InsertParagraphBefore()
      $dst = $doc.Range($lastDesc.Range.End + 1, $lastDesc.Range.End + 1)
      $dst.FormattedText = $src.FormattedText
    }
    $report.Add("Course Details block copied for $($courseList.Count) courses")
  }

  # ---- p1 date of issue and expiry
  $issue = ConvertTo-LooDate $offerDoc.issueDate
  $t1 = Find-Table $doc 'Bush Tukka Pty Ltd'
  Set-RowValue $t1 'Date:' (Format-LooDate $issue)
  Set-RowValue $t1 'Offer Valid Until:' ("{0} (28 calendar days from the date of issue)" -f (Format-LooDate $issue.AddDays(28)))

  # ---- p4 salutation and personal details
  [void](Edit-ReplaceAll $doc '[STUDENT FIRST NAME]' $offerDoc.student.firstName)
  $st = $offerDoc.student
  $t8 = Find-Table $doc 'STUDENT PERSONAL DETAILS'
  $pairs = [ordered]@{
    'Family Name' = $st.familyName; 'First Name(s)' = $(if ($st.givenNames.Trim()) { $st.givenNames } else { 'One name only' }); 'Current Residential Address' = $st.address
    'Phone / Mobile' = $st.phone; 'Email Address' = $st.email; 'Gender' = $st.gender; 'Date of Birth' = $st.dob
    'Nationality' = $st.nationality; 'Passport Number' = $st.passportNumber; 'Passport Expiry Date' = $st.passportExpiry
    'Visa Subclass' = $st.visaSubclass; 'Visa Expiry Date' = $st.visaExpiry; 'Education Agent' = $st.agent
    'Emergency Contact Name' = $st.emergencyContact; 'Emergency Contact Phone' = $st.emergencyPhone
  }
  foreach ($key in $pairs.Keys) { Set-RowValue $t8 $key ([string]$pairs[$key]) }
  # A3 says the USI is noted in this table; the template had no row for it
  foreach ($extra in @(@('Unique Student Identifier (USI)', $st.usi), @('OSHC (insurer, policy, expiry)', $st.oshc))) {
    $has = $false
    for ($ri = 1; $ri -le $t8.Rows.Count; $ri++) { if ((Get-CellText $t8.Rows($ri).Cells(1)) -like "$($extra[0].Split(' ')[0])*") { $has = $true } }
    if (-not $has) {
      $lastPair = 0
      for ($ri = 1; $ri -le $t8.Rows.Count; $ri++) { if ($t8.Rows($ri).Cells.Count -ge 2) { $lastPair = $ri } }
      $t8.Rows($lastPair).Select(); $word.Selection.InsertRowsBelow(1)
      Set-CellValue $t8.Cell($lastPair + 1, 1) $extra[0]
      # the table is banded by cell shading; take the shade from two rows up so the band alternates
      foreach ($colNo in 1, 2) { $t8.Cell($lastPair + 1, $colNo).Shading.BackgroundPatternColor = $t8.Cell($lastPair - 1, $colNo).Shading.BackgroundPatternColor }
    }
    Set-RowValue $t8 $extra[0] ([string]$extra[1])
  }

  # ---- p4 Training Product: replace the floating Excel object with a table
  foreach ($shp in @($doc.Shapes)) { if ($shp.Type -eq 7) { $shp.Delete() } }
  # the template's one-cell TRAINING PRODUCT band becomes the title band of the new table
  $t9 = Find-Table $doc 'TRAINING PRODUCT'
  $t9Pos = $t9.Range.Start
  $t9.Delete()
  $cur = New-Cursor $doc $t9Pos
  $tpRows = @()
  foreach ($co in $courseList) { $tpRows += , @($co.code, $co.cricos, $co.title, "$($co.durationWeeks) weeks", $co.startDate, $co.endDate) }
  [void](Add-Blocks $doc $cur @(@{ kind = 'table'; title = 'TRAINING PRODUCT'; header = @('Qualification Code', 'CRICOS Code', 'Qualification Title', 'Duration', 'Default Start Date', 'End Date'); rows = $tpRows; widths = @(15, 12, 31, 12, 15, 15); highlight = $true }) $look -AfterTable)

  # ---- p5 orientation = first day of training
  $t11 = Find-Table $doc 'REGISTRATION AND ORIENTATION'
  $firstStart = $courseList[0].startDate
  Set-RowValue $t11 'Date' $firstStart
  Set-RowValue $t11 'Default Course Start Date' $firstStart
  Set-RowValue $t11 'Expected Course End Date' $courseList[-1].endDate

  # ---- p6 fees: replace the embedded Excel object
  $ole = $null
  foreach ($ish in @($doc.InlineShapes)) { try { if ($ish.OLEFormat.ProgID -like 'Excel*') { $ole = $ish } } catch {} }
  if (-not $ole) { throw 'Embedded fee sheet not found on the fees page.' }
  $feePos = $ole.Range.Start
  $ole.Delete()
  $cur = $doc.Range($feePos, $feePos)
  $cur.Paragraphs(1).Style = $doc.Styles.Item(-1)
  # one short label/amount table per course instead of a nine-column grid; the
  # course dates the grid repeated are in Training Product and Orientation
  [decimal]$gT = 0; [decimal]$gM = 0; [decimal]$gA = 0; [decimal]$gInit = 0
  $blocks = @(); $matBlocks = @(); $initBlocks = @(); $pkgRows = @()
  # only the first course's initial payment is due with acceptance (capped at $1,500); a later
  # course in a package takes its own initial payment before it starts (see Get-PaymentPlan)
  $firstInitial = (Get-CourseFees $courseList[0]).initial
  foreach ($co in $courseList) {
    $fee = Get-CourseFees $co
    $gT += $fee.tuition; $gM += $fee.materials; $gA += $fee.admin
    $blocks += @{ kind = 'table'; title = "COURSE FEES  |  $($co.code) $($co.title)"; labelCol = $true; right = @(1); totalRow = $true; widths = @(70, 30)
      rows = @(@('Tuition fee', (Format-Aud $fee.tuition)), @('Materials fee (itemised below)', (Format-Aud $fee.materials)),
        @('Administration fee (non-refundable)', (Format-Aud $fee.admin)), @('Total course fees', (Format-Aud $fee.total))) }
    $pkgRows += , @("$($co.code) $($co.title)", (Format-Aud $fee.tuition), (Format-Aud $fee.materials), (Format-Aud $fee.admin), (Format-Aud $fee.total))
    $mRows = @()
    foreach ($ml in @($co.fees.materials)) { $mRows += , @($ml.item, (Format-Aud ([decimal]$ml.amount))) }
    $mRows += , @('Total materials fee', (Format-Aud $fee.materials))
    $matBlocks += @{ kind = 'table'; title = "MATERIALS FEE  |  $($co.code)"; header = @('Item', 'Amount (AUD)'); rows = $mRows; right = @(1); totalRow = $true; widths = @(70, 30) }
    if ($fee.noInitial) { continue }
    $initRow = @($planRows | ? { $_.code -eq $co.code -and $_.number -eq 0 })[0]
    $initTitle = if ($co -eq $courseList[0]) { "INITIAL PAYMENT  |  DUE WITH YOUR SIGNED ACCEPTANCE" + $(if ($courseList.Count -gt 1) { "  |  $($co.code)" } else { '' }) } else { "INITIAL PAYMENT  |  $($co.code)  |  DUE BY $($initRow.due)" }
    $initBlocks += @{ kind = 'table'; title = $initTitle; labelCol = $true; right = @(1); totalRow = $true; widths = @(70, 30)
      rows = @(@('Administration fee (non-refundable)', (Format-Aud $fee.admin)), @('Tuition fee deposit', (Format-Aud $fee.initialTuition)), @('Materials fee deposit', (Format-Aud $fee.initialMaterials)), @('Total initial payment', (Format-Aud $fee.initial))) }
  }
  $gInit = $firstInitial
  if ($courseList.Count -gt 1) {
    $pkgRows += , @('Total for all courses', (Format-Aud $gT), (Format-Aud $gM), (Format-Aud $gA), (Format-Aud ($gT + $gM + $gA)))
    $blocks += @{ kind = 'table'; title = 'TOTAL FEES  |  ALL COURSES IN THIS OFFER'; header = @('Course', 'Tuition', 'Materials', 'Admin fee', 'Total'); rows = $pkgRows; right = @(1, 2, 3, 4); totalRow = $true; widths = @(36, 16, 16, 16, 16) }
  }
  $blocks += @{ kind = 'para'; note = $true; text = "The administration fee is non-refundable, except that ACI keeps only `$300 if a student visa applied for outside Australia is refused before the course starts. The tuition fee and materials fee are refundable only as set out in Part F $EMDASH Refund Policy." }
  $blocks += $matBlocks
  if (@($offerDoc.studentSupplies).Count) {
    $sRows = @(); foreach ($sup in @($offerDoc.studentSupplies)) { $sRows += , @($sup, '1') }
    $blocks += @{ kind = 'table'; title = 'ITEMS YOU MUST SUPPLY (NOT INCLUDED IN THE FEES)'; header = @('Item', 'Qty'); rows = $sRows; right = @(1); widths = @(85, 15) }
  }
  $blocks += $initBlocks
  $blocks += @{ kind = 'para'; note = $true; text = 'Your Confirmation of Enrolment (CoE) is issued once ACI has your signed agreement and this payment. ACI will not require you to pay more than 50 per cent of your tuition fees before your course starts. You may choose to pay more.' }
  [void](Add-Blocks $doc $cur $blocks $look)

  # ---- p6 payment options: no credit card
  $t14 = Find-Table $doc 'Payment Option'
  if (Remove-RowLike $t14 'Credit Card') { $report.Add('Credit Card payment option removed') }
  [void](Edit-ReplaceAll $doc "Monthly payment plans are available $EMDASH please contact the Accounts team before enrolment to arrange." 'Fees are payable by the initial payment and the monthly instalments set out in the Payment Plan.')

  # ---- p7 payment plan
  $pp = Find-Paragraph $doc 'Payment Plan'
  if (-not $pp) { throw "'Payment Plan' heading not found." }
  # the template forced the plan onto its own page; with the fee tables in, that
  # leaves a near-empty page, so let it follow on and give it the heading style
  $pp.Style = (Find-Paragraph $doc 'Course Fees Breakdown').Style
  $pp.Format.PageBreakBefore = 0
  $before = $pp.Previous()
  if ($before -and $before.Range.Text.Contains([string][char]12)) {
    $brk = $before.Range.Duplicate; $at12 = $brk.Text.IndexOf([string][char]12)
    $doc.Range($brk.Start + $at12, $brk.Start + $at12 + 1).Delete() | Out-Null
  }
  $pp.Range.InsertParagraphAfter()
  $cur = $doc.Range($pp.Range.End, $pp.Range.End)
  $cur.Paragraphs(1).Style = $doc.Styles.Item(-1)
  # the Course column only earns its place in a package
  $multi = $courseList.Count -gt 1
  $plan = @()
  [decimal]$planSum = 0
  foreach ($pr in $planRows) {
    $no = if ($pr.number) { [string]$pr.number } else { 'Initial' }
    $what = if ($pr.number) { $pr.description } else { 'Administration fee (non-refundable), tuition deposit and materials deposit' }
    $plan += , $(if ($multi) { @($no, $pr.code, $pr.due, $what, (Format-Aud $pr.amount)) } else { @($no, $pr.due, $what, (Format-Aud $pr.amount)) })
    $planSum += $pr.amount
  }
  $plan += , $(if ($multi) { @('', '', '', 'Total of all payments', (Format-Aud $planSum)) } else { @('', '', 'Total of all payments', (Format-Aud $planSum)) })
  $planHead = if ($multi) { @('No.', 'Course', 'Due date', 'What it is', 'Amount (AUD)') } else { @('No.', 'Due date', 'What it is', 'Amount (AUD)') }
  $counts = ($courseList | % { $n = [int]$_.instalments; if ($n -le 0) { $n = Get-RuleInstalments $offerDoc $_ }; "$($_.code): $n monthly instalments" + $(if ($_.firstInstalmentDate) { " from $($_.firstInstalmentDate)" } else { '' }) }) -join '; '
  [void](Add-Blocks $doc $cur @(
      @{ kind = 'para'; text = "Your fees are paid by an initial payment with your signed acceptance, then by monthly instalments due on the 1st of each month, starting on the 1st of the month after your course start date ($counts)." },
      @{ kind = 'table'; title = 'YOUR PAYMENT SCHEDULE'; header = $planHead; rows = $plan; right = @($planHead.Count - 1); totalRow = $true
        widths = $(if ($multi) { @(10, 13, 15, 42, 20) } else { @(10, 17, 51, 22) }) },
      @{ kind = 'para'; note = $true; text = 'Pay by bank cheque or direct deposit, using your full name as the payment reference. A late or missed payment charge applies as set out in Part H.' }
    ) $look)
  # heading and the blank paragraph under it travel with the intro and table
  $pp.Format.KeepWithNext = -1
  $nx = $pp.Next(); if ($nx -and -not $nx.Range.Text.Trim()) { $nx.Format.KeepWithNext = -1 }

  # ---- p1 offer at a glance and next steps, right after the offer header.
  # Every figure comes from the same plan and fee rows as pages 4-7.
  $AUDATE = 'dddd d MMMM yyyy'
  $glance = @(, @('Student', $fullName))
  foreach ($co in $courseList) {
    $fee = Get-CourseFees $co
    $inst = @($planRows | ? { $_.code -eq $co.code -and $_.number -gt 0 })
    $pre = if ($multi) { "$($co.code) " } else { '' }
    $dates = "{0} to {1}" -f (ConvertTo-LooDate $co.startDate).ToString($AUDATE, $AUD), (ConvertTo-LooDate $co.endDate).ToString($AUDATE, $AUD)
    if ($multi) {
      $glance += , @("$($co.code)", "$($co.title) (CRICOS $($co.cricos)), $($co.durationWeeks) weeks: $dates")
    } else {
      $glance += , @("Course", "$($co.code) $($co.title) (CRICOS $($co.cricos)), $($co.durationWeeks) weeks")
      $glance += , @("Course dates", $dates)
    }
    # three or more courses: the breakdown wraps to a second line per course and pushes the cover over a page
    # (ACI0018, user 27 Nov 2026), so the total only; the fee tables itemise it
    $feeLine = if ($courseList.Count -ge 3) { "{0} in total (itemised in the fee tables)" -f (Format-Aud $fee.total) } else { "{0} (tuition {1}, materials {2}, non-refundable administration fee {3})" -f (Format-Aud $fee.total), (Format-Aud $fee.tuition), (Format-Aud $fee.materials), (Format-Aud $fee.admin) }
    $glance += , @("${pre}Total course fees", $feeLine)
    $glance += , @("${pre}Monthly instalments", (("{0} x {1} on the 1st of each month, {2} to {3}" -f $inst.Count, (Format-Aud $inst[0].amount), $inst[0].due, $inst[-1].due) + $(if ($inst[-1].amount -ne $inst[0].amount) { " (last {0})" -f (Format-Aud $inst[-1].amount) } else { '' })))
  }
  $orientDate = (ConvertTo-LooDate $courseList[0].startDate).ToString($AUDATE, $AUD)
  $orientTime = Get-CellText $t11.Cell(3, 2); $orientWhere = Get-CellText $t11.Cell(4, 2)
  $glance += , @('Orientation', "$orientDate, $orientTime, $orientWhere")
  $glance += , @('Due with your signed acceptance', (Format-Aud $gInit))
  $expiry = $issue.AddDays(28)
  $firstDay = ConvertTo-LooDate $courseList[0].startDate
  # a start inside the 28-day validity means the student must return it before the start, not by expiry
  $returnBy = if ($firstDay -le $expiry) { "before your course starts on $($firstDay.ToString($AUDATE, $AUD))" } else { "by $($expiry.ToString($AUDATE, $AUD))" }
  $glance += , @('Accept this offer by', $expiry.ToString($AUDATE, $AUD) + $(if ($firstDay -le $expiry) { " (return it signed $returnBy)" } else { '' }))
  $steps = @(
    @('1', 'Read every page of this letter and the Written Agreement, including the refund policy in Part F. Ask us about anything that is unclear.'),
    @('2', 'Sign the Student Letter of Offer Acknowledgement, the OSHC consent, the NCVER Privacy Declaration and the Part K Student Declaration, and initial the bottom of every page.'),
    @('3', "Return all signed pages to admissions@culinaryadelaide.sa.edu.au $returnBy."),
    @('4', ("Pay the initial payment of {0} by direct deposit or bank cheque, using your full name as the reference. ACI then issues your Confirmation of Enrolment (CoE)." -f (Format-Aud $gInit))),
    @('5', ("Attend orientation on {0} at {1}, {2}. Bring your original passport, USI, CoE, entry documents and this signed agreement." -f $orientDate, $orientTime, $orientWhere))
  )
  # the summary goes on the cover (Add-Cover, below); the next steps follow the offer header
  $glanceBlock = @{ kind = 'table'; title = 'YOUR OFFER AT A GLANCE'; labelCol = $true; rows = $glance; widths = @(32, 68) }
  $cur = New-Cursor $doc $t1.Range.End
  [void](Add-Blocks $doc $cur @(
      @{ kind = 'table'; title = 'YOUR NEXT STEPS'; labelCol = $true; rows = $steps; widths = @(7, 93) }
    ) $look -AfterTable)

  # ---- p8-9 course details and units, one block per course
  $cdTables = @(Find-Tables $doc 'COURSE DETAILS')
  $udTables = @(Find-Tables $doc 'Course Description')
  for ($k = 0; $k -lt $courseList.Count; $k++) {
    $co = $courseList[$k]; $cd = $cdTables[$k]; $ud = $udTables[$k]
    Set-CellValue $cd.Cell(1, 1) ("COURSE DETAILS  |  {0} {1}  (CRICOS {2})" -f $co.code, $co.title, $co.cricos)
    Set-RowValue $cd 'Qualification' "$($co.code) $($co.title)"
    Set-RowValue $cd 'CRICOS Course Code' $co.cricos
    Set-RowValue $cd 'AQF Level' $co.aqfLevel
    Set-RowValue $cd 'Duration' $co.durationText
    Set-RowValue $cd 'Timetable Commitment' $co.timetable
    Set-RowValue $cd 'Delivery Mode' $co.deliveryMode
    Set-RowValue $cd 'Course Structure' $co.structure
    Set-RowValue $cd 'Assessment Methods' $co.assessmentMethods
    Set-RowValue $cd 'Licensing' $co.licensing
    Set-RowValue $cd 'Work Placement' $co.workPlacement
    # advanced standing: a course the profile offers only after an earlier one (culinary
    # SIT40521 after SIT30821, SIT50422 after SIT40521) gets its own row under Duration
    $std = Get-AdvancedStanding $prof $co $courseList
    if ($std) {
      $durRow = 0; for ($ri = 1; $ri -le $cd.Rows.Count; $ri++) { if ($cd.Rows($ri).Cells.Count -ge 2 -and (Get-CellText $cd.Rows($ri).Cells(1)) -like 'Duration*') { $durRow = $ri } }
      $cd.Rows($durRow).Select(); $word.Selection.InsertRowsBelow(1)
      Set-CellValue $cd.Cell($durRow + 1, 1) 'Advanced Standing'
      Set-CellValue $cd.Cell($durRow + 1, 2) $std.text
      foreach ($colNo in 1, 2) { $cd.Cell($durRow + 1, $colNo).Shading.BackgroundPatternColor = $cd.Cell($durRow - 1, $colNo).Shading.BackgroundPatternColor }
      $report.Add("$($co.code): advanced standing from $($std.from)")
    }
    $descPara = $ud.Cell(1, 1).Range.Paragraphs(2).Range
    $descPara.MoveEnd(1, -1) | Out-Null; $descPara.Text = $co.description
    $units = @($co.units)
    while ($ud.Rows.Count -lt $units.Count + 2) { [void]$ud.Rows.Add() }
    while ($ud.Rows.Count -gt $units.Count + 2) { $ud.Rows($ud.Rows.Count).Delete() }
    for ($u = 0; $u -lt $units.Count; $u++) {
      Set-CellValue $ud.Cell($u + 3, 1) $units[$u].code
      Set-CellValue $ud.Cell($u + 3, 2) $units[$u].title
      Set-CellValue $ud.Cell($u + 3, 3) $(if ($units[$u].credited) { "$($units[$u].type) - credit" } else { $units[$u].type })
    }
  }

  # ---- p10 and p23 printed student name
  $nameTables = @(Find-Tables $doc 'Student Name (printed)')
  if ($nameTables.Count -ne 2) { throw "Expected 2 'Student Name (printed)' tables, found $($nameTables.Count)." }
  foreach ($nt in $nameTables) { Set-RowValue $nt 'Student Name (printed)' $fullName }

  # ---- policy wording from the published Student Policies (Loo-Policy.ps1)
  foreach ($pd in (Set-PolicyText $doc (Format-Aud ([decimal]$courseList[0].fees.admin)) $prof.tradingName ($prof.website -replace '^www\.', ''))) { $report.Add("Policy: $pd") }

  # ---- refund table: the non-refundable fee is the administration fee
  $adminTxt = Format-Aud ([decimal]$courseList[0].fees.admin)
  [void](Edit-ReplaceAll $doc 'Application/Enrolment Fee of $300' "Application/Administration Fee of $adminTxt")
  [void](Edit-ReplaceAll $doc 'This does not include the non-refundable Application Fee.' 'This does not include the non-refundable Administration Fee.')

  # ---- Part H: no credit card surcharge
  $t27 = Find-Table $doc 'Fee Item'
  if (Remove-RowLike $t27 'Credit card surcharge') {
    # re-band so two white rows do not sit together where the row came out
    for ($ri = 2; $ri -le $t27.Rows.Count; $ri++) { $t27.Rows($ri).Shading.BackgroundPatternColor = $(if ($ri % 2 -eq 1) { $look.bandShade } else { 16777215 }) }
    $report.Add('Part H credit card surcharge removed')
  }

  # ---- template defects
  [void](Edit-ReplaceAll $doc 'Standards for RTOs 2015' 'Standards for RTOs 2025')
  [void](Edit-ReplaceAll $doc '28 calender days' '28 calendar days')
  [void](Edit-ReplaceAll $doc 'notify ACI of his or her contact details' 'notify ACI of their contact details')
  $j5b = $null; $seen = 0
  foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Text.Trim() -like "J5 $EMDASH *") { $seen++; if ($seen -eq 2) { $j5b = $pa; break } } }
  if ($j5b) {
    $pcn = $null
    foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Start -gt $j5b.Range.Start -and $pa.Range.Text.Trim() -eq 'PRIVACY COLLECTION NOTICE') { $pcn = $pa; break } }
    if ($pcn) { $doc.Range($j5b.Range.Start, $pcn.Range.Start).Delete() | Out-Null; $report.Add('Duplicate J5/J6 page removed') }
  }

  # ---- NCVER privacy declaration: its own signed page just before Part K (user, 27 Nov 2026).
  # The user's wording, with the letter's own trading name, so the gate's one-college check holds.
  $pkPara = $null; foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Text.Trim() -like "Part K $EMDASH*") { $pkPara = $pa; break } }
  if (-not $pkPara) { throw 'Part K heading not found: nowhere to put the NCVER privacy declaration.' }
  $tn = $prof.tradingName
  $decl = @(
    @('h', "Privacy Declaration $EMDASH NCVER"),
    @('p', "I agree that under the National Vocational Education and Training Regulator (Data Provision Requirements) Instrument 2020, $tn is required to collect personal information about me and to disclose that personal information to the National Centre for Vocational Education Research Ltd (NCVER)."),
    @('p', "My personal information (including the personal information contained on the enrolment form and my training activity data) may be used or disclosed by $tn for statistical, regulatory and research purposes. $tn may disclose my personal information for these purposes to third parties, including:"),
    @('b', 'Commonwealth and State or Territory government departments and authorised agencies;'),
    @('b', 'NCVER;'),
    @('b', 'Organisations conducting student surveys; and'),
    @('b', 'Researchers.'),
    @('p', 'Personal information disclosed to NCVER may be used or disclosed for the following purposes:'),
    @('b', 'issuing a Vocational Education and Training (VET) Statement of Attainment or VET Qualification, and populating authenticated VET Transcripts;'),
    @('b', 'facilitating statistics and research relating to education, including surveys;'),
    @('b', 'understanding how the VET market operates, for policy, workforce planning and consumer information; and'),
    @('b', 'administering VET, including program administration, regulation, monitoring and evaluation.'),
    @('p', 'I may receive an NCVER student survey which may be administered by a NCVER employee, agent or third-party contractor. I may opt out of the survey at the time of being contacted.'),
    @('p', "NCVER will collect, hold, use and disclose my personal information in accordance with the Privacy Act 1988 (Cth), the VET Data Policy and all NCVER policies and protocols (including those published on NCVER's website at www.ncver.edu.au).")
  )
  $declStart = $pkPara.Range.Start
  $doc.Range($declStart, $declStart).InsertBefore((($decl | % { $_[1] }) -join "`r") + "`r")
  $headStyle = $pkPara.Style
  $dp = $doc.Range($declStart, $declStart).Paragraphs(1)
  foreach ($item in $decl) {
    $r = $dp.Range
    if ($item[0] -eq 'h') { $dp.Style = $headStyle; $dp.PageBreakBefore = -1; $dp.KeepWithNext = -1 }
    else {
      $dp.Style = $doc.Styles.Item(-1); $dp.PageBreakBefore = 0
      $r.Font.Name = $look.font; $r.Font.Size = $look.size; $r.Font.Bold = 0; $r.Font.Color = $look.bodyColor
      $dp.SpaceBefore = 0; $dp.SpaceAfter = $(if ($item[0] -eq 'b') { 2 } else { 6 })
      if ($item[0] -eq 'b') { $r.ListFormat.ApplyBulletDefault() }
    }
    $dp = $dp.Next()
  }
  $pkPara = $dp   # Part K, now after the declaration
  $cur = New-Cursor $doc $pkPara.Range.Start
  [void](Add-Blocks $doc $cur @(@{ kind = 'table'; title = 'APPLICANT PRIVACY DECLARATION'; labelCol = $true; widths = @(32, 68)
        rows = @(@('Student Name', $fullName), @('Student Signature', ''), @('Date', '')) }) $look)
  $pkPara.PageBreakBefore = -1
  $report.Add("NCVER privacy declaration page added before Part K ($tn)")

  $report.Add("Tables: $(Set-BalancedTables $doc)")
  $flowed = Set-PageFlow $doc
  $report.Add("Page flow: $flowed fit-only page breaks removed, table rows kept whole")
  $gone = Set-ConsistentSpacing $doc
  $report.Add("Spacing made consistent ($gone stacked blank paragraphs removed)")

  $signed = Set-SignBoxes $doc $look
  $report.Add("$signed signature and date boxes highlighted")

  # ---- page 1 cover
  # contact details exactly as the template states them (offer header, privacy notice, delivery locations)
  $allText = $doc.Content.Text
  $pick = { param($pattern) $m = [regex]::Match($allText, $pattern); if (-not $m.Success) { throw "Contact detail not found in the template: $pattern" }; $m.Value.Trim() }
  $campus = Find-Table $doc 'Theory Classrooms'
  $facts = @{
    tradingName = $prof.tradingName; student = $fullName; issued = (Format-LooDate $issue); reference = $offerDoc.reference; photo = $courseList[0].image
    # four rows, every detail kept: a package's longer summary still leaves the cover on one page
    contacts = @(
      @('Phone', ("{0}  |  mobile {1}" -f (& $pick '08 \d{4} \d{4}'), (& $pick '04\d{2} \d{3} \d{3}'))),
      @('Email', ("{0} (admissions)  |  {1} (general enquiries)" -f (& $pick 'admissions@[a-z.]+\.au'), (& $pick 'info@[a-z.]+\.au'))),
      @('Website', (& $pick ([regex]::Escape($prof.website)))),
      @('Campus', ("{0} (theory classes)  |  {1} ({2})" -f (Get-CellText $campus.Cell(2, 1)), (Get-CellText $campus.Cell(2, 2)), (Get-CellText $campus.Cell(1, 2)).ToLower()))
    )
  }
  Add-Cover $doc $word $facts $courseList $look $glanceBlock
  $report.Add('Cover page added (banner, photo, offer at a glance, QR code)')
  Set-Letterhead $doc $look $prof   # last: it moves the institute name above the Bush Tukka line
  $report.Add('Offer header balanced')
  $fit = Set-TableFit $doc 'Fee Item' ''
  $report.Add("Part H fee table: $fit")

  $doc.Fields.Update() | Out-Null
  foreach ($sec in $doc.Sections) { foreach ($ft in $sec.Footers) { $ft.Range.Fields.Update() | Out-Null } }
  $doc.Save()
  $doc.ExportAsFixedFormat($pdfOut, 17)
  $pages = $doc.ComputeStatistics(2)
  $doc.Close($false)
} catch { Write-Host ("Build failed at line {0}: {1}" -f $_.InvocationInfo.ScriptLineNumber, $_.InvocationInfo.Line.Trim()) -ForegroundColor Red; throw } finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }   # never leave a hidden Word holding the letter

$report | % { "  $_" }
"pages: $pages"
"docx: $docxOut"
"pdf:  $pdfOut"

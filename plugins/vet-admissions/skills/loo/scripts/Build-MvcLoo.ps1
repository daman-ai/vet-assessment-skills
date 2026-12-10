<#
.SYNOPSIS
  Builds one student's MVC (Meridian Vocational College) Letter of Offer and
  International Student Written Agreement in MVC's own layout, as .docx and .pdf.

.DESCRIPTION
  MVC is a separate RTO and CRICOS provider (Golden Wattle Group Pty Ltd T/A
  Meridian Vocational College, RTO 45039, CRICOS 03551M), so its letters keep
  MVC's own document: the MVC letterhead, logo, watermark and MVC-CMS footer from
  assets\MVC-LOO-template.docx, and MVC's section order (letter, Acceptance of
  Offer Form, fees and payment, terms and conditions, declarations, acceptance).
  The body is written fresh on every build so that every clause matches the law
  and MVC's published policies (user, 29 Oct 2026):
    - National Code 2018 Std 3 written-agreement contents, Std 7 as amended
      (12-month transfer restriction to 30 June 2027, then 6 months), 8, 9, 10;
    - ESOS Act 2000 and the ESOS (Calculation of Refund) Instrument 2024;
    - Standards for RTOs 2025 Outcome Std 2.1/2.2 and the 30-day credential rule;
    - the Schedule 1 privacy notice (NVETR Data Provision Requirements 2020 s6H);
    - visa condition 8105 (48 hours a fortnight in session);
    - no card surcharge (RBA, from 1 Oct 2026): bank transfer and cash only.
  Course facts, fees (materials itemised) and the MVC-CMS document number come
  from assets\profiles\mvc.json; offer.json gives the student, the courses and
  their start dates, and may override any course field.
.PARAMETER Offer
  Path to the confirmed offer.json (college "MVC").
.PARAMETER OutDir
  Folder for the finished files.
#>
param(
  [Parameter(Mandatory)][string]$Offer,
  [Parameter(Mandatory)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
. (Join-Path $PSScriptRoot 'Loo-Word.ps1')
. (Join-Path $PSScriptRoot 'Loo-Policy.ps1')

$offerDoc = Read-OfferJson $Offer
$prof = Get-LooProfile $offerDoc
if ($prof.layout -ne 'mvc') { throw "Build-MvcLoo.ps1 writes MVC letters only; $($prof.college) uses Build-Loo.ps1." }
$st = $offerDoc.student
$fullName = Get-StudentFullName $offerDoc
$profCourses = @($prof.courses | % { $_ })

# every course takes MVC's published facts and fees from the profile unless offer.json gives its own
$courseList = @()
foreach ($oc in @($offerDoc.courses | % { $_ })) {
  $pc = @($profCourses | ? { $_.code -eq $oc.code })[0]
  if (-not $pc) { throw "$($oc.code) is not an MVC CRICOS course in profile mvc.json." }
  foreach ($prop in $pc.PSObject.Properties) { if (-not $oc.PSObject.Properties[$prop.Name] -or $null -eq $oc.($prop.Name) -or "$($oc.($prop.Name))" -eq '') { $oc | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value -Force } }
  if (-not $oc.initialPayment) { $oc | Add-Member -NotePropertyName initialPayment -NotePropertyValue $prof.initialPayment -Force }
  if (-not $oc.endDate) { $oc | Add-Member -NotePropertyName endDate -NotePropertyValue (Format-LooDate (Get-LooEndDate (ConvertTo-LooDate $oc.startDate) ([int]$oc.durationWeeks))) -Force }
  $courseList += $oc
}
$offerDoc.courses = $courseList
$planRows = Get-PaymentPlan $offerDoc
$issue = ConvertTo-LooDate $offerDoc.issueDate
$expiry = $issue.AddDays([int]$prof.offerValidDays)
$firstStart = ConvertTo-LooDate $courseList[0].startDate
$site = $prof.siteRoot -replace '^https?://', ''
$long = 'd MMMM yyyy'
$codes = @($courseList | % { $_.code })
$principal = $courseList[-1]

New-Item -ItemType Directory -Force $OutDir | Out-Null
$baseName = "{0} {1} - Letter of Offer - MVC - {2} - {3}" -f $st.familyName.Trim().ToUpper(), $st.givenNames.Trim(), ($codes -join ' + '), $issue.ToString('yyyy-MM-dd')
$docxOut = Join-Path (Resolve-Path $OutDir) "$baseName.docx"
$pdfOut = [IO.Path]::ChangeExtension($docxOut, '.pdf')
Copy-Item (Resolve-Path (Join-Path $PSScriptRoot "..\assets\$($prof.template)")) $docxOut -Force

# The ACI letter's design in the colours of MVC's logo (user, 29 Oct 2026: "same format as ACI, use the colour
# palette of the logo"), measured from the logo: blue #116BB2, yellow #F9D610, orange #EB8423, grey #6E6D71.
# Word colours are 0xBBGGRR. Bands and titles blue with white text, labels dark blue, body rows banded light
# blue, signing boxes framed orange on pale yellow, a yellow rule under each Part band.
$look = @{ font = 'Arial'; size = 9.5
  headShade = 11692817; headColor = 16777215; labelColor = 8670987; bandShade = 16380392; ruleColor = 15520695
  bodyColor = 2500134; noteColor = 7433582; tableWidth = 451; leftIndent = 0
  noticeShade = 14022399; accentShade = 2327787; accentText = 942008; yellow = 1103609 }

$script:lastTable = $false
function Write-Heading([string]$text, [int]$level = 1) {
  $script:cur.InsertBefore("$text`r")
  $hr = $doc.Range($script:cur.Start, $script:cur.End - 1)
  $hr.Style = $doc.Styles.Item(-1)
  $hr.Font.Name = 'Arial'; $hr.Font.Bold = 1; $hr.Font.Italic = 0
  if ($level -eq 1) {
    # a Part band like the ACI letter's: white on MVC blue, with a yellow rule under it
    $hr.Font.Size = [single]12; $hr.Font.Color = $look.headColor
    $hr.ParagraphFormat.Shading.BackgroundPatternColor = $look.headShade
    $bd = $hr.ParagraphFormat.Borders.Item(-3); $bd.LineStyle = 1; $bd.LineWidth = 18; $bd.Color = $look.yellow
    $hr.ParagraphFormat.SpaceBefore = [single]14; $hr.ParagraphFormat.SpaceAfter = [single]6
  } else {
    $hr.Font.Size = [single]10.5; $hr.Font.Color = $look.labelColor
    $bd = $hr.ParagraphFormat.Borders.Item(-3); $bd.LineStyle = 1; $bd.LineWidth = 4; $bd.Color = $look.ruleColor
    $hr.ParagraphFormat.SpaceBefore = [single]8; $hr.ParagraphFormat.SpaceAfter = [single]4
  }
  $hr.ParagraphFormat.KeepWithNext = -1; $hr.ParagraphFormat.Alignment = 0
  $script:cur = $doc.Range($script:cur.End, $script:cur.End); $script:lastTable = $false
}
function Write-Para([string]$text, [switch]$Note, [switch]$Bold, [switch]$Italic, [switch]$Center) {
  $script:cur = Add-Blocks $doc $script:cur @(@{ kind = 'para'; text = $text; note = [bool]$Note; bold = [bool]$Bold }) $look
  $pr = $doc.Range($script:cur.Start - 1, $script:cur.Start - 1).Paragraphs(1).Range
  if ($Italic) { $pr.Font.Italic = 1 }
  if ($Center) { $pr.ParagraphFormat.Alignment = 1 }
  $pr.ParagraphFormat.KeepWithNext = 0
  $script:lastTable = $false
}
function Write-List([string[]]$items, [switch]$Numbered) {
  foreach ($it in $items) {
    $script:cur.InsertBefore("$it`r")
    $br = $doc.Range($script:cur.Start, $script:cur.End - 1)
    $br.Style = $doc.Styles.Item('List Paragraph'); $br.Font.Name = 'Arial'; $br.Font.Size = [single]$look.size; $br.Font.Color = $look.bodyColor; $br.Font.Bold = 0; $br.Font.Italic = 0
    if ($Numbered) { $br.ListFormat.ApplyNumberDefault() } else { $br.ListFormat.ApplyBulletDefault() }
    $br.ParagraphFormat.SpaceAfter = 2; $br.ParagraphFormat.SpaceBefore = 0
    $script:cur = $doc.Range($script:cur.End, $script:cur.End)
  }
  $script:lastTable = $false
}
function Write-Table($blk) {
  $script:cur = Add-Blocks $doc $script:cur @($blk) $look -AfterTable:$script:lastTable; $script:lastTable = $true
}
function Write-PageBreak {
  $script:cur.InsertBreak(7)
  $script:cur = $doc.Range($script:cur.End, $script:cur.End); $script:lastTable = $false
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
$report = New-Object System.Collections.Generic.List[string]
try {
  $doc = $word.Documents.Open($docxOut, $false, $false)
  try { $doc.Final = $false } catch {}
  $doc.TrackRevisions = $false

  # ---- keep MVC's page-1 header (logo, watermark) and MVC-CMS footer; clear the body
  $hdrKeep = $word.Documents.Add(); $hdrKeep.Content.FormattedText = $doc.Sections.Item(1).Headers.Item(1).Range.FormattedText
  $doc.Range().Delete() | Out-Null
  $doc.Sections.Item(1).Headers.Item(1).Range.FormattedText = $hdrKeep.Content.FormattedText
  $hdrKeep.Close(0)
  $ps = $doc.Sections.Item(1).PageSetup; $ps.Orientation = 0; $ps.LeftMargin = 72; $ps.RightMargin = 72
  $doc.Paragraphs(1).Style = $doc.Styles.Item(-1)

  # ---- MVC-CMS document control (MVC's register in the profile, separate from ACI's NovaCore numbers)
  $docCtl = Get-DocControl $prof $codes
  $bf = [System.Reflection.BindingFlags]
  foreach ($cp in $doc.CustomDocumentProperties) {
    $cpName = [System.__ComObject].InvokeMember('Name', $bf::GetProperty, $null, $cp, $null)
    if ($docCtl.props.$cpName) { [void][System.__ComObject].InvokeMember('Value', $bf::SetProperty, $null, $cp, @([string]$docCtl.props.$cpName)) }
  }
  $report.Add("Footer: MVC-CMS Doc# $($docCtl.props.cmsDocNumber) Ver# $($docCtl.props.cmsRevision) ($($docCtl.key))")
  $script:cur = $doc.Range(0, 0)

  # =================== OFFER HEADER (opens page 2; the cover goes above it at the end) ===================
  $script:cur.InsertBefore("`r")
  $ht = $doc.Tables.Add($doc.Range($script:cur.Start, $script:cur.Start), 1, 1)
  $ht.Rows.LeftIndent = 0; $ht.Columns(1).Width = $look.tableWidth; $ht.Borders.Enable = 0
  foreach ($edge in -1, -2, -3, -4) { $bd = $ht.Borders.Item($edge); $bd.LineStyle = 1; $bd.LineWidth = 4; $bd.Color = $look.ruleColor }
  $bd = $ht.Borders.Item(-1); $bd.LineWidth = 18; $bd.Color = $look.headShade
  $ht.Shading.BackgroundPatternColor = $look.bandShade; $ht.TopPadding = 8; $ht.BottomPadding = 8; $ht.LeftPadding = 10; $ht.RightPadding = 10
  $hc = $ht.Cell(1, 1)
  $hdrLines = @(
    @($prof.entity, 11, $look.labelColor, 1),
    @(("{0}  |  {1}  |  {2}" -f $prof.mainCampus, $prof.phone, $prof.website), 9, $look.bodyColor, 0),
    @(("ABN {0}  |  RTO {1}  |  CRICOS Provider {2}" -f $prof.abn, $prof.rto, $prof.cricos), 9, $look.bodyColor, 0),
    @('CONDITIONAL LETTER OF OFFER AND INTERNATIONAL STUDENT WRITTEN AGREEMENT', 10.5, $look.headShade, 1))
  $hc.Range.Text = ($hdrLines | % { $_[0] }) -join "`r"
  for ($hi = 0; $hi -lt $hdrLines.Count; $hi++) {
    $hp = $hc.Range.Paragraphs($hi + 1).Range
    $hp.Font.Name = 'Arial'; $hp.Font.Size = [single]$hdrLines[$hi][1]; $hp.Font.Color = $hdrLines[$hi][2]; $hp.Font.Bold = $hdrLines[$hi][3]
    $hp.ParagraphFormat.Alignment = 1; $hp.ParagraphFormat.SpaceAfter = 0; $hp.ParagraphFormat.SpaceBefore = [single]$(if ($hi -eq 3) { 6 } else { 0 })
  }
  # a real paragraph between the header and the next table, or Word joins the two tables
  $after = $doc.Range($ht.Range.End, $ht.Range.End); $after.InsertBefore("`r")
  $gp = $doc.Range($after.Start, $after.Start + 1); $gp.Font.Size = [single]6; $gp.ParagraphFormat.SpaceBefore = 0; $gp.ParagraphFormat.SpaceAfter = 0
  $script:cur = $doc.Range($after.End, $after.End); $script:lastTable = $false
  Write-Table @{ kind = 'table'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Date of offer', $issue.ToString($long, $AUD)),
      @('Offer valid until', ("{0} ({1} days from the date of offer)" -f $expiry.ToString($long, $AUD), $prof.offerValidDays)),
      @('Reference', [string]$offerDoc.reference)) }
  Write-Para "This document contains your offer of a place at $($prof.entity) (MVC) and the terms and conditions of your enrolment. When you sign it, it becomes a binding written agreement between you and MVC. Read every page before you sign. There is no charge for this offer letter."
  Write-Para 'This written agreement, and the right to make complaints and seek appeals of decisions and action under various processes, does not affect the rights of the student to take action under the Australian Consumer Law if the Australian Consumer Law applies.' -Bold -Italic
  Write-Para ("Dear {0}," -f $st.firstName)
  Write-Para ("Thank you for applying to MVC. We have assessed your application and the documents you provided, and we are pleased to offer you a place in the course{0} below. Your course details, dates and fees are in the Acceptance of Offer Form that follows, and the terms and conditions of your enrolment are in this agreement." -f $(if ($courseList.Count -gt 1) { 's' } else { '' }))
  $sumRows = @(); foreach ($co in $courseList) { $sumRows += , @($co.code, $co.cricos, $co.title, "$($co.durationWeeks)", $co.startDate, $co.endDate) }
  Write-Table @{ kind = 'table'; title = 'YOUR COURSE' + $(if ($courseList.Count -gt 1) { 'S (PACKAGE)' } else { '' }); header = @('Code', 'CRICOS', 'Course', 'Weeks', 'Start date', 'End date'); rows = $sumRows; widths = @(13, 12, 39, 8, 14, 14) }
  if ($courseList.Count -gt 1) { Write-Para "Your principal course is $($principal.code) $($principal.title), the last course in this package. Each course has its own Confirmation of Enrolment (CoE)." -Note }
  $locRows = @(, @('Main campus (classes, student support, administration)', $prof.mainCampus))
  if (@($courseList | ? { $_.code -like 'SIT*' }).Count) { $locRows += , @('Kitchen campus (practical training and assessment)', $prof.kitchenCampus) }
  Write-Table @{ kind = 'table'; title = 'WHERE YOU STUDY'; labelCol = $true; widths = @(38, 62); rows = $locRows }
  Write-Table @{ kind = 'table'; title = 'COMPULSORY ORIENTATION'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Date', $firstStart.ToString("dddd $long", $AUD)), @('Time', $prof.orientationTime), @('Location', $prof.mainCampus),
      @('What happens', 'Your timetable, campus and kitchen tours, MVC policies, support services, life and safety in Adelaide, your rights at work, and how to make a complaint.')) }
  Write-Table @{ kind = 'table'; title = 'YOUR NEXT STEPS  |  TO ACCEPT THIS OFFER'; labelCol = $true; widths = @(7, 93); rows = @(
      @('1', 'Read every page of this agreement, the MVC Student Handbook and the policies it names. Ask us about anything you do not understand.'),
      @('2', 'Complete and sign Part A, the Applicant''s Declarations (Part L) and the Acceptance (Part M).'),
      @('3', ("Pay the initial payment of {0} by bank transfer (Part C). Do not pay anyone else: education agents are not authorised to collect fees for MVC." -f (Format-Aud (Get-CourseFees $courseList[0]).initial))),
      @('4', 'Email a clear copy of your passport photo page.'),
      @('5', 'Arrange Overseas Student Health Cover (OSHC) for your whole stay with an approved insurer before you apply for your visa, and send us the policy details. MVC does not arrange OSHC.'),
      @('6', ("Return everything to {0} by {1}. If we do not receive your acceptance by then, this offer lapses." -f $prof.admissionsEmail, $expiry.ToString($long, $AUD)))) }
  Write-Para 'When we have your signed agreement and initial payment, we issue your Confirmation of Enrolment. If anything in this letter is wrong, or you want a different start date, tell us in writing and we will reissue it.'
  Write-Para "If you have any questions, contact $($prof.admissionsEmail) or $($prof.phone)."
  Write-Para 'Yours sincerely'
  Write-Para $prof.signatory
  $sig = $doc.Range($script:cur.Start - 1, $script:cur.Start - 1).Paragraphs(1).Range; $sig.Font.Name = 'Vladimir Script'; $sig.Font.Size = [single]16
  Write-Para "$($prof.signatoryTitle), $($prof.tradingName)"

  # =================== ACCEPTANCE OF OFFER FORM ===================
  Write-Heading "Part A $EMDASH Acceptance of Offer: Your Details"
  Write-Table @{ kind = 'table'; title = 'STUDENT PERSONAL DETAILS'; labelCol = $true; widths = @(36, 64); rows = @(
      @('Family name', $st.familyName), @('Given name(s)', $st.givenNames), @('Date of birth', $st.dob), @('Gender', $st.gender),
      @('Nationality', $st.nationality), @('Residential address', $st.address), @('Phone', $st.phone), @('Email', $st.email),
      @('Passport number', $st.passportNumber), @('Passport expiry date', $st.passportExpiry), @('Visa subclass and expiry', ("{0}; {1}" -f $st.visaSubclass, $st.visaExpiry)),
      @('Overseas Student Health Cover (OSHC)', $st.oshc), @('Education agent', $st.agent), @('Emergency contact', $st.emergencyContact),
      @('Emergency contact phone', $st.emergencyPhone), @('Unique Student Identifier (USI)', $st.usi), @('Airport pick-up', $(if ($st.airportPickup) { $st.airportPickup } else { 'Not requested' }))) }
  Write-Para "You must tell MVC of any change to your address, phone, email or emergency contact within 7 days of the change, by email to $($prof.admissionsEmail)." -Note
  Write-Para "MVC enrols students who are $($prof.minimumAge) or over when their course starts. MVC does not enrol students under $($prof.minimumAge) and does not approve accommodation and welfare arrangements for younger students." -Note

  Write-Heading "Part B $EMDASH Your Course"
  foreach ($co in $courseList) {
    $std = Get-AdvancedStanding $prof $co $courseList
    $rows = @(
      @('Course', "$($co.code) $($co.title)"), @('CRICOS course code', $co.cricos), @('AQF level', $co.aqfLevel),
      @('Duration', $co.durationText), @('Start date', (ConvertTo-LooDate $co.startDate).ToString("dddd $long", $AUD)), @('Expected end date', (ConvertTo-LooDate $co.endDate).ToString("dddd $long", $AUD)),
      @('Study schedule', 'Full time: 20 scheduled hours a week, Monday to Friday between 9:00 AM and 5:00 PM, plus at least 5 hours a week of structured self-paced study. Your timetable and term breaks are given to you in writing at orientation, and changes are notified at least 2 weeks ahead.'),
      @('Mode of study and locations', $co.deliveryMode),
      @('Third-party arrangements', 'None. MVC delivers all training and assessment itself.'),
      @('Work placement', $co.workPlacement),
      @('Language of instruction', 'English'),
      @('Assessment', $co.assessmentMethods),
      @('Licensing', $co.licensing),
      @('English entry requirement', 'IELTS 6.0 overall, or PTE Academic 47 overall, or the equivalent shown on the Department of Home Affairs website, or Australian Core Skills Framework Level 3 in reading, writing, oral communication and numeracy on MVC''s review.'),
      @('Before you enrol', 'Before MVC confirms your enrolment or takes any fee, you complete MVC''s language, literacy, numeracy and digital skills (LLND) review. MVC tells you whether the course suits you and what support it will give you.'))
    if ($std) { $rows += , @('Advanced standing', $std.text) }
    Write-Table @{ kind = 'table'; title = "COURSE DETAILS  |  $($co.code)"; labelCol = $true; widths = @(30, 70); rows = $rows }
    Write-Para $co.description -Note
    $uRows = @(); foreach ($u in @($co.units | % { $_ })) { $uRows += , @($u.code, $u.title, $u.type) }
    Write-Table @{ kind = 'table'; title = "UNITS OF COMPETENCY  |  $($co.code)"; header = @('Unit code', 'Unit title', 'Type'); rows = $uRows; widths = @(17, 69, 14) }
  }

  Write-Heading 'Conditions of enrolment' 2
  Write-List @(
    'You must meet the conditions of your student visa throughout your enrolment.',
    'You must make satisfactory course progress and complete your course within the duration on your CoE (Part G).',
    'Until 30 June 2027 you cannot transfer to another registered provider until you have completed 12 months of your principal course, unless MVC releases you or another exception applies; from 1 July 2027 this period is 6 months (Part F).',
    'If you are enrolled in another course at the same time, you must meet the requirements of every course, including course progress.',
    'You must follow the MVC Student Code of Conduct and pay your fees by the due dates in your payment schedule.',
    'You must bring a fully charged laptop or tablet to every class.',
    'MVC may change class days or times; we give you at least 2 weeks'' notice in writing.')

  # =================== FEES AND PAYMENT ===================
  Write-Heading "Part C $EMDASH Fees and Payment"
  $feeRows = @(); [decimal]$gt = 0; [decimal]$gm = 0; [decimal]$ga = 0; [decimal]$gtot = 0
  foreach ($co in $courseList) { $f = Get-CourseFees $co; $feeRows += , @("$($co.code) $($co.title)", (Format-Aud $f.tuition), (Format-Aud $f.materials), (Format-Aud $f.admin), (Format-Aud $f.total)); $gt += $f.tuition; $gm += $f.materials; $ga += $f.admin; $gtot += $f.total }
  if ($courseList.Count -gt 1) { $feeRows += , @('Total, all courses', (Format-Aud $gt), (Format-Aud $gm), (Format-Aud $ga), (Format-Aud $gtot)) }
  Write-Table @{ kind = 'table'; title = 'COURSE FEES (AUD)'; header = @('Course', 'Tuition', 'Materials', 'Application fee', 'Total'); rows = $feeRows; right = @(1, 2, 3, 4); totalRow = ($courseList.Count -gt 1); widths = @(40, 15, 14, 16, 15) }
  Write-Para 'All fees are in Australian dollars and are GST-free. The $250 application fee is non-refundable, except as set out in Part D. Your tuition and materials fees are fixed for the courses in this agreement and will not increase while you remain enrolled in them.' -Note
  foreach ($co in $courseList) {
    $mRows = @(); foreach ($m in @($co.fees.materials | % { $_ })) { $mRows += , @($m.item, (Format-Aud ([decimal]$m.amount))) }
    $mRows += , @('Total materials fee', (Format-Aud (Get-CourseFees $co).materials))
    Write-Table @{ kind = 'table'; title = "MATERIALS  |  $($co.code)"; header = @('Item', 'Amount'); rows = $mRows; right = @(1); totalRow = $true; widths = @(75, 25) }
  }
  $f0 = Get-CourseFees $courseList[0]
  Write-Table @{ kind = 'table'; title = "INITIAL PAYMENT  |  DUE WITH YOUR SIGNED ACCEPTANCE  |  $($courseList[0].code)"; labelCol = $true; right = @(1); totalRow = $true; widths = @(70, 30); rows = @(
      @('Application fee (non-refundable)', (Format-Aud $f0.admin)), @('Tuition fee deposit', (Format-Aud $f0.initialTuition)), @('Total initial payment', (Format-Aud $f0.initial))) }
  Write-Para 'MVC will not ask you to pay more than 50 per cent of your tuition fees before your course starts; you may choose to pay more. Each later course in a package takes its own initial payment 14 days before it starts, as shown in your payment schedule.' -Note
  $pRows = @(); [decimal]$pt = 0
  foreach ($pr in $planRows) {
    $what = if ($pr.number -eq 0) { "Initial payment for $($pr.code): application fee and tuition deposit" } else { "$($pr.code) $($pr.description)" }
    $pRows += , @($(if ($pr.number) { "$($pr.number)" } else { 'Initial' }), $pr.due, $what, (Format-Aud $pr.amount)); $pt += $pr.amount
  }
  $pRows += , @('', '', 'Total of all payments', (Format-Aud $pt))
  Write-Table @{ kind = 'table'; title = 'YOUR PAYMENT SCHEDULE'; header = @('No.', 'Due date', 'What it is', 'Amount (AUD)'); rows = $pRows; right = @(3); totalRow = $true; widths = @(9, 20, 52, 19) }
  Write-Para 'Instalments are due on the 1st of each month, starting on the 1st of the month after each course starts. Each instalment pays for the study period in which it falls.' -Note
  Write-Table @{ kind = 'table'; title = 'PAYMENT OPTIONS (NO SURCHARGE)'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Bank transfer', ("Account name: {0}; BSB {1}; Account {2}; {3}, {4}; SWIFT {5}" -f $prof.bank.accountName, $prof.bank.bsb, $prof.bank.account, $prof.bank.bank, $prof.bank.branch, $prof.bank.swift)),
      @('Cash', "At reception, $($prof.mainCampus)"),
      @('Payment reference', 'Your full name and course code'),
      @('Important', 'MVC does not take card payments or card details. Pay only to MVC''s account above: education agents are not authorised to collect fees for MVC. Bank charges for sending money are yours to pay. MVC cannot process any payment until it has your signed agreement.')) }
  Write-Table @{ kind = 'table'; title = 'OTHER FEES AND CHARGES (AUD)'; header = @('Fee', 'Amount'); right = @(1); widths = @(78, 22); rows = @(
      @('Recognition of prior learning (RPL), per unit, as set out in MVC''s Schedule of Fees', 'Per unit'),
      @('Re-assessment of a missed practical assessment', '$200'), @('Re-assessment of a missed theory assessment', '$150'),
      @('Reissue of a CoE at your request', '$250'), @('Change of course and new CoE at your request', '$250'), @('Change of class or group at your request', '$100'),
      @('Replacement qualification or statement of attainment', '$50'), @('Additional statement of attainment (one free each term)', '$50'), @('Replacement student ID card', '$50'),
      @('Late or missed payment (per overdue instalment)', '$200'), @('Dishonoured payment', '$100'),
      @('International transfer of a refund (not charged on a refund for visa refusal or MVC default)', '$50'),
      @('Airport pick-up (optional; refunded if your visa is refused or you cancel before arrival)', '$150')) }
  Write-Para 'Complaints and appeals to MVC, including appeals against assessment decisions, are free. If MVC refers an unpaid debt to a collection agency, you may have to pay reasonable collection costs. MVC gives you at least 4 weeks'' written notice of any change to these other fees, and a change never applies to a service you have already paid for.' -Note

  # =================== TERMS AND CONDITIONS ===================
  Write-Heading "Part D $EMDASH Terms and Conditions: Refunds"
  Write-Para "This Letter of Offer, the Acceptance of Offer Form and these Terms and Conditions together form your written agreement with $($prof.entity). They set out the services MVC provides, the fees you pay, and your rights and obligations. MVC's full policies are published at $site/policies, but the terms that bind you are all set out in this agreement."


  Write-Para 'Refunds are paid under this agreement, the Education Services for Overseas Students Act 2000 (ESOS Act) and the Education Services for Overseas Students (Calculation of Refund) Instrument 2024. Each course in a package is treated separately.'
  Write-Table @{ kind = 'table'; title = 'IF YOU WITHDRAW OR YOUR VISA IS REFUSED'; header = @('What happens', 'Refund'); widths = @(48, 52); rows = @(
      @('Your student visa is refused before your course starts', 'All tuition and non-tuition fees MVC received for the course, less the smaller of 5% of those fees or $500. Send the refusal letter with your refund application.'),
      @('You withdraw in writing 28 days or more before your course starts', '85% of the tuition fees paid. The $250 application fee is not refunded.'),
      @('You withdraw in writing less than 28 days before your course starts', '50% of the tuition fees paid. The $250 application fee is not refunded.'),
      @('You withdraw, or your enrolment is cancelled, after your course starts', 'No refund for that course.'),
      @('Your student visa (including a renewal) is refused after your course starts and you cannot continue', 'The tuition fees you paid for the period you cannot study: weekly tuition fee x weeks in the default period.'),
      @('You cancel within the 2 business days cooling-off period after you sign and return this agreement', 'All money you paid, except the $250 application fee.')) }
  Write-Table @{ kind = 'table'; title = 'IF MVC CANNOT DELIVER YOUR COURSE (PROVIDER DEFAULT)'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Within 14 days', 'If MVC cannot start your course on the agreed date, or stops delivering it before you finish, and you have not withdrawn, MVC will within 14 days either offer you a place in a suitable alternative course at no extra cost, which you may accept or refuse in writing, or refund all unused tuition fees and the $250 application fee, with no deductions.'),
      @('Tuition Protection Service', 'If MVC does not do this, the Australian Government''s Tuition Protection Service (TPS) will help you find another course or get a refund of unused tuition fees: www.tps.gov.au.')) }
  Write-List @(
    "Apply for a refund in writing to $($prof.admissionsEmail) on MVC's refund application form, with your bank details. MVC pays approved refunds within 4 weeks of receiving your written application, with a statement of how the refund was calculated.",
    'Tuition fees you have prepaid for a later course in your package that has not started are refunded under the before-start terms above.',
    'MVC always pays the refunds this agreement and the ESOS Act require. The CEO may approve a larger refund in exceptional circumstances.',
    'If MVC refuses a refund, it gives you its reasons in writing and you may appeal (Part H).')

  Write-Heading "Part E $EMDASH Deferral, Suspension and Cancellation"
  Write-List @(
    'You may ask in writing, on MVC''s Deferral, Suspension, Cancellation and Withdrawal (DSCW) form with evidence, to defer your start or suspend your studies for compassionate or compelling circumstances beyond your control, such as serious illness or injury, the death of a close family member, a major political upheaval or natural disaster in your home country, a traumatic experience, or a delay in your visa. Apply for a suspension at least 10 working days before it would start, unless it is an emergency.',
    'MVC may suspend or cancel your enrolment for misbehaviour, for not paying fees you owe, or for not meeting the conditions of this agreement. Course progress reporting is set out in Part G.',
    'Before MVC suspends or cancels your enrolment it writes to you with its intention and reasons, and you have 20 working days to appeal. The suspension or cancellation does not take effect until the internal appeal is finished, unless your health or wellbeing, or that of others, is at risk.',
    'MVC reports any deferral, suspension or cancellation to the Department of Education through PRISMS. This may affect your visa, so contact the Department of Home Affairs for advice.',
    'To withdraw, complete the DSCW form. Refunds follow the refund terms above. Fees for a study period that has already started remain payable.')

  Write-Heading "Part F $EMDASH Transfer to Another Provider"
  Write-List @(
    'Until 30 June 2027 you cannot transfer to another registered provider until you have completed 12 months of your principal course; from 1 July 2027 this period is 6 months. This applies to students already enrolled who have not yet completed 12 months.',
    'Before then you need a release from MVC, unless MVC or your course stops being registered, MVC is sanctioned so that you cannot continue, or a government sponsor supports the change in writing. Apply in writing with a valid offer from the other provider. MVC decides within 10 working days.',
    'MVC grants a release where the transfer is in your best interests, including where you will be reported for unsatisfactory course progress even after intervention, there are compassionate or compelling circumstances, MVC has not delivered your course as agreed, your reasonable expectations are not being met, you were misled by MVC or an agent, or an appeal decides you should be released.',
    'A release is free. MVC records it in PRISMS and advises you to check your visa with the Department of Home Affairs. If MVC refuses, it gives you its reasons in writing and you have 20 working days to appeal; the refusal is not finalised until the appeal is decided.',
    'If you are already studying with another Australian provider, MVC pays no commission or other benefit to an education agent for your enrolment. Tell MVC if an agent asks you for money for it.')

  Write-Heading "Part G $EMDASH Course Progress and Attendance"
  Write-List @(
    'You make satisfactory course progress in a study period (each term in your timetable) when you are assessed competent in more than 50% of the units you attempt in that period. If you are not yet competent in 50% or more, MVC contacts you and puts in place an intervention strategy with extra support.',
    'If your progress is unsatisfactory in two consecutive study periods despite the intervention strategy, MVC writes to you with its intention to report you to the Department of Education, its reasons, and your 20 working days to appeal. MVC reports you only after the appeal process has finished, or you have not appealed, or you have withdrawn your appeal. A report may lead to the cancellation of your visa.',
    'You must complete your course within the duration on your CoE. MVC extends it only for compassionate or compelling circumstances, an intervention strategy, or an approved deferral or suspension.',
    'MVC records attendance at every class to support your progress and contacts you if your attendance falls below 80%. MVC does not report students for attendance unless the regulator requires it to.',
    'No more than one-third of your course may be delivered online, and you must study at least one unit face to face in every study period.')

  Write-Heading "Part H $EMDASH Complaints and Appeals"
  Write-List @(
    "You can make a complaint, or appeal a decision MVC makes about you (including an assessment result, a refund, a transfer request, or a decision to report, suspend or cancel your enrolment), in writing to $($prof.infoEmail) or on MVC's complaint form. Lodge it within 20 working days of the event or decision. It is free.",
    'MVC acknowledges your complaint in writing, starts assessing it within 10 working days and aims to resolve it within 15 working days, giving you a written outcome with reasons. Someone not involved in the matter handles it, and you may bring a support person. Your enrolment continues while it is dealt with.',
    'If the outcome is in your favour, MVC puts it into effect straight away and tells you what it has done.',
    'If you are not satisfied, you can take your complaint or appeal to the Overseas Students Ombudsman, free and independent: www.ombudsman.gov.au, 1300 362 072. MVC writes to you about this option when its internal process ends and carries out any recommendation the Ombudsman makes.',
    'You can also contact the South Australian Skills Commission (skillscommission.sa.gov.au, 1800 006 488), the Australian Skills Quality Authority, MVC''s regulator (www.asqa.gov.au), or the National Training Complaints Hotline (13 38 73).')

  Write-Heading "Part I $EMDASH Student Support, Credit and Your Qualification"
  Write-Heading 'Student support and wellbeing' 2
  Write-List @(
    "MVC's Student Support Officers help with study skills, language, literacy, numeracy and digital support, reasonable adjustments for disability, accommodation, settling into Adelaide, and personal or wellbeing concerns, and refer you to counselling, legal, health and emergency services. They are at the main campus Monday to Friday, 8:30 AM to 5:00 PM: phone $($prof.officePhone) or $($prof.phone), email $($prof.infoEmail).",
    "In an emergency phone 000. For a critical incident after hours, phone MVC on $($prof.phone).",
    'Support, information and referrals are free. External services may charge their own fees.')

  Write-Heading 'Credit, assessment and your qualification' 2
  Write-List @(
    'If you hold units or a qualification that match units in your course, you can apply for credit transfer (free) or recognition of prior learning (fee per unit). Credit granted before your CoE is issued may shorten your course and reduce your fees; MVC confirms the new duration and fees in writing.',
    'You must give MVC a valid Unique Student Identifier (USI) before MVC can issue your qualification. Creating a USI is free at www.usi.gov.au, and MVC can create one for you with your permission.',
    'MVC issues your qualification or statement of attainment within 30 calendar days after you complete the course requirements, provided you have paid all fees you owe.')

  Write-Heading "Part J $EMDASH Your Student Visa"
  Write-List @(
    'You must not work more than 48 hours a fortnight while your course is in session. You can work unlimited hours during scheduled course breaks. Work rules can change: check the Department of Home Affairs website.',
    'You must stay enrolled in a CRICOS-registered course, make satisfactory course progress, and keep OSHC for your whole stay. You do not need OSHC if you are a Norwegian student covered by the Norwegian National Insurance Scheme, a Swedish student covered by Kammarkollegiet, or a Belgian student covered under the Reciprocal Health Care Agreement.',
    'You must keep enough money to support your study and stay, and keep school arrangements for any school-age dependants who join you for more than 3 months.',
    'You must tell MVC your residential address in Australia within 7 days of arriving, and any change to your address, phone, email or emergency contact within 7 days.',
    'For current visa conditions see immi.homeaffairs.gov.au or phone 131 881.')

  Write-Heading "Part K $EMDASH Your Rights, ESOS and Privacy"
  Write-Heading 'The ESOS framework and tuition protection' 2
  Write-Para 'The Education Services for Overseas Students (ESOS) framework protects your rights as an international student, including your right to receive the education you paid for. See www.education.gov.au/esos-framework. Your tuition fees are protected by the Tuition Protection Service.'
  Write-Para 'Information you give MVC can be provided, in certain circumstances, to the Australian Government and designated authorities and, if relevant, the Tuition Protection Service. In other instances, information collected about you cannot be disclosed without your consent unless authorised or required by law (ESOS Act 2000 s19).'
  Write-Para "In a medical emergency where you cannot speak for yourself, you authorise MVC to arrange urgent medical care for you. You are responsible for its cost, including ambulance fees."

  Write-Heading 'Privacy' 2
  Write-Para "MVC collects your personal information to assess your application, enrol you, manage your studies and meet its obligations under the ESOS Act 2000, the National Code 2018 and the National Vocational Education and Training Regulator Act 2011. If you do not provide it, MVC cannot enrol you or issue a Confirmation of Enrolment. MVC may disclose it to the Department of Education, the Department of Home Affairs, ASQA, the Tuition Protection Service, NCVER and the South Australian Skills Commission, and, where you have agreed or the law allows, to your OSHC insurer, your work placement host and your education agent. MVC's Privacy Policy is at $site/docs/privacy-policy."
  Write-Heading 'National VET Privacy Notice' 2
  foreach ($pn in (Get-Schedule1Notice $prof.tradingName $site 'MVC' $prof.infoEmail $prof.phone "$site/docs/privacy-policy")) {
    switch ($pn[0]) { 'h' { Write-Para $pn[1] -Bold } 'b' { Write-List @($pn[1]) } default { Write-Para $pn[1] } }
  }

  # =================== DECLARATIONS AND ACCEPTANCE ===================
  Write-Heading "Part L $EMDASH Applicant's Declarations"
  $hasPlacement = @($courseList | ? { $_.workPlacement -and $_.workPlacement -notmatch '^(Not required|None|N/A)' }).Count -gt 0
  Write-List @(
    'I have read and understood this agreement, the MVC Student Handbook and the MVC policies it names, including the refund, deferral, suspension and cancellation, transfer, course progress, and complaints and appeals terms set out above.',
    'I was given, before I enrolled, the entry requirements, CRICOS course codes, course content, modes of study, assessment methods, duration and breaks, locations and facilities, fees and refund terms, the grounds for deferral, suspension and cancellation, information about the ESOS framework, and indicative costs of living in Australia.',
    $(if ($hasPlacement) { 'I understand my course includes a compulsory unpaid work placement, as stated in the course details, that no third party delivers any part of my course, and that my course has no online or distance component.' } else { 'I understand that no third party delivers any part of my course, that it includes no work placement, and that it has no online or distance component.' }),
    'I understand that I must not work more than 48 hours a fortnight while my course is in session, that I must keep OSHC, and that I must complete my course within the duration on my CoE.',
    'I understand that until 30 June 2027 I cannot transfer to another provider before completing 12 months of my principal course without a release, and that from 1 July 2027 this period is 6 months.',
    'I will tell MVC of any change to my address, phone, email or emergency contact within 7 days, and of any change to my visa as soon as I know of it.',
    'I have disclosed all of my study commitments and records, and the information I have given MVC is true and complete. I authorise MVC to verify it.',
    'I have a genuine intention to study the course(s) in this offer, and I can study only with a CRICOS-registered provider while I hold a student visa (cricos.education.gov.au).',
    'I have read the Privacy section and the National VET Privacy Notice and understand how MVC, NCVER and government bodies collect, use and disclose my personal information.')

  Write-Heading "Part M $EMDASH Acceptance of the Letter of Offer and Written Agreement"
  Write-List @(
    "I accept this offer from $($prof.entity) and agree to the terms and conditions in this agreement.",
    'I agree to the course fees, the payment schedule and the payment options, and I understand that not paying by the due dates may lead to the suspension or cancellation of my enrolment.',
    'I understand orientation is compulsory, that MVC may not be able to give me my preferred study days, and that I must keep a copy of this agreement and every receipt.',
    'I understand I have a cooling-off period of 2 business days after I sign and return this agreement, as set out in Part D.',
    'I authorise MVC to contact me by email, SMS or phone.')
  Write-Table @{ kind = 'table'; title = 'STUDENT'; labelCol = $true; widths = @(32, 68); rows = @(@('Student Name (printed)', $fullName), @('Student Signature', ''), @('Date', '')) }
  Write-Table @{ kind = 'table'; title = "ACCEPTED ON BEHALF OF $($prof.entity.ToUpper())"; labelCol = $true; widths = @(32, 68); rows = @(@('Authorised Signatory', $prof.signatory), @('Title / Position', $prof.signatoryTitle), @('Signature', ''), @('Date Signed', '')) }
  Write-Para ("Return all pages to {0}, or in person to the Admissions Manager, {1}, {2}. Phone {3}." -f $prof.admissionsEmail, $prof.entity, $prof.mainCampus, $prof.phone) -Note

  # ---- page 1 cover, as on the ACI letters: banner with the course photo, offer at a glance, QR code, contacts
  [decimal]$allFees = 0; foreach ($co in $courseList) { $allFees += (Get-CourseFees $co).total }
  $glance = @{ kind = 'table'; title = 'YOUR OFFER AT A GLANCE'; labelCol = $true; widths = @(32, 68); rows = @(
      @('Student', $fullName),
      @($(if ($courseList.Count -gt 1) { 'Courses (package)' } else { 'Course' }), (($courseList | % { "$($_.code) $($_.title), $($_.startDate) to $($_.endDate)" }) -join "`v")),
      @('Orientation', ("{0}, {1}, {2}" -f $firstStart.ToString("dddd $long", $AUD), $prof.orientationTime, $prof.mainCampus)),
      @('Total course fees', ("{0}, including materials and the non-refundable `$250 application fee per course (Part C)" -f (Format-Aud $allFees))),
      @('Initial payment', ("{0}, with your signed acceptance" -f (Format-Aud (Get-CourseFees $courseList[0]).initial))),
      @('Accept this offer by', $expiry.ToString("dddd $long", $AUD))) }
  $photo = Join-Path $PSScriptRoot "..\assets\photos\mvc\$($courseList[0].code.ToLower()).jpg"
  $facts = @{
    tradingName = $prof.tradingName; student = $fullName; issued = (Format-LooDate $issue); reference = $offerDoc.reference
    photo = $(if (Test-Path $photo) { (Resolve-Path $photo).Path } else { $null })
    bannerTitle = 'CONDITIONAL LETTER OF OFFER AND INTERNATIONAL STUDENT WRITTEN AGREEMENT'
    contacts = @(
      @('Phone', ("{0}  |  office {1}" -f $prof.phone, $prof.officePhone)),
      @('Email', ("{0} (admissions)  |  {1} (general enquiries)" -f $prof.admissionsEmail, $prof.infoEmail)),
      @('Website', $prof.website),
      @('Campus', ("{0} (classes)  |  {1} (kitchen)" -f $prof.mainCampus, $prof.kitchenCampus)))
  }
  Add-Cover $doc $word $facts $courseList $look $glance 'Golden Wattle Group'
  $report.Add('Cover page added (banner, photo, offer at a glance, QR code)')

  # ---- finish: column widths, spacing, signing boxes, fields
  $report.Add("Tables: $(Set-BalancedTables $doc)")
  $signed = Set-SignBoxes $doc $look
  $report.Add("$signed signature and date boxes highlighted")
  $doc.Fields.Update() | Out-Null
  foreach ($sec in $doc.Sections) { foreach ($ft in $sec.Footers) { $ft.Range.Fields.Update() | Out-Null } }
  $doc.Save()
  $doc.ExportAsFixedFormat($pdfOut, 17)
  $pages = $doc.ComputeStatistics(2)
  $doc.Close()
  Write-Host "Built: $docxOut"
  Write-Host "PDF:   $pdfOut"
  Write-Host "Pages: $pages"
  foreach ($r in $report) { Write-Host "  $r" }
} catch { Write-Host ("Build failed at line {0}: {1}" -f $_.InvocationInfo.ScriptLineNumber, $_.InvocationInfo.Line.Trim()) -ForegroundColor Red; throw } finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true; $od.Close(0) } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }

<#
.SYNOPSIS
  Builds a Letter of Offer for a DOMESTIC student in a short course (first case:
  ACI Culinary SITSS00069 Food Safety Supervision Skill Set; ACI Construction CPCWHS1001 White Card) and saves it as
  .docx and .pdf.

.DESCRIPTION
  A domestic short-course offer is not a CRICOS written agreement: no CRICOS
  codes, OSHC, visa, ESOS, PRISMS or Tuition Protection Service. It does carry
  the Standards for RTOs 2025 pre-enrolment information (Outcome Standard 2.1:
  the course, fees, refunds, support, consumer rights), the prepaid-fee limit
  (Compliance Standard 18: never more than $1,500 in advance), USI and NCVER
  notices, and a student support section.

  The college template supplies only the look: header logo, footer, fonts,
  styles and colours. The script reads from it, before clearing the body, the
  table look, the letterhead lines (minus CRICOS), the bank details, the NCVER
  notice (J5) and the authorised signatory, then writes every section fresh, so
  no international clause can be left behind. Refund terms are ACI's Fees and
  Refunds Policy (Doc 4389 rev 2.1, 21 Oct 2026); support services, complaint
  timeframes and external bodies are the college website's.
.PARAMETER Offer
  The domestic offer.json (see references/domestic-offer-json.md).
.PARAMETER OutDir
  Folder for the finished files.
.PARAMETER SkipUrlCheck
  Only when offline; the QR then points at an unverified page.
#>
param(
  [Parameter(Mandatory)][string]$Offer,
  [Parameter(Mandatory)][string]$OutDir,
  [switch]$SkipUrlCheck
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
. (Join-Path $PSScriptRoot 'Loo-Word.ps1')
. (Join-Path $PSScriptRoot 'Loo-Policy.ps1')

$offerDoc = Read-OfferJson $Offer
if ($offerDoc.type -ne 'domestic-short-course') { throw "offer.json type must be 'domestic-short-course' (got '$($offerDoc.type)'). International offers use Build-Loo.ps1." }
$prof = Get-LooProfile $offerDoc
$co = $offerDoc.course
$st = $offerDoc.student
$fullName = Get-StudentFullName $offerDoc
$pc = @($prof.courses | ? { $_.code -eq $co.code })[0]
if (-not $pc -or -not $pc.domestic) { throw "$($co.code) is not a domestic short course in profile $($prof.id)." }
if (-not $co.url) { $co | Add-Member -NotePropertyName url -NotePropertyValue $pc.url -Force }
$site = $prof.website -replace '^www\.', ''   # the college's own pages (policies, RPL, complaints, privacy); both colleges share the info@ and admissions@ mailboxes
foreach ($f in 'attendance', 'conduct') { if (-not $pc.standard.$f) { throw "$($co.code) has no standard.$f in profile $($prof.id): ask the user." } }
# assessment and what to bring default to the course standard in the profile
foreach ($f in 'assessment', 'bring') {
  if (-not $co.$f -and $pc.standard.$f) { $co | Add-Member -NotePropertyName $f -NotePropertyValue $pc.standard.$f -Force }
  if (-not $co.$f) { throw "course.$f is empty and $($co.code) has no standard for it: ask the user." }
}
if (-not $co.image) {
  $cached = Join-Path $PSScriptRoot "..\assets\photos\$($co.code.ToLower()).jpg"
  $co | Add-Member -NotePropertyName image -NotePropertyValue $(if (Test-Path $cached) { (Resolve-Path $cached).Path } else { $null }) -Force
}
if (-not $SkipUrlCheck) {
  try { $resp = Invoke-WebRequest -UseBasicParsing -Uri $co.url -TimeoutSec 30 } catch { throw "QR target for $($co.code) does not open: $($co.url)" }
  if ($resp.Content -notmatch [regex]::Escape($co.code)) { throw "QR target $($co.url) does not mention $($co.code)." }
}

$issue = ConvertTo-LooDate $offerDoc.issueDate
$sessions = @($co.sessions | % { [pscustomobject]@{ day = (ConvertTo-LooDate $_.date); start = $_.start; end = $_.end } } | Sort-Object day)
if (-not $sessions.Count) { throw 'course.sessions is empty: give each training day with start and end times.' }
$firstDay = $sessions[0].day
$expiry = $issue.AddDays(28)
$acceptBy = if ($firstDay.AddDays(-1) -lt $expiry) { $firstDay.AddDays(-1) } else { $expiry }
[decimal]$feeTotal = 0; foreach ($fi in @($offerDoc.fees.items)) { $feeTotal += [decimal]$fi.amount }
$payBy = if ($offerDoc.fees.dueDate) { ConvertTo-LooDate $offerDoc.fees.dueDate } else { $firstDay.AddDays(-1) }
# the office works Monday to Friday: a deadline that falls on a weekend moves back to the Friday
function Get-Weekday([datetime]$d) { while ($d.DayOfWeek -in 'Saturday', 'Sunday') { $d = $d.AddDays(-1) }; return $d }
$acceptBy = Get-Weekday $acceptBy; $payBy = Get-Weekday $payBy
$AUDATE = 'dddd d MMMM yyyy'
$dayList = ($sessions | % { "{0}, {1} to {2}" -f $_.day.ToString($AUDATE, $AUD), $_.start, $_.end }) -join "`v"

New-Item -ItemType Directory -Force $OutDir | Out-Null
$baseName = "{0} {1} - Letter of Offer - {2} - {3}" -f $st.familyName.Trim().ToUpper(), $st.givenNames.Trim(), $co.code, $issue.ToString('yyyy-MM-dd')
$docxOut = Join-Path (Resolve-Path $OutDir) "$baseName.docx"
$pdfOut = [IO.Path]::ChangeExtension($docxOut, '.pdf')
Copy-Item (Resolve-Path (Join-Path $PSScriptRoot "..\assets\$($prof.template)")) $docxOut -Force

# ---- writers: a heading, a paragraph, bullets or a table at the cursor, keeping tables apart
$script:lastTable = $false
function Write-Heading([string]$text, [int]$level = 1) {
  $script:cur.InsertBefore("$text`r")
  $hr = $doc.Range($script:cur.Start, $script:cur.End - 1)
  $hr.Style = $doc.Styles.Item($(if ($level -eq 1) { 'Heading 1' } else { 'Heading 2' }))
  # the construction template draws its white Heading 1 on a navy band set by hand, not in the style
  if ($hr.Font.Color -eq 16777215) { $hr.ParagraphFormat.Shading.BackgroundPatternColor = $look.headShade }
  $hr.ParagraphFormat.KeepWithNext = -1
  $script:cur = $doc.Range($script:cur.End, $script:cur.End); $script:lastTable = $false
}
function Write-Para([string]$text, [switch]$Note, [switch]$Bold) {
  $blk = @{ kind = 'para'; text = $text; note = [bool]$Note; bold = [bool]$Bold }
  $script:cur = Add-Blocks $doc $script:cur @($blk) $look; $script:lastTable = $false
}
function Write-Bullets([string[]]$items) {
  foreach ($it in $items) {
    $script:cur.InsertBefore("$it`r")
    $br = $doc.Range($script:cur.Start, $script:cur.End - 1)
    $br.Style = $doc.Styles.Item('List Paragraph'); $br.Font.Name = $look.font; $br.Font.Size = $look.size; $br.Font.Color = $look.bodyColor
    $br.ListFormat.ApplyBulletDefault(); $br.ParagraphFormat.SpaceAfter = 2
    $script:cur = $doc.Range($script:cur.End, $script:cur.End)
  }
  $script:lastTable = $false
}
function Write-Table($blk) {
  $script:cur = Add-Blocks $doc $script:cur @($blk) $look -AfterTable:$script:lastTable; $script:lastTable = $true
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
$report = New-Object System.Collections.Generic.List[string]
try {
  $doc = $word.Documents.Open($docxOut, $false, $false)
  $doc.TrackRevisions = $false

  # ---- read what this letter keeps from the college template, then clear the body
  $look = Get-LooLook $doc
  $hdrCell = (Find-Table $doc 'Bush Tukka Pty Ltd').Cell(1, 1)
  $hdrLines = @($hdrCell.Range.Paragraphs | % { ($_.Range.Text -replace '[\r\a]', '').Trim() } | ? { $_ -and $_ -notmatch '^(CONDITIONAL )?LETTER OF OFFER' })
  $hdrLines = @($hdrLines | % { $_ -replace '\s*\|\s*CRICOS [0-9A-Z]+', '' })   # domestic: no CRICOS anywhere
  $payT = Find-Table $doc 'Payment Option'
  $bank = @{}; for ($ri = 2; $ri -le $payT.Rows.Count; $ri++) { if ($payT.Rows($ri).Cells.Count -ge 2) { $bank[(Get-CellText $payT.Rows($ri).Cells(1))] = (($payT.Rows($ri).Cells(2).Range.Text -replace '\a', '') -replace '\r', '; ').Trim('; ') } }
  $campusT = Find-Table $doc 'Theory Classrooms'
  $campus = Get-CellText $campusT.Cell(2, 1); $kitchenLabel = Get-CellText $campusT.Cell(1, 2); $kitchen = Get-CellText $campusT.Cell(2, 2)
  $sigT = Find-Table $doc 'Authorised Signatory'
  $signatory = Get-RowValueText $sigT 'Authorised Signatory'; $signTitle = Get-RowValueText $sigT 'Title'
  $doc.Range().Delete() | Out-Null
  $doc.Paragraphs(1).Style = $doc.Styles.Item(-1)
  # the footer is the controlled-document footer (the NovaCore number from the profile's docControl);
  # a domestic letter shows no CRICOS code
  $docCtl = Get-DocControl $prof @($co.code)
  foreach ($cp in $doc.CustomDocumentProperties) {
    $bf = [System.Reflection.BindingFlags]
    $cpName = [System.__ComObject].InvokeMember('Name', $bf::GetProperty, $null, $cp, $null)
    if ($docCtl -and $docCtl.props.$cpName) { [void][System.__ComObject].InvokeMember('Value', $bf::SetProperty, $null, $cp, @([string]$docCtl.props.$cpName)) }
    if ([System.__ComObject].InvokeMember('Name', $bf::GetProperty, $null, $cp, $null) -eq 'CRICOSnumber') { [void][System.__ComObject].InvokeMember('Value', $bf::SetProperty, $null, $cp, @(' ')) }
  }
  foreach ($sec in $doc.Sections) { foreach ($ft in $sec.Footers) { $ft.Range.Fields.Update() | Out-Null; $fd = $ft.Range.Find; [void]$fd.Execute('CRICOS 03978F', $true, $false, $false, $false, $false, $true, 0, $false, '', 2) } }
  $script:cur = $doc.Range(0, 0)

  # ---- offer header (the cover goes above it later)
  $script:cur.InsertBefore("`r")
  $ht = $doc.Tables.Add($doc.Range($script:cur.Start, $script:cur.Start), 1, 1)
  $ht.Borders.Enable = 0; $ht.Rows.LeftIndent = $look.leftIndent; $ht.Columns(1).Width = $look.tableWidth
  $hc = $ht.Cell(1, 1); $first = $true
  foreach ($ln in @($hdrLines) + @('LETTER OF OFFER FOR ENROLMENT  |  DOMESTIC STUDENT')) {
    if (-not $first) { $rr = $hc.Range; $rr.MoveEnd(1, -1) | Out-Null; $rr.InsertParagraphAfter() }
    $pr = $hc.Range.Paragraphs($hc.Range.Paragraphs.Count).Range; $pr.MoveEnd(1, -1) | Out-Null; $pr.Text = $ln; $first = $false
  }
  $hc.Range.Font.Name = $look.font
  $script:cur = $doc.Range($ht.Range.End, $ht.Range.End); $script:lastTable = $true
  Write-Table @{ kind = 'table'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Date of issue', (Format-LooDate $issue)),
      @('Offer valid until', ("{0} (accept by {1})" -f (Format-LooDate $expiry), (Format-LooDate $acceptBy))),
      @('Reference', [string]$offerDoc.reference)) }
  Write-Para 'This letter and the right to make complaints and seek appeals of decisions and actions under ACI''s processes do not affect your rights to take action under the Australian Consumer Law, if the Australian Consumer Law applies.' -Note

  # ---- the letter
  Write-Para ("Dear {0}," -f $(if ($st.preferredName) { $st.preferredName } else { $st.firstName })) -Bold
  Write-Para ("Thank you for applying to {0}. We are pleased to offer you a place in {1} {2}, a nationally recognised short course that leads to a {3}. This letter sets out the course, the dates, the fee and how to pay, our refund terms, the support available to you and your rights. Please read it all, then sign and return Part G." -f $prof.tradingName, $co.code, $co.title, $pc.outcome)
  Write-Para 'Your place is confirmed when we have your signed acceptance and the course fee. If anything in this letter is not right, or you need a different date, tell us in writing and we will reissue it.'
  $steps = @(
    @('1', 'Read every part of this letter, including the refund terms in Part D and the support available in Part E.'),
    @('2', ('Sign the acceptance in Part G' + $(if ($st.under18) { ', with your parent or guardian,' } else { '' }) + ' and return it to admissions@culinaryadelaide.sa.edu.au by ' + $acceptBy.ToString($AUDATE, $AUD) + '.')),
    @('3', $(if ($offerDoc.fees.payer -and $offerDoc.fees.payer -notmatch '^(Me|Student)$') { "Your fee of $(Format-Aud $feeTotal) is invoiced to $($offerDoc.fees.payer) and must be paid by $($payBy.ToString($AUDATE, $AUD))." } else { "Pay the course fee of $(Format-Aud $feeTotal) by $($payBy.ToString($AUDATE, $AUD)), by direct deposit or bank cheque, using your full name as the reference." })),
    @('4', ("Come to {0} on {1} at {2}. Bring: {3}." -f $co.location, $firstDay.ToString($AUDATE, $AUD), $sessions[0].start, (@($co.bring) -join '; ')))
  )
  Write-Table @{ kind = 'table'; title = 'YOUR NEXT STEPS'; labelCol = $true; rows = $steps; widths = @(7, 93) }

  # ---- Part A: your details
  Write-Heading "Part A $EMDASH Your Details"
  $det = @(
    @('Family name', $st.familyName), @('Given name(s)', $(if ($st.givenNames.Trim()) { $st.givenNames } else { 'Not applicable (one name only)' })),
    @('Date of birth', $st.dob), @('Email address', $st.email), @('Mobile', $st.phone), @('Address', $st.address),
    @('Residency status', $st.residency), @('Unique Student Identifier (USI)', $st.usi),
    @('Emergency contact', $st.emergencyContact), @('Emergency contact phone', $st.emergencyPhone),
    @('Fees paid by', $(if ($offerDoc.fees.payer) { $offerDoc.fees.payer } else { 'Me' })))
  if ($st.under18) { $det += , @('Parent or guardian', ("{0} ({1}), {2}, {3}" -f $st.guardian.name, $st.guardian.relationship, $st.guardian.phone, $st.guardian.email)) }
  Write-Table @{ kind = 'table'; title = 'YOUR DETAILS'; labelCol = $true; rows = $det; widths = @(32, 68) }
  Write-Para 'Please tell us within 7 days if your address, phone, email or emergency contact changes.' -Note

  # ---- Part B: your course
  Write-Heading "Part B $EMDASH Your Course"
  Write-Table @{ kind = 'table'; title = "COURSE DETAILS  |  $($co.code) $($co.title)"; labelCol = $true; widths = @(30, 70); rows = @(
      @('Course', "$($co.code) $($co.title)"),
      @('Outcome', "$($pc.outcome) (nationally recognised) for the units below, once you are assessed as competent"),
      @('Length and delivery', $co.durationText),
      @('Training days', $dayList),
      @('Location', $co.location),
      @('Assessment', $co.assessment),
      @('Entry requirements', $co.entry),
      @('What to bring', (@($co.bring) -join '; ')),
      @('Course page', $co.url)) }
  $uRows = @(); foreach ($u in @($co.units)) { $uRows += , @($u.code, $u.title) }
  Write-Table @{ kind = 'table'; title = 'UNITS OF COMPETENCY'; header = @('Unit code', 'Unit title'); rows = $uRows; widths = @(22, 78) }
  Write-Para $co.description

  # ---- Part C: fees and payment
  Write-Heading "Part C $EMDASH Fees and Payment"
  $fRows = @(); foreach ($fi in @($offerDoc.fees.items)) { $fRows += , @($fi.item, (Format-Aud ([decimal]$fi.amount))) }
  $fRows += , @('Total course fee', (Format-Aud $feeTotal))
  Write-Table @{ kind = 'table'; title = "COURSE FEE  |  $($co.code)"; labelCol = $true; right = @(1); totalRow = $true; rows = $fRows; widths = @(70, 30) }
  Write-Table @{ kind = 'table'; title = 'HOW AND WHEN TO PAY'; labelCol = $true; widths = @(30, 70); rows = @(
      @('Amount', (Format-Aud $feeTotal)),
      @('Due', ("{0}, by {1}" -f $offerDoc.fees.dueText, $payBy.ToString($AUDATE, $AUD))),
      @('Direct deposit', $bank['Direct Deposit']),
      @('Bank cheque', $bank['Bank Cheque']),
      @('Payment reference', 'Your full name')) }
  Write-Para 'Course fees for nationally recognised training are GST-free. ACI does not receive government subsidy funding: this is a fee-for-service course. We will not ask you to pay more than $1,500 in advance for training we have not yet delivered.' -Note

  # ---- Part D: cancellations and refunds (ACI Fees and Refunds Policy, Doc 4389)
  Write-Heading "Part D $EMDASH Cancellations and Refunds"
  Write-Table @{ kind = 'table'; title = 'IF YOU CANCEL OR WE CANCEL'; header = @('What happens', 'Refund'); widths = @(62, 38); rows = @(
      @('You cancel 28 calendar days or more before the course starts', '80% of fees paid'),
      @('You cancel 27 calendar days or less before the course starts', '50% of fees paid'),
      @('You cancel after the course has started', 'No refund of fees paid'),
      @('ACI cancels the course, for example because not enough people enrol', 'Full refund of fees paid'),
      @('ACI cannot deliver all or part of the course', 'Refund for the training not delivered, or a place in another course if you agree')) }
  Write-Bullets @(
    'Ask for a refund in writing on the Refund Request Form (from reception or our website), signed by you. Approved refunds are paid within 14 days of your written request, to the bank account you nominate.',
    'No refund is given for classes you miss, and a refund cannot be transferred to another person.',
    'If serious personal circumstances made you withdraw, tell us when you ask: the CEO may offer a credit towards another course or a refund.',
    'If we refuse a refund, we give you our reasons in writing and you may appeal (Part F).',
    'If ACI cannot deliver your course, you also receive a Statement of Attainment for any unit you have completed.')
  # SRTO 2025 Std 2.1: how to withdraw, and the domestic substitution and deferral terms (Enrolment policy)
  Write-Heading 'Withdrawing, deferring or sending someone in your place' 2
  Write-Bullets @(
    'To withdraw, tell us in writing by email to info@culinaryadelaide.sa.edu.au. The refund terms above apply from the date we receive your notice.',
    'You may ask for another person to take your place up to 5 working days before the course starts. Substitutions are not possible after it starts.',
    'You may ask to defer to a later session if you tell us in writing more than 5 working days before the course starts. A deferral is for up to six months.')
  Write-Heading 'If we need to change your course' 2
  Write-Para 'If we need to change your course, its dates, delivery, location or fee, we will tell you in writing at least 28 days before the change, unless the law requires it sooner, and as soon as practicable if the training product is replaced. You may appeal a change that affects the terms of your enrolment (Part F).'
  Write-Para "Full terms: ACI Fees and Refunds Policy and Enrolment Policy, at $site/policies." -Note

  # ---- Part E: student support (the college's /student-support page)
  Write-Heading "Part E $EMDASH Student Support"
  Write-Para 'Support is part of your course. Talk to your trainer or the ACI office as early as you can; you do not need a reason to ask.'
  Write-Table @{ kind = 'table'; title = 'SUPPORT FROM ACI'; labelCol = $true; widths = @(32, 68); rows = @(
      @('ACI office and Student Support Officer', 'Phone 0401 741 018 or email info@culinaryadelaide.sa.edu.au (Monday to Friday, 9:00 AM to 5:00 PM). Ask for the Student Support Officer for help of any kind.'),
      @('Reading, writing, maths and computers', 'Before we accept your enrolment or any fee, we review your language, literacy, numeracy and digital skills and tell you whether the course suits you and what support we will give. Tell your trainer early if anything is hard. Free help: Reading Writing Hotline 1300 655 506.'),
      @('Disability, injury or medical condition', 'Tell us before you start, or as soon as it affects your study. We will discuss reasonable adjustments to how you learn and are assessed (Disability Standards for Education 2005).'),
      @('Credit and recognition of prior learning', "Units you have already completed, or skills from work, may count towards this course: $site/recognition-of-prior-learning"),
      @('Accessibility', "$site/accessibility")) }
  Write-Table @{ kind = 'table'; title = 'WELLBEING AND CRISIS SUPPORT'; labelCol = $true; widths = @(32, 68); rows = @(
      @('Emergency', '000 (police, fire, ambulance), then let ACI know'),
      @('Lifeline', '13 11 14, or text 0477 13 11 14  |  lifeline.org.au'),
      @('Beyond Blue', '1300 22 4636  |  beyondblue.org.au'),
      @('1800RESPECT', '1800 737 732, or text 0458 737 732 (domestic, family or sexual violence)  |  1800respect.org.au'),
      @('SA mental health triage', '13 14 65 (any time)'),
      @('Kids Helpline (ages 5 to 25)', '1800 55 1800 (any time)'),
      @('13YARN', '13 92 76 (Aboriginal and Torres Strait Islander people)'),
      @('TIS National', '131 450 (free interpreter)  |  tisnational.gov.au')) }

  # ---- Part F: your rights and responsibilities
  Write-Heading "Part F $EMDASH Your Rights and Responsibilities"
  Write-Heading 'Complaints and appeals' 2
  Write-Bullets @(
    "You can make a complaint at any time, or appeal a decision such as an assessment result, using the online form at $site/complaint-or-appeal, by email to info@culinaryadelaide.sa.edu.au, or at Level 10 West, 50 Grenfell Street. You do not have to raise it with your trainer first.",
    'We acknowledge a complaint in writing within 24 hours and aim to give you a written outcome, with reasons, within 30 calendar days, updating you every two weeks if it takes longer.',
    'Appeals must be lodged within 28 calendar days of being told about the decision. If you are not satisfied with the outcome, you can ask for an independent review, which ACI arranges and pays for.')
  Write-Table @{ kind = 'table'; title = 'WHO ELSE CAN HELP'; labelCol = $true; widths = @(38, 62); rows = @(
      @('National Training Complaints Hotline', '13 38 73  |  asqa.gov.au'),
      @('South Australian Skills Commission', '1800 006 488  |  skillscommission.sa.gov.au'),
      @('Consumer and Business Services SA', '131 882  |  cbs.sa.gov.au (fees and refunds)'),
      @('Office of the Australian Information Commissioner', '1300 363 992  |  oaic.gov.au (privacy)')) }
  Write-Heading 'Unique Student Identifier (USI)' 2
  Write-Para 'Under the Student Identifiers Act 2014, ACI cannot issue your Statement of Attainment until you have given us a valid USI. If you do not have one, create it free at usi.gov.au, or ask us to create it for you.'
  Write-Heading 'Attendance, assessment and conduct' 2
  Write-Bullets @(
    $pc.standard.attendance,
    'You have three opportunities to be assessed at no extra cost: your first attempt and two re-assessments, with feedback and extra support between them. After that, the re-assessment fee in our Schedule of Fees and Charges applies.',
    "ACI delivers all of your training and assessment itself; no third party delivers any part of this course.",
    "ACI issues your $($pc.outcome) within 30 calendar days of you being assessed as competent, once the course fee is paid and we have your valid USI.",
    $pc.standard.conduct)
  # Privacy notice in the form of Schedule 1, NVETR (Data Provision Requirements) Instrument 2020 s6H, shared with
  # the international letter's J5 (Get-Schedule1Notice in Loo-Policy.ps1)
  Write-Heading 'Privacy Notice' 2
  Write-Para "ACI's own Privacy Policy, at $site/privacy, explains everything we do with your personal information. This notice is the national VET privacy notice every RTO must give you."
  foreach ($pn in (Get-Schedule1Notice $prof.tradingName $site)) {
    switch ($pn[0]) { 'h' { Write-Heading $pn[1] 2 } 'b' { Write-Bullets @($pn[1]) } default { Write-Para $pn[1] } }
  }

  # ---- Part G: acceptance
  Write-Heading "Part G $EMDASH Acceptance"
  Write-Para 'By signing below, I confirm that:' -Bold
  Write-Bullets @(
    'I have read this Letter of Offer, including the course information, the fee, the payment terms, the refund terms and the support available, and I accept this offer.',
    'I understand my place is confirmed when ACI has this signed acceptance and the course fee.',
    'I understand ACI cannot issue my Statement of Attainment until I have given a valid USI.',
    'I have read the Privacy Notice and understand how ACI, NCVER and government bodies collect, use and disclose my personal information.',
    'I will follow the Student Code of Conduct and ACI''s policies.',
    'The information I have given ACI is true and complete.')
  Write-Table @{ kind = 'table'; labelCol = $true; widths = @(32, 68); rows = @(@('Student Name (printed)', $fullName), @('Student Signature', ''), @('Date', '')) }
  if ($st.under18) {
    Write-Para 'Parent or guardian (the student is under 18 on the start date): I consent to this enrolment and to the practical training it involves.' -Bold
    Write-Table @{ kind = 'table'; labelCol = $true; widths = @(32, 68); rows = @(@('Parent or Guardian Name', $st.guardian.name), @('Parent or Guardian Signature', ''), @('Date', '')) }
  }
  Write-Para "Accepted on behalf of Bush Tukka Pty Ltd T/A $($prof.tradingName)" -Bold
  Write-Table @{ kind = 'table'; labelCol = $true; widths = @(32, 68); rows = @(@('Authorised Signatory', $signatory), @('Title / Position', $signTitle), @('Signature', ''), @('Date Signed', '')) }
  Write-Para 'Return the signed acceptance to admissions@culinaryadelaide.sa.edu.au, or bring it to Level 10 West, 50 Grenfell Street, Adelaide SA 5000.' -Note

  # ---- finish: column widths, spacing, signing boxes, cover, letterhead
  $report.Add("Tables: $(Set-BalancedTables $doc)")
  $gone = Set-ConsistentSpacing $doc
  $signed = Set-SignBoxes $doc $look
  $report.Add("$signed signature and date boxes highlighted")
  $glance = @(
    @('Student', $fullName),
    @('Course', "$($co.code) $($co.title)"),
    @('Outcome', "$($pc.outcome), $(@($co.units).Count) unit$(if (@($co.units).Count -ne 1) { 's' })"),
    @('Training days', $dayList),
    @('Location', $co.location),
    @('Course fee', ("{0}, due by {1}" -f (Format-Aud $feeTotal), $payBy.ToString($AUDATE, $AUD))),
    @('Accept this offer by', $acceptBy.ToString($AUDATE, $AUD)))
  $facts = @{
    tradingName = $prof.tradingName; student = $fullName; issued = (Format-LooDate $issue); reference = $offerDoc.reference; photo = $co.image
    bannerTitle = 'LETTER OF OFFER  |  DOMESTIC STUDENT'
    courseLine = "$($pc.outcome)  |  $(@($co.units).Count) unit$(if (@($co.units).Count -ne 1) { 's' })  |  $($co.durationText)"
    contacts = @(
      @('Phone', '08 7001 6145  |  mobile 0401 741 018'),
      @('Email', 'admissions@culinaryadelaide.sa.edu.au (admissions)  |  info@culinaryadelaide.sa.edu.au (general enquiries)'),
      @('Website', $prof.website),
      @('Campus', "$campus (classes)  |  $kitchen ($($kitchenLabel.ToLower()))"))
  }
  $coverCourse = [pscustomobject]@{ code = $co.code; title = $co.title; url = $co.url; cricos = ''; durationWeeks = 0 }
  Add-Cover $doc $word $facts @($coverCourse) $look @{ kind = 'table'; title = 'YOUR OFFER AT A GLANCE'; labelCol = $true; rows = $glance; widths = @(32, 68) }
  Set-Letterhead $doc $look $prof
  $report.Add('Cover, letterhead and Parts A to G written')

  $doc.Fields.Update() | Out-Null
  foreach ($sec in $doc.Sections) { foreach ($ft in $sec.Footers) { $ft.Range.Fields.Update() | Out-Null; $fd = $ft.Range.Find; [void]$fd.Execute('CRICOS 03978F', $true, $false, $false, $false, $false, $true, 0, $false, '', 2) } }
  $doc.Save()
  $doc.ExportAsFixedFormat($pdfOut, 17)
  $pages = $doc.ComputeStatistics(2)
  $doc.Close($false)
} catch { Write-Host ("Build failed at line {0}: {1}" -f $_.InvocationInfo.ScriptLineNumber, $_.InvocationInfo.Line.Trim()) -ForegroundColor Red; throw
} finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }

$report | % { "  $_" }
"pages: $pages"
"docx: $docxOut"
"pdf:  $pdfOut"

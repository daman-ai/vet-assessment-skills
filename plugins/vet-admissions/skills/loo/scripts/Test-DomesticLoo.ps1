<#
.SYNOPSIS
  Gate for a domestic short-course Letter of Offer. Reads the .docx back and
  checks it against the domestic offer.json, ACI's Fees and Refunds Policy
  (Doc 4389), the Standards for RTOs 2025 pre-enrolment information and the
  user's rules. Exit 0 = every check passed; any FAIL blocks issue.
#>
param(
  [Parameter(Mandatory)][string]$Docx,
  [Parameter(Mandatory)][string]$Offer
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Loo-Common.ps1')
. (Join-Path $PSScriptRoot 'Loo-Word.ps1')
$offerDoc = Read-OfferJson $Offer; $prof = Get-LooProfile $offerDoc
$co = $offerDoc.course; $st = $offerDoc.student
$fullName = Get-StudentFullName $offerDoc
$issue = ConvertTo-LooDate $offerDoc.issueDate
$days = @($co.sessions | % { ConvertTo-LooDate $_.date } | Sort-Object)
[decimal]$feeTotal = 0; foreach ($fi in @($offerDoc.fees.items)) { $feeTotal += [decimal]$fi.amount }

$results = New-Object System.Collections.Generic.List[object]
function Add-Check([string]$name, [bool]$ok, [string]$detail = '') { $results.Add([pscustomobject]@{ result = $(if ($ok) { 'PASS' } else { 'FAIL' }); check = $name; detail = $detail }) }

$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
try {
  $doc = $word.Documents.Open((Resolve-Path $Docx).Path, $false, $true)
  $body = $doc.Content.Text
  $hf = ''; foreach ($sec in $doc.Sections) { foreach ($h in @($sec.Headers) + @($sec.Footers)) { $hf += $h.Range.Text } }
  $all = $body + $hf

  # domestic: nothing international
  $intl = @('CRICOS', 'Overseas Student Health Cover', 'OSHC', 'ESOS', 'Tuition Protection Service', 'Department of Home Affairs', 'PRISMS', 'Confirmation of Enrolment', 'National Code', 'student visa') | ? { $all -match [regex]::Escape($_) }
  Add-Check 'No CRICOS or international-student terms (body, header, footer)' (@($intl).Count -eq 0) ($intl -join ', ')
  $ph = [regex]::Matches($body, '\[[A-Z][A-Z0-9 /(),.]+\]') | % { $_.Value } | Select-Object -Unique
  Add-Check 'No template placeholders left' (@($ph).Count -eq 0) ($ph -join ', ')
  Add-Check 'No credit card payment option or surcharge' (-not ($body -match '(?i)credit card|surcharge')) ''
  $collegeMail = @([regex]::Matches($all, '[A-Za-z0-9._-]+@(?:constructionadelaide|culinaryadelaide)\.sa\.edu\.au') | % { $_.Value.ToLower() } | Select-Object -Unique)
  $badMail = @($collegeMail | ? { $COLLEGE_MAILBOXES -notcontains $_ })
  Add-Check 'College emails are only info@ and admissions@culinaryadelaide.sa.edu.au' ($badMail.Count -eq 0) ($(if ($badMail) { $badMail } else { $collegeMail }) -join ', ')
  $other = @(Get-ChildItem (Join-Path $PSScriptRoot '..\assets\profiles\*.json') | % { [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json } | ? { $_.id -ne $prof.id })
  $leak = @(); foreach ($op in $other) { foreach ($n in $op.tradingName, $op.website) { if ($all.Contains($n)) { $leak += $n } } }
  Add-Check "Only $($prof.tradingName) named" ($leak.Count -eq 0 -and $hf.Contains($prof.tradingName)) ($leak -join ', ')
  if ($prof.docControl) {
    $dcE = $prof.docControl.($offerDoc.course.code)
    Add-Check "Footer carries the NovaCore number for $($offerDoc.course.code)" ($dcE -and $hf -match "Doc #:\s*$($dcE.cmsDocNumber)\b" -and $hf -match "Revision:\s*$([regex]::Escape($dcE.cmsRevision))\b") $(if ($dcE) { "Doc $($dcE.cmsDocNumber) rev $($dcE.cmsRevision)" } else { 'none recorded: ask the user' })
  }

  # cover and letterhead
  $ban = @(Find-Tables $doc 'LETTER OF OFFER  |  DOMESTIC STUDENT')
  Add-Check 'Cover banner on page 1, naming the student and the course' ($ban.Count -eq 1 -and $ban[0].Range.Information(3) -eq 1 -and $ban[0].Range.Text.Contains($fullName) -and $ban[0].Range.Text.Contains($co.title)) ''
  $gl = @(Find-Tables $doc 'YOUR OFFER AT A GLANCE')
  Add-Check 'Offer at a glance on page 1' ($gl.Count -eq 1 -and $gl[0].Range.Information(3) -eq 1) ''
  if ($gl.Count) { Add-Check 'At a glance: fee and due date' ((Get-RowValueText $gl[0] 'Course fee') -like "$(Format-Aud $feeTotal)*") (Get-RowValueText $gl[0] 'Course fee') }
  $qr = @($doc.Fields | ? { $_.Code.Text -match 'DISPLAYBARCODE' })
  Add-Check 'QR code opens the page for this course' ($qr.Count -eq 1 -and $qr[0].Code.Text.Contains($co.url) -and $qr[0].Code.Information(3) -eq 1) $co.url
  $ct = @(Find-Tables $doc ("CONTACT " + $prof.tradingName.ToUpper()))
  Add-Check 'College phone and email on page 1' ($ct.Count -eq 1 -and $ct[0].Range.Information(3) -eq 1 -and (Get-RowValueText $ct[0] 'Email') -match 'admissions@.*info@') ''
  $hdr = @(); foreach ($tb in $doc.Tables) { if ($tb.Cell(1, 1).Range.Text -like '*Bush Tukka Pty Ltd  |  RTO 45797*') { $hdr += $tb } }
  Add-Check 'Offer header starts page 2, with the trading name' ($hdr.Count -eq 1 -and $hdr[0].Range.Information(3) -eq 2 -and $hdr[0].Range.Text.Contains($prof.tradingName)) ''
  $odd = @(); foreach ($tb in @($ban) + @($gl)) { if ($tb) { foreach ($wd in $tb.Range.Words) { if ($wd.Font.Name -and $wd.Font.Name -ne 'Arial') { $odd += $wd.Font.Name } } } }
  Add-Check 'Cover set in Arial only' ($odd.Count -eq 0) (($odd | Select-Object -Unique) -join ', ')
  Add-Check 'Salutation' ($body -match [regex]::Escape("Dear $(if ($st.preferredName) { $st.preferredName } else { $st.firstName }),")) ''

  # details, course, fees
  $det = @(Find-Tables $doc 'YOUR DETAILS')
  if ($det.Count) {
    $blank = @(); for ($ri = 2; $ri -le $det[0].Rows.Count; $ri++) { $rw = $det[0].Rows($ri); if ($rw.Cells.Count -ge 2 -and -not (Get-CellText $rw.Cells(2))) { $blank += (Get-CellText $rw.Cells(1)) } }
    Add-Check 'Your details: names right, nothing blank, USI row present' ((Get-RowValueText $det[0] 'Family name') -eq $st.familyName -and $blank.Count -eq 0 -and $null -ne (Get-RowValueText $det[0] 'Unique Student Identifier')) ($blank -join ', ')
  } else { Add-Check 'Your details table present' $false '' }
  $cd = @(Find-Tables $doc "COURSE DETAILS  |  $($co.code)")
  Add-Check 'Course details: outcome is a Statement of Attainment, every training day listed' ($cd.Count -eq 1 -and (Get-RowValueText $cd[0] 'Outcome') -match 'Statement of Attainment' -and @($days | ? { -not (Get-RowValueText $cd[0] 'Training days').Contains($_.ToString('d MMMM yyyy', $AUD)) }).Count -eq 0) ''
  $deadlines = @([regex]::Matches($body, '(Saturday|Sunday) \d{1,2} [A-Z][a-z]+ \d{4}') | % { $_.Value })
  Add-Check 'No deadline falls on a weekend' ($deadlines.Count -eq 0 -or @($deadlines | ? { $body -notmatch ('by ' + [regex]::Escape($_)) -and $body -notmatch ('Accept this offer by\s*' + [regex]::Escape($_)) }).Count -eq $deadlines.Count) ($deadlines -join ', ')
  Add-Check 'Training days are after the date of issue' (@($days | ? { $_ -le $issue }).Count -eq 0) (($days | % { Format-LooDate $_ }) -join ', ')
  $ut = @(Find-Tables $doc 'UNITS OF COMPETENCY')
  $unitsOk = $ut.Count -eq 1 -and $ut[0].Rows.Count -eq @($co.units).Count + 2 -and @($co.units | ? { -not $ut[0].Range.Text.Contains($_.code) }).Count -eq 0
  Add-Check 'Units table lists every unit' $unitsOk "$(@($co.units).Count) units"
  $ft = @(Find-Tables $doc "COURSE FEE  |  $($co.code)")
  Add-Check 'Fee table totals the fee items' ($ft.Count -eq 1 -and (Get-RowValueText $ft[0] 'Total course fee') -eq (Format-Aud $feeTotal)) (Format-Aud $feeTotal)
  Add-Check 'No more than $1,500 paid in advance (Compliance Standard 18)' ($feeTotal -le $INITIAL_CAP -or ($offerDoc.fees.dueText -notmatch '(?i)before')) (Format-Aud $feeTotal)
  Add-Check 'Fee basis recorded (standard, or negotiated with a note)' ($offerDoc.feeBasis -eq 'standard' -or ($offerDoc.feeBasis -eq 'negotiated' -and ([string]$offerDoc.negotiationNote).Trim())) ''
  $std = @($prof.courses | ? { $_.code -eq $co.code })[0].standard
  if ($std) {
    Add-Check 'A standard fee is the course standard in the profile' ($offerDoc.feeBasis -ne 'standard' -or $feeTotal -eq [decimal]$std.fee) ("{0} (standard {1})" -f (Format-Aud $feeTotal), (Format-Aud ([decimal]$std.fee)))
    if ($std.trainingDay) { Add-Check "Training days fall on a $($std.trainingDay)" (@($days | ? { $_.DayOfWeek -ne $std.trainingDay }).Count -eq 0) (($days | % { $_.ToString('dddd dd/MM/yyyy') }) -join ', ') }
  }
  Add-Check 'GST-free and fee-for-service statements' ($body -match 'GST-free' -and $body -match 'fee-for-service') ''

  # refunds: ACI Fees and Refunds Policy, Doc 4389
  $rt = @(Find-Tables $doc 'IF YOU CANCEL OR WE CANCEL')
  $rtx = if ($rt.Count) { $rt[0].Range.Text } else { '' }
  Add-Check 'Refund terms as in the Fees and Refunds Policy (80% / 50% / none / full)' ($rtx -match '28 calendar days or more' -and $rtx -match '80%' -and $rtx -match '27 calendar days or less' -and $rtx -match '50%' -and $rtx -match 'No refund' -and $rtx -match 'Full refund') ''
  Add-Check 'Refund request process and 14-day payment' ($body -match 'Refund Request Form' -and $body -match 'within 14 days') ''

  # student support (user requirement) and rights
  $need = [ordered]@{ 'ACI office 0401 741 018' = '0401 741 018'; 'Student Support Officer' = 'Student Support Officer'; 'Reading Writing Hotline' = '1300 655 506'; 'Reasonable adjustment' = 'reasonable adjustments'; 'Emergency 000' = '000'; 'Lifeline' = '13 11 14'; 'Beyond Blue' = '1300 22 4636'; '1800RESPECT' = '1800 737 732'; 'SA mental health triage' = '13 14 65'; 'TIS National' = '131 450' }
  $miss = @($need.Keys | ? { -not $body.Contains($need[$_]) })
  Add-Check 'Student support section complete' (@(Find-Tables $doc 'SUPPORT FROM ACI').Count -eq 1 -and @(Find-Tables $doc 'WELLBEING AND CRISIS SUPPORT').Count -eq 1 -and $miss.Count -eq 0) ($miss -join ', ')
  $rights = [ordered]@{ 'National Training Complaints Hotline' = '13 38 73'; 'SA Skills Commission' = '1800 006 488'; 'CBS SA' = '131 882'; 'OAIC' = '1300 363 992'; '24-hour acknowledgement' = 'within 24 hours'; '28-day appeal window' = '28 calendar days'; 'Independent review' = 'independent review'; 'Australian Consumer Law' = 'Australian Consumer Law'; 'USI' = 'Student Identifiers Act 2014'; 'NCVER' = 'NCVER' }
  $miss = @($rights.Keys | ? { -not $body.Contains($rights[$_]) })
  Add-Check 'Complaints, external bodies, ACL, USI and NCVER notices' ($miss.Count -eq 0) ($miss -join ', ')
  # Privacy Notice in the Schedule 1 form (NVETR Data Provision Requirements Instrument 2020 s6H), with ACI's APP 5 statements
  $sched1 = [ordered]@{ 'Schedule 1: why we collect' = 'so we can process and manage your enrolment in a vocational education and training (VET) course'; 'Schedule 1: NCVER as data custodian' = 'NCVER is the National VET Data Custodian'; 'Schedule 1: VET data system operators' = 'VET data system operators'; 'Schedule 1: DEWR notice' = 'dewr.gov.au/national-vet-data/vet-privacy-notice'; 'Schedule 1: surveys' = 'opt out of the survey at the time of being contacted'; 'Schedule 1: contact' = 'ask a question about this Privacy Notice'; 'APP 5.2(e): consequences' = 'If you do not give us the information we ask for'; 'APP 5.2(i): overseas' = 'outside Australia' }
  $miss = @($sched1.Keys | ? { -not $body.Contains($sched1[$_]) })
  Add-Check 'Privacy Notice in the Schedule 1 form, not the 2012 wording' ($miss.Count -eq 0 -and -not $body.Contains('Data Provision Requirements 2012')) ($miss -join ', ')
  # SRTO 2025 Std 2.1 disclosures and ACI's published enrolment and assessment terms
  $s21 = [ordered]@{ 'Changes notified 28 days ahead' = '28 days before the change'; 'How to withdraw' = 'To withdraw, tell us in writing'; 'Substitution' = 'take your place up to 5 working days'; 'Deferral' = 'A deferral is for up to six months'; 'No third party' = 'no third party delivers'; 'Credential within 30 days' = 'within 30 calendar days of you being assessed as competent'; 'Three free assessment opportunities' = 'two re-assessments'; 'LLND before enrolment (Std 2.2)' = 'Before we accept your enrolment or any fee' }
  $miss = @($s21.Keys | ? { -not $body.Contains($s21[$_]) })
  Add-Check 'SRTO 2025 Std 2.1/2.2 disclosures and published enrolment terms' ($miss.Count -eq 0) ($miss -join ', ')

  # acceptance
  $nt = @(Find-Tables $doc 'Student Name (printed)')
  Add-Check 'Student name printed in the acceptance' ($nt.Count -eq 1 -and (Get-RowValueText $nt[0] 'Student Name (printed)') -eq $fullName) ''
  $boxes = 0; foreach ($tb in $doc.Tables) { for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) { $rw = $tb.Rows($ri); if ($rw.Cells.Count -eq 2 -and (Get-CellText $rw.Cells(1)) -match '^(Student Signature|Parent or Guardian Signature|Signature$|Date$|Date Signed$)' -and $rw.Cells(2).Borders.Item(-1).LineWidth -ge 12) { $boxes++ } } }
  $wantBoxes = 4 + $(if ($st.under18) { 2 } else { 0 })
  Add-Check 'Signature and date boxes highlighted' ($boxes -ge $wantBoxes) "$boxes of $wantBoxes"
  if ($st.under18) { Add-Check 'Parent or guardian consent for an under-18 student' (@(Find-Tables $doc 'Parent or Guardian Name').Count -eq 1) '' }

  # pages
  $totalPages = $doc.ComputeStatistics(2)
  $inked = @{}; foreach ($pa in $doc.Paragraphs) { if (($pa.Range.Text -replace '[\s\a\f]', '') -or $pa.Range.InlineShapes.Count -or $pa.Range.Fields.Count) { $inked[[int]$pa.Range.Information(3)] = 1 } }
  $emptyPages = @(1..$totalPages | ? { -not $inked.ContainsKey($_) })
  Add-Check 'No blank pages' ($emptyPages.Count -eq 0) $(if ($emptyPages) { "blank: $($emptyPages -join ', ')" } else { "$totalPages pages" })
  $doc.Close($false)
} finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }

$results | Format-Table -AutoSize -Wrap | Out-String -Width 200
$fails = @($results | ? { $_.result -eq 'FAIL' })
"pages: $totalPages   checks: $($results.Count)   failed: $($fails.Count)"
if ($fails.Count) { "GATE: FAIL - do not issue"; exit 1 } else { "GATE: PASS"; exit 0 }

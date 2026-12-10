# Policy wording for the international Letter of Offer, aligned on 29 Oct 2026
# with ACI's published Student Policies (constructionadelaide.sa.edu.au/policies
# and culinaryadelaide.sa.edu.au/policies, the same text under both trading
# names) and with National Code Standard 7 as amended on 2 Oct 2026 (transfer
# restriction 12 months until 30 June 2027, then 6 months again). The template
# text it replaces said 80% attendance, reports to Home Affairs, release
# letters, 28-day refunds and 14-day complaint outcomes, none of which the
# published policies say. User decisions, 29 Oct 2026: ACI keeps only $300 when
# a visa applied for outside Australia is refused; the letter keeps its own
# phone numbers (08 7001 6145, after hours Daman Rana); Part H drops the RPL and
# moderation-on-appeal fees and adds the $50 records-copy fee.
# Where the published policy changes, change this file and rebuild.

$script:PolicyDash = [string][char]0x2014

# The paragraph whose text starts with $prefix ("E1 " + dash ...), found with Word's Find so a 1,500-paragraph scan is not needed.
function Find-HeadingPara($docObj, [string]$prefix, [int]$maxLen = 140, [switch]$Last) {
  $rg = $docObj.Content; $fd = $rg.Find; $fd.ClearFormatting(); $hit = $null
  while ($fd.Execute($prefix, $true, $false, $false, $false, $false, $true, 0)) {
    $pa = $rg.Paragraphs(1)
    if ($pa.Range.Start -eq $rg.Start -and $pa.Range.Text.Length -lt $maxLen) { if (-not $Last) { return $pa }; $hit = $pa }
    $rg.Collapse(0)
  }
  if ($hit) { return $hit }
  throw "Policy heading starting '$prefix' not found in the template."
}

# The national VET privacy notice in the form of Schedule 1 to the NVETR (Data Provision
# Requirements) Instrument 2020 (s6H; NCVER sample enrolment form v1.0.00, 10 July 2026),
# with ACI's APP 5.2(e) and (i)-(j) statements where the schedule asks the RTO for them.
# Shared by the international (J5) and domestic letters: kind 'h' sub-heading, 'p', 'b'.
function Get-Schedule1Notice([string]$tradingName, [string]$site, [string]$short = 'ACI', [string]$email = 'info@culinaryadelaide.sa.edu.au', [string]$phone = '0401 741 018', [string]$privacyUrl) {
  if (-not $privacyUrl) { $privacyUrl = "$site/privacy" }
  return @(
    @('h', 'Why we collect your personal information'),
    @('p', 'As a registered training organisation (RTO), we collect your personal information so we can process and manage your enrolment in a vocational education and training (VET) course with us.'),
    @('p', 'If you do not give us the information we ask for, we cannot enrol you, assess you, issue your qualification or Statement of Attainment, or report your training as the law requires.'),
    @('h', 'How we use your personal information'),
    @('p', 'We use your personal information to enable us to deliver VET courses to you, and otherwise, as needed, to comply with our obligations as an RTO.'),
    @('h', 'How we disclose your personal information'),
    @('p', 'We may be required by law, under the National Vocational Education and Training Regulator Act 2011 (Cth) (NVETR Act), to disclose the personal information we collect about you to the National Centre for Vocational Education Research Ltd (NCVER). We may also be required to provide personal information to a state training authority which may then disclose that information to NCVER. NCVER is the National VET Data Custodian and is responsible for collecting, managing, analysing and communicating research and statistics about the Australian VET sector.'),
    @('p', "$short does not send your personal information outside Australia, except to an education agent you applied through, in the country where that agent is based, under a written agreement that requires the agent to keep it confidential. Our student, learning, email and file systems keep your information in Australia."),
    @('h', 'How NCVER and other bodies handle your personal information'),
    @('p', 'NCVER will collect, hold, use and disclose your personal information in accordance with the law, including the Privacy Act 1988 (Cth) (Privacy Act), the NVETR Act, and the Student Identifiers Regulation 2014. NCVER may use and disclose your personal information for purposes that include populating authenticated VET transcripts; administration of VET; facilitation of statistics and research relating to education, including surveys and data linkage; and understanding the VET market.'),
    @('p', 'NCVER may disclose your personal information to the Australian Government Department of Employment and Workplace Relations (DEWR), other relevant Commonwealth authorities, State and Territory authorities (other than registered training organisations) that deal with matters relating to VET and VET regulators for the purposes for which the legislation above permits.'),
    @('p', 'NCVER may also disclose personal information to persons engaged by NCVER to conduct research on NCVER''s behalf. NCVER does not intend to disclose your personal information to any overseas recipients.'),
    @('p', 'Commonwealth and State and Territory government authorities who deal with or have responsibility for VET also have contracted IT operators that design, build, test, operate, maintain and host a VET data system used to collect and/or store VET data. VET data system operators are subject to a range of strict privacy, security, and confidentiality obligations. Your personal information may be used by VET data system operators to fulfil their contractual obligations, including ensuring that the VET data system is operating properly. VET data system operators and their contractors will be required to abide by the Australian Privacy Principles.'),
    @('p', 'Data submitted through a VET data system may undergo validation and quality assurance checks, which involve checking the submitted data against data held in other information systems, for example, the Unique Student Identifier Registry or the Australian Business Register.'),
    @('p', 'For more information about how NCVER will handle your personal information please refer to NCVER''s Privacy Policy at www.ncver.edu.au/privacy.'),
    @('p', 'DEWR is authorised by law, including the Privacy Act and the NVETR Act, to collect, use and disclose your personal information to fulfil its functions and activities, including:'),
    @('b', 'administration of VET, such as program administration, regulation, monitoring and evaluation'),
    @('b', 'facilitation of statistics and research relating to education, including surveys and data linkage'),
    @('b', 'understanding how the VET market operates for policy, workforce planning and consumer information.'),
    @('p', 'DEWR may be authorised by law to share "public sector data" with third parties, including under the Data Availability and Transparency Act 2022 (Cth) (DAT Act). "Public sector data" is defined in the DAT Act to mean "data lawfully collected, created or held by or on behalf of a Commonwealth body..." and therefore includes any data collected by the department as part of performing VET related functions.'),
    @('p', 'For more information about how DEWR will handle your personal information, please refer to the DEWR VET Privacy Notice at https://www.dewr.gov.au/national-vet-data/vet-privacy-notice. If you cannot open it, ask us and we will give you a copy.'),
    @('h', 'Surveys'),
    @('p', 'You may receive a student survey from a government department or an NCVER employee, agent, third party contractor, or another authorised agency. Please note you may opt out of the survey at the time of being contacted.'),
    @('h', 'Contact information'),
    @('p', "At any time, you may contact $tradingName to:"),
    @('b', 'request access to your personal information'),
    @('b', 'correct your personal information'),
    @('b', 'make a complaint about how your personal information has been handled'),
    @('b', 'ask a question about this Privacy Notice.'),
    @('p', "Email $email or phone $phone. Our Privacy Policy is at $privacyUrl. If you are not satisfied with how we handle a privacy complaint, you can contact the Office of the Australian Information Commissioner (oaic.gov.au, 1300 363 992).")
  )
}

# Puts new paragraphs at $pos, each a copy of an exemplar paragraph (body or bullet) with new text, so they match the template exactly.
function Add-PolicyParas($docObj, [int]$pos, [object[]]$items, $exBody, $exBullet) {
  if ($items[0] -is [string]) { $items = , $items }   # PowerShell flattens a one-item @(@(...)) into its two strings
  foreach ($it in $items) {
    $ex = if ($it[0] -eq 'b') { $exBullet } else { $exBody }
    $docObj.Range($pos, $pos).FormattedText = $ex.Range.FormattedText
    $pr = $docObj.Range($pos, $pos).Paragraphs(1).Range
    $tx = $pr.Duplicate; $tx.MoveEnd(1, -1) | Out-Null; $tx.Text = $it[1]
    if ($it[0] -eq 'h') { $tx.Font.Bold = 1 }   # a sub-heading: a body paragraph in bold
    $pos = $docObj.Range($pos, $pos).Paragraphs(1).Range.End
  }
  return $pos
}

# Replaces everything between one heading and the next with $items; optionally renames the heading.
function Set-PolicySection($docObj, [string]$from, [string]$to, [object[]]$items, $exBody, $exBullet, [string]$newHeading, [switch]$Last) {
  $h = Find-HeadingPara $docObj $from -Last:$Last
  if ($newHeading) { $ht = $h.Range.Duplicate; $ht.MoveEnd(1, -1) | Out-Null; $ht.Text = $newHeading }
  $start = $h.Range.End
  $end = (Find-HeadingPara $docObj $to).Range.Start
  if ($docObj.Range($start, $end).Tables.Count) { throw "Policy section '$from' holds a table; replace its rows instead." }
  [void](Add-PolicyParas $docObj $end $items $exBody $exBullet)
  $docObj.Range($start, $end).Delete() | Out-Null
}

# Row in any table whose first cell starts with $label: new label (optional) and value.
function Set-AnyRow($docObj, [string]$label, [string]$newLabel, [string]$value) {
  foreach ($tb in $docObj.Tables) {
    for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) {
      $rw = $tb.Rows($ri)
      if ($rw.Cells.Count -ge 2 -and (Get-CellText $rw.Cells(1)) -like "$label*") {
        if ($newLabel) { Set-CellValue $rw.Cells(1) $newLabel }
        Set-CellValue $rw.Cells(2) $value; return
      }
    }
  }
  throw "Policy row '$label' not found."
}

function Set-PolicyText($docObj, [string]$adminTxt, [string]$tradingName, [string]$site) {
  $D = $script:PolicyDash
  $exBody = Find-HeadingPara $docObj 'Students experiencing difficulties with course content' 100000
  $exBullet = Find-HeadingPara $docObj 'One-on-one sessions with a trainer' 100000
  $done = New-Object System.Collections.Generic.List[string]

  # ---- A1, A2, A5: course progress and attendance (Course Progress policy)
  Set-PolicySection $docObj "A1 $D" "A2 $D" @(
    @('p', 'You make satisfactory course progress in a study period (each term in your course timetable) if you are assessed competent in at least 50% of the units scheduled for that study period. A unit counts as competent when you have been assessed competent in all of its assessment tasks, including any re-assessment, by the end of the study period. Units granted through recognition of prior learning or credit transfer count as competent.'),
    @('p', 'Units you have not completed are carried into your next study period with a support plan. You must still finish every unit within the course duration on your Confirmation of Enrolment (CoE). ACI extends that duration only for compassionate or compelling circumstances, while you are on a support plan, or after an approved deferral or suspension.'),
    @('p', 'Halfway through each study period your trainer checks your progress. If you are at risk (competent in fewer than half of the units due by then, a not satisfactory assessment result, or five consecutive days of unapproved absence), ACI will:'),
    @('b', 'contact you within 5 working days;'),
    @('b', 'meet with you and agree a written support plan within 10 working days;'),
    @('b', 'review your progress on a date set in the plan.'),
    @('p', 'If you have not made satisfactory progress by the end of a study period, ACI will write to you with its intention to report you to the Department of Education through PRISMS, its reasons, and your 20 working days to appeal (Part I). ACI reports you only after the internal and any external appeal has finished and supports the decision, or after you have not appealed within 20 working days, chosen not to use the external process, or withdrawn from the appeal in writing. A report may lead to the cancellation of your visa.'),
    @('p', 'No more than one-third of the units in your course may be delivered online or by distance learning, and in every compulsory study period you must study at least one unit face to face, unless it is the last unit of your course.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "A2 $D" "A3 $D" @(
    @('p', 'ACI does not set a minimum attendance requirement and does not report students for attendance. You are still expected to attend every scheduled class.'),
    @('p', 'If you are absent for five consecutive days without approval, ACI will contact you, because absence is an early sign that you may need support, and the at-risk process in A1 begins.')
  ) $exBody $exBullet
  [void](Edit-ReplaceAll $docObj 'Satisfactory course progress (see A1) and attendance of at least 80% (see A2) must be maintained in all enrolled courses.' 'Satisfactory course progress (see A1) must be maintained in all enrolled courses, and you are expected to attend every scheduled class (see A2).')
  $done.Add('A1/A2 course progress and attendance')

  # ---- Part B: RPL is free once enrolled (Assessment, RPL and Credit Transfer policy)
  [void](Edit-ReplaceAll $docObj "A non-refundable RPL assessment fee applies $D see the Schedule of Fees." 'There is no extra charge for RPL while you are enrolled in the course, and RPL is granted for whole units only.')

  # ---- Part E: transfers (Transfer Between Providers policy; National Code Standard 7 as amended 2 Oct 2026)
  Set-PolicySection $docObj "Part E $D" "E1 $D" @(
    @('p', 'Under Standard 7 of the National Code of Practice 2018, an overseas student may not transfer to another registered provider during the transfer restriction period of their principal course unless the provider they are leaving releases them or an exception applies. From 2 October 2026 to 30 June 2027 the restriction period is the first 12 months of the principal course; from 1 July 2027 it is the first 6 months. The 12-month period also applies to students already enrolled who have not yet completed 12 months of their principal course.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "E1 $D" "E2 $D" @(
    @('p', 'To transfer during the restriction period you need a release from ACI. Apply in writing to the Student Support Officer and attach a valid offer of enrolment from the other registered provider. ACI will assess your request and give you a written decision within 10 working days. If you are under 18, ACI also needs written support from your parent or legal guardian, and confirmation of your welfare arrangements with the new provider.'),
    @('p', 'ACI will grant a release where the transfer is in your best interests, including where:'),
    @('b', 'you will be reported for unsatisfactory course progress even after taking part in ACI''s support strategy;'),
    @('b', 'there is evidence of compassionate or compelling circumstances;'),
    @('b', 'ACI has not delivered your course as set out in this Written Agreement;'),
    @('b', 'your reasonable expectations about the course are not being met;'),
    @('b', 'you were misled by ACI, or by an education or migration agent, about ACI or your course;'),
    @('b', 'an appeal on another matter has decided that you should be released.'),
    @('p', 'ACI may refuse a release where you have not provided a valid offer from another provider, where the new course is not in your best interests and no compassionate or compelling circumstance applies, or where you are trying to avoid being reported for course progress without taking part in ACI''s support strategy. Owing fees is not, by itself, a reason to refuse a release.'),
    @('p', 'A release costs nothing. If ACI grants one, it records the release in PRISMS and advises you to contact the Department of Home Affairs about whether you need a new visa.'),
    @('p', 'If ACI refuses your request, it will tell you its reasons in writing and that you have 20 working days to appeal (Part I). ACI will not finalise the refusal until the appeal finds in its favour, the 20 working days pass without an appeal, or you withdraw from the appeal process.')
  ) $exBody $exBullet "E1 $D Transfers During the Restriction Period"
  Set-PolicySection $docObj "E2 $D" "E3 $D" @(
    @('p', 'Once you have completed the restriction period of your principal course, you do not need a release from ACI to transfer, as long as the change is in line with your visa conditions. Tell ACI in writing on the Deferral, Suspension, Cancellation and Withdrawal (DSCW) Form; ACI reports the end of your enrolment to the Department of Education through PRISMS. Refunds are worked out under Part F.')
  ) $exBody $exBullet "E2 $D Transfers After the Restriction Period"
  Set-PolicySection $docObj "E3 $D" "Part F $D" @(
    @('p', 'ACI will not knowingly enrol you before you have completed the restriction period of your principal course with another provider (12 months until 30 June 2027, then 6 months), unless:'),
    @('b', 'your current provider, or your course, is no longer registered;'),
    @('b', 'your current provider has had a sanction imposed that stops you continuing your course there;'),
    @('b', 'your current provider has released you and recorded the release in PRISMS; or'),
    @('b', 'a government sponsor has given written support for the change.'),
    @('p', 'PRISMS does not allow ACI to create a Confirmation of Enrolment for a student who is still transfer restricted. ACI pays no education agent commission for a student transferring from another provider.')
  ) $exBody $exBullet
  $done.Add('Part E transfers (12-month restriction to 30 Jun 2027)')

  # ---- Part F: refunds (Fees and Refunds policy)
  Set-PolicySection $docObj "Part F $D" "F1 $D" @(
    @('p', 'Ask for a refund in writing on the Refund Request Form, available from reception or on the ACI website, signed by you. Refunds are paid to the bank account you nominate on the form, and only to you unless you tell ACI in writing to pay someone else. Approved refunds are paid within 14 days of your written request, with a written statement of how the refund was calculated. Fees paid to an education agent on ACI''s behalf are treated as fees paid to ACI.')
  ) $exBody $exBullet
  $rf = Find-Table $docObj 'Circumstance'
  Set-AnyRow $docObj 'Student visa refused' 'Student visa refused before the course starts' 'Visa applied for outside Australia: refund of all fees received, less $300. Send a copy of the refusal letter with your Refund Request Form. Visa applied for in Australia: the withdrawal terms below apply.'
  Set-AnyRow $docObj 'Written withdrawal received by ACI 28' 'You withdraw in writing 28 calendar days or more before the course starts' '80% of the tuition and materials fees paid'
  Set-AnyRow $docObj 'Written withdrawal received by ACI fewer' 'You withdraw in writing 27 calendar days or less before the course starts' '50% of the tuition and materials fees paid'
  Set-AnyRow $docObj 'Withdrawal notified on or after' 'You withdraw on or after the day the course starts' 'No refund of fees paid'
  for ($ri = 1; $ri -le $rf.Rows.Count; $ri++) {
    $rw = $rf.Rows($ri); if ($rw.Cells.Count -ne 1) { continue }
    $tx = Get-CellText $rw.Cells(1)
    if ($tx -like '*non-refundable under all circumstances*') {
      Set-CellValue $rw.Cells(1) "The Application/Administration Fee of $adminTxt is non-refundable, except where a student visa applied for outside Australia is refused before the course starts: ACI then keeps only `$300. The agreed starting date is the date the course was scheduled to start, or a later date agreed in writing between ACI and the student."
    }
    if ($tx -like '*not included in any refund calculation*') {
      foreach ($pa in @($rw.Cells(1).Range.Paragraphs)) {
        $pt = $pa.Range.Text.Trim()
        if ($pt -like 'Cost of textbooks*') { $r2 = $pa.Range.Duplicate; $r2.MoveEnd(1, -1) | Out-Null; $r2.Text = 'Textbooks, workbooks, equipment and other materials already issued to you.' }
      }
    }
  }
  [void](Add-PolicyParas $docObj (Find-HeadingPara $docObj "F2 $D").Range.Start @(
    @('b', 'No refund is given for classes you miss, and a refund cannot be transferred to another person.'),
    @('b', 'If your enrolment is cancelled for misconduct after a formal warning, no refund is given. You may appeal the cancellation.'),
    @('b', 'If serious personal circumstances caused you to withdraw, tell ACI when you ask: the CEO may offer you a credit towards another course or a refund.'),
    @('b', 'If ACI refuses a refund request, it gives you its reasons in writing and you may appeal (Part I).')
  ) $exBody $exBullet)
  # the agent-commission line is the last of its list, so it goes with the paragraph mark before it
  [void](Edit-ReplaceAll $docObj '^pAgent commissions paid by the student or through ACI on behalf of the student.' '')
  Set-AnyRow $docObj 'ACI offers alternative placement' '' 'Within 14 days of the default, ACI offers you a place in a suitable alternative course at no extra cost. You may accept or refuse the offer in writing.'
  Set-AnyRow $docObj 'ACI cannot place the student' '' 'Within 14 days of the default, ACI refunds the tuition fees you have paid for the part of the course not delivered, and issues a Statement of Attainment for any units you have completed.'
  $done.Add('Part F refunds (14 days, $300 offshore visa refusal)')

  # ---- Part G: deferral, suspension, cancellation, withdrawal (DSCW policy)
  Set-PolicySection $docObj "Part G $D" "G1 $D" @(
    @('p', 'Deferring, suspending or cancelling your enrolment may affect your student visa. ACI reports these changes to the Department of Education through PRISMS as the ESOS Act requires; contact the Department of Home Affairs for advice on what a change means for your visa. If you leave Australia and do not return to study, tell ACI and the Department of Home Affairs.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "G1 $D" "G2 $D" @(
    @('p', 'You can ask to defer or suspend your studies only for compassionate or compelling circumstances: circumstances beyond your control that affect your course progress or wellbeing. Examples include:'),
    @('b', 'serious illness or injury, supported by a medical certificate;'),
    @('b', 'the death of a close family member;'),
    @('b', 'major political upheaval or a natural disaster in your home country that requires you to travel;'),
    @('b', 'a traumatic experience, such as being involved in or witnessing a serious accident or crime;'),
    @('b', 'being unable to start on time because your student visa has been delayed.'),
    @('p', 'Apply on the Deferral, Suspension, Cancellation and Withdrawal (DSCW) Form with your evidence, by email to info@culinaryadelaide.sa.edu.au or through the Student Support Officer. Apply for a deferral before your course starts, and for a suspension at least 10 working days before you want it to start (ACI may waive this in an emergency). A suspension is normally approved for no more than six months.'),
    @('p', 'ACI will tell you its decision in writing, with reasons. If it approves, ACI gives you an updated Confirmation of Enrolment and reports the change to the Department of Education through PRISMS.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "G2 $D" "G3 $D" @(
    @('p', 'ACI may suspend or cancel your enrolment for:'),
    @('b', 'misbehaviour (see the Student Code of Conduct);'),
    @('b', 'not paying fees as required by this Written Agreement;'),
    @('b', 'not meeting other conditions of this Written Agreement.'),
    @('p', 'Reporting for unsatisfactory course progress is dealt with under A1.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "G3 $D" "G4 $D" @(
    @('p', 'Before ACI suspends or cancels your enrolment, it will write to you with its intention and its reasons, and tell you that you have 20 working days to appeal (Part I). If you are under 18, ACI also tells your parent or legal guardian.'),
    @('p', 'The suspension or cancellation does not take effect until the appeal process is finished. The only exception is where your health or wellbeing, or the wellbeing of others, is likely to be at risk. ACI then reports the change to the Department of Education through PRISMS, which may lead to the cancellation of your visa.'),
    @('p', 'You can withdraw by completing the DSCW Form; refunds are worked out under Part F. If you owe fees when you withdraw, ACI still processes your withdrawal and reports it as the ESOS Act requires. The fees you owe remain a debt to ACI: they are deducted from any refund due to you and may be recovered through a debt collection agency. Your certificate or Statement of Attainment for completed units is issued only after all agreed fees are paid, within 30 calendar days of payment.')
  ) $exBody $exBullet "G3 $D Before a Suspension, Cancellation or Withdrawal"
  $done.Add('Part G deferral, suspension, cancellation, withdrawal')

  # ---- Part H: fees the policies allow
  $fh = Find-Table $docObj 'Fee Item'
  [void](Remove-RowLike $fh 'Moderation on appeal'); [void](Remove-RowLike $fh 'RPL assessment fee')
  for ($ri = 1; $ri -le $fh.Rows.Count; $ri++) {
    $c1 = Get-CellText $fh.Rows($ri).Cells(1)
    if ($c1 -like 'Re*assessment*' -and $c1 -match 'practical') { Set-CellValue $fh.Rows($ri).Cells(1) "Re-assessment $D practical (third and later re-assessments)"; Set-CellValue $fh.Rows($ri).Cells(2) '$200' }
    elseif ($c1 -like 'Re*assessment*' -and $c1 -match 'written|theory') { Set-CellValue $fh.Rows($ri).Cells(1) "Re-assessment $D written/theory (third and later re-assessments)"; Set-CellValue $fh.Rows($ri).Cells(2) '$150' }
  }
  $nr = $fh.Rows.Add(); Set-CellValue $nr.Cells(1) 'Copies of your records'; Set-CellValue $nr.Cells(2) '$50'
  $done.Add('Part H: RPL and appeal fees removed, records copies $50 added, re-assessment after three free attempts')

  # ---- Part I: complaints and appeals (Complaints and Appeals policy)
  Set-PolicySection $docObj "I2 $D" "I3 $D" @(
    @('b', 'You can complain or appeal in any way; the form is preferred. There is no time limit for a complaint.'),
    @('b', 'Lodge an appeal within 28 calendar days of being told about the decision. To appeal a decision to defer, suspend or cancel your enrolment, report you for course progress, or refuse a transfer, you have 20 working days from ACI''s notice.'),
    @('b', 'ACI acknowledges your complaint or appeal in writing within 24 hours, assesses how urgent it is within 2 working days, and starts dealing with it within 7 calendar days. Matters involving safety, harassment or discrimination are dealt with immediately.'),
    @('b', 'Your matter is handled by a person not involved in it. You can bring a support person to any meeting, and the internal process is free.'),
    @('b', 'ACI aims to give you a written outcome, with reasons, within 30 calendar days, and updates you in writing at least every two weeks.'),
    @('b', 'Your enrolment continues while a complaint or appeal is dealt with, unless your health or safety, or the safety of others, is at risk.'),
    @('b', 'Decisions in your favour are put into effect straight away. Records are kept confidentially for at least five years.')
  ) $exBody $exBullet
  Set-PolicySection $docObj "I3 $D" "I4 $D" @(
    @('p', 'If you are not satisfied with the outcome, you can ask the Office Manager for a review by a person independent of ACI. ACI arranges and pays for the review. The reviewer gives a recommendation within 14 calendar days, and ACI accepts and carries it out.')
  ) $exBody $exBullet
  $eb = Find-Table $docObj 'External Body'
  foreach ($pair in @(@('National Training Complaints Hotline', 'Phone: 13 38 73 (training and assessment matters)'), @('Office of the Australian Information Commissioner (OAIC)', 'Phone: 1300 363 992  |  www.oaic.gov.au (privacy)'))) {
    $nr = $eb.Rows.Add(); Set-CellValue $nr.Cells(1) $pair[0]; Set-CellValue $nr.Cells(2) $pair[1]
  }
  [void](Add-PolicyParas $docObj (Find-HeadingPara $docObj "Part J $D").Range.Start @(
    @('p', 'Within 10 working days of ACI''s internal process finishing, ACI writes to you about the Overseas Students Ombudsman. If an external body decides in your favour, ACI carries out its decision straight away and tells you what it has done.')
  ) $exBody $exBullet)
  $done.Add('Part I complaints (30-day outcome, 14-day independent review, hotline and OAIC)')

  # ---- Privacy (Privacy Policy)
  [void](Edit-ReplaceAll $docObj 'Report to the Department of Home Affairs via PRISMS as required by law.' 'Report to the Department of Education through PRISMS, and to the Department of Home Affairs, as required by law.')
  [void](Add-PolicyParas $docObj (Find-HeadingPara $docObj "J4 $D").Range.Start @(
    @('p', 'If you applied through an education agent outside Australia, ACI shares information about your application and enrolment with that agent, in the country where the agent is based, under a written agreement that requires the agent to keep it confidential. ACI''s student management system, learning management system, email and file storage keep your information in Australia.'),
    @('p', 'Computer programs assist ACI staff in two areas: scoring your language, literacy, numeracy and digital skills assessment, and producing course progress reports. A staff member reviews and approves every decision; no decision is made solely by a computer program. To ask for a review, email info@culinaryadelaide.sa.edu.au; a staff member responds within 10 business days.')
  ) $exBody $exBullet)
  # J5: the national VET privacy notice in the Schedule 1 form, replacing the Data Provision Requirements 2012 text
  Set-PolicySection $docObj "J5 $D" "J6 $D" (@(, @('p', 'Every RTO must give its students the following national VET privacy notice. ACI''s own Privacy Policy and the Privacy Collection Notice at the front of this agreement say how ACI itself handles your information.')) + (Get-Schedule1Notice $tradingName $site)) $exBody $exBullet "J5 $D National VET Privacy Notice"
  # closing declaration: the ESOS collection statement kept (Regulations 2019, not 2001), the 2012 NCVER consent replaced
  Set-PolicySection $docObj 'PRIVACY COLLECTION NOTICE' "Part K $D" @(
    @('p', 'I have read the National VET Privacy Notice in J5 and understand how ACI, NCVER and government bodies collect, use and disclose my personal information.'),
    @('p', "I agree that information is collected on this form and during my enrolment in order to meet $tradingName obligations under the Education Services for Overseas Students Act 2000 and the National Code of Practice for Providers of Education and Training to Overseas Students 2018 and to ensure compliance with the conditions of my visas and obligations under Australian immigration laws generally."),
    @('p', 'The authority to collect this information is contained in the Education Services for Overseas Students Act 2000, the Education Services for Overseas Students Regulations 2019 and the National Code of Practice for Providers of Education and Training to Overseas Students 2018.'),
    @('p', 'Information collected on this form and during my enrolment can be provided, in certain circumstances, to the Australian Government and designated authorities and, if relevant, the Tuition Protection Service. In other instances, information collected on this form or during my enrolment cannot be disclosed without my consent unless authorised or required by law.')
  ) $exBody $exBullet -Last
  [void](Edit-ReplaceAll $docObj 'Data Provision Requirements 2012' 'NVETR (Data Provision Requirements) Instrument 2020')
  Set-AnyRow $docObj "Australian Government $D DHA" "Australian Government $D Education and Home Affairs" 'The Department of Education (through PRISMS) and the Department of Home Affairs, for enrolment, deferral, suspension, cancellation, course progress and visa-related reporting required under the ESOS Act.'
  [void](Edit-ReplaceAll $docObj 'sa.edu.au/privacy or on request' 'sa.edu.au/docs/privacy-policy or on request')
  Set-AnyRow $docObj 'Access (APP 12)' '' 'Asking to see the information ACI holds about you costs nothing. Use the Student Records Request Form, available from any staff member; ACI responds within 2 business days to arrange access, usually in person after confirming your identity. Copies of your records cost $50 (Part H), which ACI may reduce or waive in financial hardship.'
  Set-AnyRow $docObj 'Complaints (APP 1)' '' 'If you believe ACI has mishandled your personal information, contact the CEO at info@culinaryadelaide.sa.edu.au; ACI responds within 30 days. If you are not satisfied, complain to the Office of the Australian Information Commissioner (OAIC): www.oaic.gov.au  |  Phone: 1300 363 992'
  $done.Add('Privacy: Department of Education via PRISMS, overseas agents, automated decisions, access within 2 business days')
  return $done
}

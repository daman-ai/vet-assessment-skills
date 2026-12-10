# Shared by Build-Loo.ps1 and Test-Loo.ps1 so the letter and its gate compute
# dates, fees and the payment plan the same way. Dot-source it.

$script:INV = [Globalization.CultureInfo]::InvariantCulture
$script:AUD = [Globalization.CultureInfo]::GetCultureInfo('en-AU')
# the only college mailboxes a letter may give, for both brands (user, 28 Oct 2026)
$script:COLLEGE_MAILBOXES = @('info@culinaryadelaide.sa.edu.au', 'admissions@culinaryadelaide.sa.edu.au')
# the most a student pays with the signed acceptance (user, 28 Oct 2026)
$script:INITIAL_CAP = [decimal]1500

function ConvertTo-LooDate([string]$text) {
  return [datetime]::ParseExact($text.Trim(), 'dd/MM/yyyy', $script:INV)
}
function Format-LooDate([datetime]$day) { return $day.ToString('dd/MM/yyyy', $script:INV) }
function Format-Aud([decimal]$amount) { return $amount.ToString('C2', $script:AUD) }

# Default course end date: start + duration in weeks x 7 days (the rule the
# template's own fee sheet used: =E2+D2*7).
function Get-LooEndDate([datetime]$start, [int]$weeks) { return $start.AddDays(7 * $weeks) }

# 5 instalments for a course of 6 months (26 weeks) or less, 10 for 52 weeks or
# more. Anything in between has no house rule: return 0 so the caller asks.
function Get-InstalmentCount([int]$weeks) {
  if ($weeks -ge 52) { return 10 }
  if ($weeks -le 26) { return 5 }
  return 0
}

# The weeks rule first; between 27 and 51 weeks a course may carry its own
# count in the college profile (culinary SIT40521 / SIT50422 at 30 weeks: 5,
# user, 29 Oct 2026). 0 = no rule, so the caller asks.
function Get-RuleInstalments($offerDoc, $course) {
  $n = Get-InstalmentCount ([int]$course.durationWeeks)
  if ($n -gt 0) { return $n }
  $pc = @((Get-LooProfile $offerDoc).courses) | ? { $_.code -eq $course.code } | select -First 1
  if ($pc -and [int]$pc.instalments -gt 0) { return [int]$pc.instalments }
  return 0
}

function Get-CourseFees($course) {
  [decimal]$materials = 0
  foreach ($line in @($course.fees.materials)) { $materials += [decimal]$line.amount }
  [decimal]$tuition = $course.fees.tuition
  [decimal]$admin = $course.fees.admin
  [decimal]$depTuition = $course.initialPayment.tuition
  [decimal]$depMaterials = $course.initialPayment.materials
  # noInitialPayment (a later course in a package only, user 26 Nov 2026): no initial payment;
  # the whole fee, administration fee included, goes into that course's instalments
  if ($course.noInitialPayment) {
    return [pscustomobject]@{
      tuition = $tuition; materials = $materials; admin = $admin
      total = $tuition + $materials + $admin
      initialTuition = [decimal]0; initialMaterials = [decimal]0; initial = [decimal]0; noInitial = $true
    }
  }
  return [pscustomobject]@{
    tuition = $tuition; materials = $materials; admin = $admin
    total = $tuition + $materials + $admin
    initialTuition = $depTuition; initialMaterials = $depMaterials
    initial = $admin + $depTuition + $depMaterials; noInitial = $false
  }
}

# One row per payment. The initial payment (admin fee + deposits) is due with
# the signed acceptance; the balance is split into equal monthly instalments due
# on the 1st of each month, starting on the 1st of the month AFTER the course
# start date. The last instalment absorbs the rounding.
function Get-PaymentPlan($offerDoc) {
  $rows = New-Object System.Collections.Generic.List[object]
  foreach ($course in @($offerDoc.courses)) {
    $fee = Get-CourseFees $course
    $start = ConvertTo-LooDate $course.startDate
    $count = [int]$course.instalments
    if ($count -le 0) { $count = Get-RuleInstalments $offerDoc $course }
    if ($count -le 0) { throw "$($course.code): $($course.durationWeeks) weeks has no instalment rule. Set courses[].instalments in offer.json." }
    # only the first course's initial payment comes with the signed acceptance (and it may not
    # exceed $INITIAL_CAP); a later course in a package takes its own 14 days before it starts
    if ($fee.noInitial -and $course -eq @($offerDoc.courses)[0]) { throw "$($course.code): noInitialPayment applies only to a later course in a package; the first course's initial payment comes with the signed acceptance." }
    if ($fee.noInitial) {
      # no initial payment row: the instalments carry the whole fee
    } elseif ($course -eq @($offerDoc.courses)[0]) {
      $rows.Add([pscustomobject]@{ code = $course.code; number = 0; due = 'With signed acceptance'; dueDate = $null
        description = 'Initial payment: non-refundable administration fee, tuition deposit and materials deposit'; amount = $fee.initial })
    } else {
      $initDue = $start.AddDays(-14)
      $rows.Add([pscustomobject]@{ code = $course.code; number = 0; due = (Format-LooDate $initDue); dueDate = $initDue
        description = "Initial payment for $($course.code), 14 days before it starts: administration fee, tuition deposit and materials deposit"; amount = $fee.initial })
    }
    [decimal]$balance = $fee.total - $fee.initial
    [decimal]$each = [Math]::Floor($balance / $count * 100) / 100
    # a negotiated plan may fix the instalment (e.g. $860 x 20 + $800); the last one takes the rest
    if ([decimal]$course.instalmentAmount -gt 0) {
      $each = [decimal]$course.instalmentAmount
      $last = $balance - $each * ($count - 1)
      if ($last -le 0 -or $last -gt $each) { throw "$($course.code): instalmentAmount $each x $count does not fit the balance $balance." }
    }
    $first = (New-Object datetime $start.Year, $start.Month, 1).AddMonths(1)
    # firstInstalmentDate (user, 26 Nov 2026): a set first instalment on the 1st, on or after the start
    if ($course.firstInstalmentDate) {
      $first = ConvertTo-LooDate $course.firstInstalmentDate
      if ($first.Day -ne 1 -or $first -lt $start) { throw "$($course.code): firstInstalmentDate $($course.firstInstalmentDate) must be the 1st of a month, on or after the start date." }
    }
    for ($n = 1; $n -le $count; $n++) {
      [decimal]$amt = if ($n -eq $count) { $balance - $each * ($count - 1) } else { $each }
      $dueOn = $first.AddMonths($n - 1)
      $rows.Add([pscustomobject]@{ code = $course.code; number = $n; due = (Format-LooDate $dueOn); dueDate = $dueOn
        description = "Instalment $n of $count"; amount = $amt })
    }
  }
  return $rows
}

function Get-StudentFullName($offerDoc) {
  return ("{0} {1}" -f $offerDoc.student.givenNames.Trim(), $offerDoc.student.familyName.Trim()).Trim()
}

# One profile per trading name of Bush Tukka Pty Ltd (assets\profiles\*.json):
# trading name, website, template, course photo URL pattern, tagline line and
# CRICOS course list. offer.json's "college" picks it ("ACI Construction",
# "ACI Culinary", the trading name, or the profile id).
function Get-LooProfile($offerDoc) {
  $want = ([string]$offerDoc.college).Trim()
  foreach ($pf in Get-ChildItem (Join-Path $PSScriptRoot '..\assets\profiles\*.json')) {
    $prof = [IO.File]::ReadAllText($pf.FullName) | ConvertFrom-Json
    if (@($prof.id, $prof.college, $prof.tradingName) + @($prof.aliases) -contains $want) { return $prof }
  }
  throw "offer.json college '$want' matches no profile in assets\profiles. Use 'ACI Construction' or 'ACI Culinary'."
}

# Advanced standing for a course the profile offers only after an earlier one.
# Returns $null for an ordinary course; otherwise the earlier course, whether it
# is satisfied (earlier in this package, or evidenced as completed in
# courses[].advancedStanding.evidence), and the sentence for the letter.
function Get-AdvancedStanding($prof, $course, [object[]]$allCourses) {
  $pc = @($prof.courses | ? { $_.code -eq $course.code })[0]
  if (-not $pc -or -not $pc.advancedStandingFrom) { return $null }
  $from = $pc.advancedStandingFrom
  $fromTitle = (@($prof.courses | ? { $_.code -eq $from })[0]).title
  $idx = [array]::IndexOf(@($allCourses | % { $_.code }), $course.code)
  $inPackage = $idx -gt 0 -and @($allCourses[0..($idx - 1)] | ? { $_.code -eq $from }).Count -gt 0
  $evidence = if ($course.advancedStanding) { [string]$course.advancedStanding.evidence } else { '' }
  $credited = @($course.units | ? { $_.credited }).Count
  $basis = if ($inPackage) { "on completing $from $fromTitle earlier in this package" } elseif ($evidence) { "for $from $fromTitle ($evidence)" } else { "once $from $fromTitle is completed" }
  $creditText = if ($credited) { "$credited units shown as credit in the unit list below are granted" } else { 'units shared with that course are granted as credit' }
  $text = "This course is offered with advanced standing $basis`: $creditText, so the course runs $($pc.weeksWithStanding) weeks. Credit is confirmed in writing before the course starts."
  return [pscustomobject]@{ from = $from; fromTitle = $fromTitle; satisfied = ($inPackage -or [bool]$evidence); inPackage = $inPackage; weeks = $pc.weeksWithStanding; text = $text }
}

# The NovaCore document-control footer for this letter: the profile's docControl
# entry for the course code, or for a package its codes joined with '+' in course
# order. $null when the profile keeps no register (culinary, for now); a throw
# when it does and this letter has no number, because an uncontrolled copy must
# not go out.
function Get-DocControl($prof, [string[]]$codes) {
  if (-not $prof.docControl) { return $null }
  $key = $codes -join '+'
  $entry = $prof.docControl.$key
  if (-not $entry) { throw "No NovaCore document number is recorded for $key in profile $($prof.id) (docControl): ask the user for it." }
  return [pscustomobject]@{ key = $key; props = $entry }
}
function Read-OfferJson([string]$file) {
  $text = [IO.File]::ReadAllText($file)
  return ($text | ConvertFrom-Json)
}

# Which price list applies to a letter. A profile with priceLists (construction: 2026
# promotion to 30 Dec 2026, 2027 early acceptance to 31 Mar 2027, then 2027 list - user
# 27 Nov 2026) takes the entry whose from/to covers the date of issue; otherwise the
# profile's promotion while the date of issue is on or before its validTo, else standard.
function Get-PriceBasis($prof, [datetime]$issue) {
  if ($prof.priceLists) {
    foreach ($pl in @($prof.priceLists.lists)) {
      $okFrom = -not ([string]$pl.from).Trim() -or $issue -ge (ConvertTo-LooDate $pl.from)
      $okTo = -not ([string]$pl.to).Trim() -or $issue -le (ConvertTo-LooDate $pl.to)
      if ($okFrom -and $okTo) { return [string]$pl.basis }
    }
    return 'standard'
  }
  if ($prof.promotion -and $issue -le (ConvertTo-LooDate $prof.promotion.validTo)) { return 'promotional' }
  return 'standard'
}

# The fee bases a profile can name: standard, promotional and every priceLists basis.
function Get-PriceBases($prof) {
  $b = @('promotional', 'standard')
  if ($prof.priceLists) { $b += @($prof.priceLists.lists | % { [string]$_.basis }) }
  return @($b | Select-Object -Unique)
}

# The profile's fees for a course under a basis: tuition, admin, materials[] and initialPayment.
# A course with no fees under a priceLists basis (2027 prices not set for it) takes the
# profile's fallbackBasis, so build and gate read the same figures.
function Get-ProfileFees($prof, [string]$code, [string]$basis) {
  $pc = @($prof.courses | ? { $_.code -eq $code })[0]
  if (-not $pc -or -not $pc.fees) { return $null }
  if (-not $pc.fees.$basis -and $prof.priceLists -and $prof.priceLists.fallbackBasis -and
      @($prof.priceLists.lists | ? { $_.basis -eq $basis }).Count) { $basis = [string]$prof.priceLists.fallbackBasis }
  if (-not $pc.fees.$basis) { return $null }
  return $pc.fees.$basis
}

# Fills each course's fees and initialPayment from the profile when offer.json leaves
# them out, and feeBasis from the date of issue when it is blank. Build and gate both
# call it, so they read the same figures.
function Complete-OfferFees($offerDoc, $prof) {
  $basis = [string]$offerDoc.feeBasis
  if (-not $basis.Trim()) {
    $basis = Get-PriceBasis $prof (ConvertTo-LooDate $offerDoc.issueDate)
    $offerDoc | Add-Member -NotePropertyName feeBasis -NotePropertyValue $basis -Force
  }
  foreach ($course in @($offerDoc.courses)) {
    if ($course.fees -and $course.initialPayment) { continue }
    if ($basis -eq 'negotiated') { throw "$($course.code): negotiated fees must be written out in offer.json (fees and initialPayment)." }
    $pf = Get-ProfileFees $prof $course.code $basis
    if (-not $pf) { throw "$($course.code): profile $($prof.id) has no $basis fees; write them into offer.json." }
    if (-not $course.fees) { $course | Add-Member -NotePropertyName fees -NotePropertyValue ([pscustomobject]@{ tuition = $pf.tuition; admin = $pf.admin; materials = @($pf.materials) }) -Force }
    if (-not $course.initialPayment) { $course | Add-Member -NotePropertyName initialPayment -NotePropertyValue $pf.initialPayment -Force }
  }
}

# True when a course's fees and initial payment are exactly the profile's figures for that basis.
function Test-FeesMatchProfile($prof, $course, [string]$basis) {
  $pf = Get-ProfileFees $prof $course.code $basis
  if (-not $pf) { return $false }
  $have = Get-CourseFees $course
  [decimal]$m = 0; foreach ($l in @($pf.materials)) { $m += [decimal]$l.amount }
  return ($have.tuition -eq [decimal]$pf.tuition -and $have.admin -eq [decimal]$pf.admin -and $have.materials -eq $m -and
    $have.initialTuition -eq [decimal]$pf.initialPayment.tuition -and $have.initialMaterials -eq [decimal]$pf.initialPayment.materials)
}

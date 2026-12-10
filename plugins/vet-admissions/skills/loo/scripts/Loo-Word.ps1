# Word helpers shared by Build-Loo.ps1 (international written agreement) and
# Build-DomesticLoo.ps1 (domestic short-course offer). Dot-source after
# Loo-Common.ps1. Everything here works on an open Word document and the
# $look colours read from the template by Get-LooLook.

$EMDASH = [string][char]0x2014

function Get-CellText($cellObj) { return ($cellObj.Range.Text -replace '[\r\a]+', ' ').Trim() }

function Find-Tables($docObj, [string]$prefix) {
  $found = @()
  foreach ($tb in $docObj.Tables) { if ((Get-CellText $tb.Range.Cells(1)) -like "$prefix*") { $found += $tb } }
  return $found
}
function Find-Table($docObj, [string]$prefix) {
  $hit = @(Find-Tables $docObj $prefix)
  if ($hit.Count -eq 0) { throw "Template table starting '$prefix' not found." }
  return $hit[0]
}
function Set-CellValue($cellObj, [string]$value) {
  $cr = $cellObj.Range; $cr.MoveEnd(1, -1) | Out-Null; $cr.Text = $value
}
# Sets column 2 of the row whose column 1 starts with $label.
function Set-RowValue($tb, [string]$label, [string]$value) {
  for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) {
    $rowObj = $tb.Rows($ri)
    if ($rowObj.Cells.Count -ge 2 -and (Get-CellText $rowObj.Cells(1)) -like "$label*") { Set-CellValue $rowObj.Cells(2) $value; return }
  }
  throw "Row '$label' not found in table '$(Get-CellText $tb.Range.Cells(1))'."
}
# Reads column 2 of the row whose column 1 starts with $label ($null if none).
function Get-RowValueText($tb, [string]$label) {
  for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) { $rowObj = $tb.Rows($ri); if ($rowObj.Cells.Count -ge 2 -and (Get-CellText $rowObj.Cells(1)) -like "$label*") { return (Get-CellText $rowObj.Cells(2)) } }
  return $null
}
function Remove-RowLike($tb, [string]$label) {
  for ($ri = $tb.Rows.Count; $ri -ge 1; $ri--) {
    if ((Get-CellText $tb.Rows($ri).Cells(1)) -like "$label*") { $tb.Rows($ri).Delete(); return $true }
  }
  return $false
}
function Edit-ReplaceAll($docObj, [string]$findText, [string]$replText) {
  $fr = $docObj.Content.Find
  $fr.ClearFormatting(); $fr.Replacement.ClearFormatting()
  return $fr.Execute($findText, $true, $false, $false, $false, $false, $true, 1, $false, $replText, 2)
}
function Find-Paragraph($docObj, [string]$exact, [int]$occurrence = 1) {
  $seen = 0
  foreach ($pa in $docObj.Paragraphs) {
    if ($pa.Range.Text.Trim() -eq $exact) { $seen++; if ($seen -eq $occurrence) { return $pa } }
  }
  return $null
}

# Inserts paragraphs and tables in order at $cursor (collapsed, at the start of
# an empty paragraph). Returns the cursor after the last block.
#
# A table block draws like the template's own tables (STUDENT PERSONAL DETAILS):
# an optional navy title band across the table, an optional column-header row
# (navy bold on white, navy rule under it), body rows banded white / light blue,
# light blue rules, navy bold labels in column 1 when labelCol is set, and a
# total row in bold on light blue. Block keys: kind = 'table', title, header,
# rows, right (0-based right-aligned columns), widths (percent), labelCol,
# totalRow. A para block: kind = 'para', text, bold, note (small grey).
function Add-Blocks($docObj, $cursor, [object[]]$blocks, $look, [switch]$AfterTable) {
  $prevTable = [bool]$AfterTable
  foreach ($blk in $blocks) {
    if ($blk.kind -eq 'para') {
      $cursor.InsertBefore("$($blk.text)`r")
      $pr = $docObj.Range($cursor.Start, $cursor.End - 1)
      $pr.Font.Name = $look.font; $pr.Font.Bold = [int][bool]$blk.bold; $pr.Font.Italic = 0
      $pr.Font.Size = $(if ($blk.note) { 8.5 } else { $look.size })
      $pr.Font.Color = $(if ($blk.note) { $look.noteColor } elseif ($blk.bold) { $look.labelColor } else { $look.bodyColor })
      $pr.ParagraphFormat.SpaceBefore = $(if ($blk.note) { 3 } else { 6 }); $pr.ParagraphFormat.SpaceAfter = $(if ($blk.note) { 6 } else { 3 })
      $pr.ParagraphFormat.KeepWithNext = $(if ($blk.note) { 0 } else { -1 })   # an intro stays with the table it introduces
      $cursor = $docObj.Range($cursor.End, $cursor.End)
      $prevTable = $false
      continue
    }
    if ($prevTable) {   # two tables touching would merge into one
      $cursor.InsertBefore("`r")
      $gp = $docObj.Range($cursor.Start, $cursor.End); $gp.Font.Size = 6; $gp.ParagraphFormat.SpaceBefore = 0; $gp.ParagraphFormat.SpaceAfter = 0
      $cursor = $docObj.Range($cursor.End, $cursor.End)
    }
    $data = @()
    if ($blk.header) { $data += , @($blk.header) }
    foreach ($rw in @($blk.rows)) { $data += , @($rw) }
    $nCols = @($data[0]).Count
    $top = [int][bool]$blk.title
    $cursor.InsertBefore("`r")
    $at = $docObj.Range($cursor.Start, $cursor.Start)
    $tbl = $docObj.Tables.Add($at, $data.Count + $top, $nCols)
    # same width and left edge as the template's tables, so the right edges line up
    $tbl.Rows.LeftIndent = $look.leftIndent
    $wd = if ($blk.widths) { $blk.widths } else { @(1..$nCols | % { [Math]::Floor(100 / $nCols) }) }
    for ($ci = 0; $ci -lt $nCols; $ci++) { $tbl.Columns($ci + 1).Width = [single]($look.tableWidth * $wd[$ci] / 100) }   # Word wants a Single
    $tbl.TopPadding = 4; $tbl.BottomPadding = 4; $tbl.LeftPadding = 7; $tbl.RightPadding = 7   # the template's own cell padding
    $tbl.Rows.AllowBreakAcrossPages = 0
    $tbl.Range.Font.Name = $look.font; $tbl.Range.Font.Size = $look.size; $tbl.Range.Font.Bold = 0; $tbl.Range.Font.Color = $look.bodyColor
    $tbl.Range.ParagraphFormat.SpaceBefore = 0; $tbl.Range.ParagraphFormat.SpaceAfter = 0
    $tbl.Borders.Enable = 0
    foreach ($edge in -1, -2, -3, -4, -5, -6) { $bd = $tbl.Borders.Item($edge); $bd.LineStyle = 1; $bd.LineWidth = 4; $bd.Color = $look.ruleColor }
    for ($ri = 0; $ri -lt $data.Count; $ri++) {
      $cells = @($data[$ri]); $rowNo = $ri + 1 + $top
      $isHead = $blk.header -and $ri -eq 0
      $isTotal = $blk.totalRow -and $ri -eq $data.Count - 1
      $bodyIdx = $ri - [int][bool]$blk.header
      $shade = if ($blk.highlight) { $look.noticeShade } elseif ($isHead) { 16777215 } elseif ($isTotal) { $look.bandShade } elseif ($bodyIdx % 2 -eq 1) { $look.bandShade } else { 16777215 }
      $tbl.Rows($rowNo).Shading.BackgroundPatternColor = $shade
      for ($ci = 0; $ci -lt $nCols; $ci++) {
        $cl = $tbl.Cell($rowNo, $ci + 1)
        $cl.Range.Text = [string]$cells[$ci]
        if ($blk.right -contains $ci) { $cl.Range.ParagraphFormat.Alignment = 2 }
        if ($isHead -or $isTotal -or ($blk.labelCol -and $ci -eq 0)) { $cl.Range.Font.Bold = 1; $cl.Range.Font.Color = $look.labelColor }
      }
      if ($blk.highlight -and -not $isHead) { $tbl.Rows($rowNo).Range.Font.Bold = 1; $tbl.Rows($rowNo).Range.Font.Size = $look.size + 0.5 }
      if ($isHead) { $hb = $tbl.Rows($rowNo).Borders.Item(-3); $hb.LineWidth = 8; $hb.Color = $(if ($blk.highlight) { $look.accentShade } else { $look.headShade }); $tbl.Rows($rowNo).HeadingFormat = -1 }
      if ($isTotal) { $tb = $tbl.Rows($rowNo).Borders.Item(-1); $tb.LineWidth = 8; $tb.Color = $look.headShade }
    }
    if ($top) {
      $tbl.Rows(1).Cells.Merge()
      $tc = $tbl.Cell(1, 1)
      $tc.Range.Text = $blk.title; $tc.Shading.BackgroundPatternColor = $look.headShade
      $tc.Range.Font.Color = $look.headColor; $tc.Range.Font.Bold = 1; $tc.Range.Font.Size = 10
      $tc.TopPadding = 5; $tc.BottomPadding = 5
      $tbl.Rows(1).HeadingFormat = -1
      foreach ($edge in -1, -2, -4) { $bd = $tbl.Rows(1).Borders.Item($edge); $bd.Color = $look.headShade }
    }
    if ($blk.highlight) {   # orange title band and a heavier orange frame, like the template's WRITTEN AGREEMENT band
      if ($top) { $tbl.Cell(1, 1).Shading.BackgroundPatternColor = $look.accentShade }
      foreach ($edge in -1, -2, -3, -4) { $bd = $tbl.Borders.Item($edge); $bd.LineStyle = 1; $bd.LineWidth = 12; $bd.Color = $look.accentShade }
    }
    # a short table never splits over a page; a long one (payment plan) may, with its headings repeated
    if ($tbl.Rows.Count -le 16) {
      $tbl.Range.ParagraphFormat.KeepWithNext = -1
      $tbl.Rows($tbl.Rows.Count).Range.ParagraphFormat.KeepWithNext = 0
    }
    $cursor = $docObj.Range($tbl.Range.End, $tbl.Range.End)
    $prevTable = $true
  }
  return $cursor
}
# One spacing scale for every paragraph outside a table. The template used six
# different gaps for body text and spacer paragraphs of five heights; this sets
#   Heading 1  16 before / 6 after     Heading 2  10 before / 4 after (0 before when it follows a heading)
#   body        0 before / 4 after     list        0 before / 2 after
# and removes spacer paragraphs that only stack extra space (runs of blanks,
# blanks next to a heading). One 6 pt blank is kept wherever it separates two
# tables. Paragraphs holding a page break are never touched.
function Set-ConsistentSpacing($docObj) {
  $paraList = @($docObj.Paragraphs)
  $removed = 0
  for ($pi = $paraList.Count - 2; $pi -ge 0; $pi--) {
    $pa = $paraList[$pi]
    if ($pa.Range.Information(12)) { continue }
    $txt = $pa.Range.Text
    if ($txt.Contains([string][char]12) -or $txt.Contains([string][char]14)) { continue }
    $styleName = $pa.Style.NameLocal
    if (-not $txt.Trim()) {
      $prevP = $pa.Previous(); $nextP = $pa.Next()
      $prevIsBlank = $prevP -and -not $prevP.Range.Information(12) -and -not $prevP.Range.Text.Trim() -and -not $prevP.Range.Text.Contains([string][char]12)
      $nextIsHead = $nextP -and -not $nextP.Range.Information(12) -and $nextP.Style.NameLocal -match '^Heading [12]$'
      $prevIsHead = $prevP -and -not $prevP.Range.Information(12) -and $prevP.Style.NameLocal -match '^Heading [12]$'
      $nextIsText = $nextP -and -not $nextP.Range.Information(12) -and $nextP.Range.Text.Trim()
      if ($prevIsBlank -or $nextIsHead -or $prevIsHead -or $nextIsText) { $pa.Range.Delete() | Out-Null; $removed++; continue }
      $pa.Range.Font.Size = 6; $pa.SpaceBefore = 0; $pa.SpaceAfter = 0; $pa.LineSpacingRule = 0
      continue
    }
    switch -regex ($styleName) {
      '^Heading 1$' { $pa.SpaceBefore = 16; $pa.SpaceAfter = 6; $pa.KeepWithNext = -1 }
      '^Heading 2$' {
        $prevP = $pa.Previous()
        $pa.SpaceBefore = $(if ($prevP -and $prevP.Style.NameLocal -match '^Heading') { 0 } else { 10 }); $pa.SpaceAfter = 4; $pa.KeepWithNext = -1
      }
      '^List Paragraph$' { $pa.SpaceBefore = 0; $pa.SpaceAfter = 2 }
      default { $pa.SpaceBefore = 0; $pa.SpaceAfter = 4 }
    }
    # text that introduces a table (e.g. Payment Details above Payment Options) moves with it
    $nx = $pa.Next()
    if ($nx -and $nx.Range.Information(12)) { $pa.KeepWithNext = -1 }
  }
  return $removed
}

# The offer header (first cell of the Bush Tukka table) spaced itself with blank
# lines of 10, 11 and 11 pt and set every line in the same bold black, so it read
# as lopsided. Same words, same link, balanced: the institute name leads, the
# legal line and contact lines sit under it in one smaller size, then the
# tagline, then the letter title, with spacing instead of blank lines.
function Set-Letterhead($docObj, $look, $prof) {
  $hc = (Find-Table $docObj 'Bush Tukka Pty Ltd').Cell(1, 1)
  for ($pi = $hc.Range.Paragraphs.Count - 1; $pi -ge 1; $pi--) {
    $pa = $hc.Range.Paragraphs($pi)
    if (-not ($pa.Range.Text -replace '[\r\a]', '').Trim()) { $pa.Range.Delete() | Out-Null }
  }
  # institute name to the top
  $nameP = $null; foreach ($pa in $hc.Range.Paragraphs) { if (($pa.Range.Text -replace '[\r\a]', '').Trim() -eq $prof.tradingName) { $nameP = $pa } }
  if ($nameP -and $nameP.Range.Start -ne $hc.Range.Start) {
    $top = $docObj.Range($hc.Range.Start, $hc.Range.Start)
    $top.FormattedText = $nameP.Range.FormattedText   # brings its own paragraph mark
    $nameP.Range.Delete() | Out-Null
  }
  foreach ($pa in $hc.Range.Paragraphs) {
    $txt = ($pa.Range.Text -replace '[\r\a]', '').Trim()
    $pa.Alignment = 1; $pa.SpaceBefore = 0; $pa.LineSpacingRule = 0
    $rg = $pa.Range; $rg.Font.Name = $look.font; $rg.Font.Italic = 0
    switch -regex ($txt) {
      ('^' + [regex]::Escape($prof.tradingName) + '$') { $rg.Font.Size = 15; $rg.Font.Bold = 1; $rg.Font.Color = $look.labelColor; $pa.SpaceAfter = 4 }
      '^Bush Tukka' { $rg.Font.Size = 9; $rg.Font.Bold = 1; $rg.Font.Color = $look.labelColor; $pa.SpaceAfter = 2 }
      '^Level ' { $rg.Font.Size = 9; $rg.Font.Bold = 0; $rg.Font.Color = $look.bodyColor; $pa.SpaceAfter = 0 }
      '^08 ' { $rg.Font.Size = 9; $rg.Font.Bold = 0; $rg.Font.Color = $look.bodyColor; $pa.SpaceAfter = 6 }
      $prof.taglinePattern { $rg.Font.Size = 9; $rg.Font.Italic = 1; $rg.Font.Bold = 0; $rg.Font.Color = $look.accentText; $pa.SpaceAfter = 10 }
      '^(CONDITIONAL )?LETTER OF OFFER' { $rg.Font.Size = 12; $rg.Font.Bold = 1; $rg.Font.Color = $look.labelColor; $pa.SpaceAfter = 3 }
    }
  }
  # the two headings inside the header table were grey body text; give them the Heading 2 look (navy, bold, 10.5)
  $hdrTable = (Find-Table $docObj $prof.tradingName)
  foreach ($pa in $hdrTable.Range.Paragraphs) {
    $txt = ($pa.Range.Text -replace '[\r\a]', '').Trim()
    if ($txt -match '^(Written Agreement Between |Instructions to Student$)') {
      $pa.Range.Font.Size = 10.5; $pa.Range.Font.Bold = 1; $pa.Range.Font.Color = $docObj.Styles.Item('Heading 2').Font.Color
      $pa.SpaceBefore = 2; $pa.SpaceAfter = 2; $pa.KeepWithNext = -1
    }
  }
}

# A long template table that misses its page by a row or two (Part H, where the
# RPL row alone fell onto the next page) is tightened to fit: its cell padding
# drops from 4 pt to 2 pt. Only if that is not enough is a named row removed
# (none since 29 Oct 2026: the RPL fee row went when RPL became free).
# Failing that, the table, its heading and lead-in move to the next page together.
function Set-TableFit($docObj, [string]$prefix, [string]$dropRow) {
  $tb = Find-Table $docObj $prefix
  if ($tb.Rows(1).Range.Information(3) -eq $tb.Rows($tb.Rows.Count).Range.Information(3)) { return 'fits' }
  foreach ($cl in $tb.Range.Cells) { $cl.TopPadding = 2; $cl.BottomPadding = 2 }
  $docObj.Repaginate()
  if ($tb.Rows(1).Range.Information(3) -eq $tb.Rows($tb.Rows.Count).Range.Information(3)) { return 'tightened' }
  if ($dropRow -and (Remove-RowLike $tb $dropRow)) { $docObj.Repaginate(); return "row '$dropRow' removed" }
  # otherwise the heading, its lead-in and the table travel together to the next page
  $before = $docObj.Range([math]::Max(0, $tb.Range.Start - 1), [math]::Max(0, $tb.Range.Start - 1)).Paragraphs(1)
  for ($k = 0; $k -lt 3 -and $before; $k++) { $before.KeepWithNext = -1; $before = $before.Previous(1) }
  for ($ri = 1; $ri -lt $tb.Rows.Count; $ri++) { $tb.Rows($ri).Range.ParagraphFormat.KeepWithNext = -1 }
  $docObj.Repaginate()
  if ($tb.Rows(1).Range.Information(3) -eq $tb.Rows($tb.Rows.Count).Range.Information(3)) { return 'moved whole to the next page' }
  return 'still split'
}

# Column widths follow the words in them, so no label wraps beside a half-empty
# value column (user, 29 Oct 2026: "balance the tables"). Each column's text is
# measured in its own font: min = its longest word, max = its longest line
# unwrapped (column headings count only by their longest word, so they may
# wrap). The table keeps its width. A short column (max no more than 45% of the
# table: labels, codes, dates, amounts) gets its max and never wraps; the long
# columns share the rest by how much each would still wrap. Spare width goes
# mostly (75%) to the widest left-aligned column (titles, descriptions,
# values), never to number or date columns; an all-blank column (a signing
# box) takes it instead. Tables with one column, pictures,
# fields other than web links, nested tables or partly merged rows are left as the template drew them.
function Set-BalancedTables($docObj) {
  Add-Type -AssemblyName System.Drawing
  $bmp = New-Object Drawing.Bitmap 1, 1; $gfx = [Drawing.Graphics]::FromImage($bmp); $gfx.PageUnit = [Drawing.GraphicsUnit]::Point
  $fmt = [Drawing.StringFormat]::GenericTypographic
  $fonts = @{}
  $measure = {
    param([string]$s, [string]$name, [single]$size, [bool]$bold)
    if (-not $s) { return 0 }
    $key = "$name|$size|$bold"
    if (-not $fonts.ContainsKey($key)) { $fonts[$key] = New-Object Drawing.Font($name, $size, $(if ($bold) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }), [Drawing.GraphicsUnit]::Point) }
    return $gfx.MeasureString($s, $fonts[$key], 100000, $fmt).Width * 1.04 + 1
  }
  $done = 0; $skipped = 0
  try {
    foreach ($tb in @($docObj.Tables)) {
      # web links are plain text to measure; any other field (a QR code, a page number) keeps the template's widths
      if ($tb.Tables.Count -or $tb.Range.InlineShapes.Count -or @($tb.Range.Fields | ? { $_.Type -ne 88 }).Count) { $skipped++; continue }
      $rows = @(); $n = 0
      for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) { $rw = $tb.Rows($ri); $rows += , $rw; if ($rw.Cells.Count -gt $n) { $n = $rw.Cells.Count } }
      if ($n -lt 2 -or @($rows | ? { $_.Cells.Count -ne 1 -and $_.Cells.Count -ne $n }).Count) { $skipped++; continue }
      $grid = @($rows | ? { $_.Cells.Count -eq $n })
      [single]$tw = 0; for ($ci = 1; $ci -le $n; $ci++) { $tw += $grid[0].Cells($ci).Width }
      # padding is read per cell: the template sets 7 pt in the cells and only 0.5 pt on the table
      $pad = New-Object double[] $n
      foreach ($rw in $grid) { for ($ci = 0; $ci -lt $n; $ci++) { $cl = $rw.Cells($ci + 1); $pad[$ci] = [math]::Max($pad[$ci], $cl.LeftPadding + $cl.RightPadding) } }
      $min = New-Object double[] $n; $max = New-Object double[] $n; $hmax = New-Object double[] $n; $blank = New-Object bool[] $n; $left = New-Object bool[] $n; $gap = New-Object bool[] $n
      for ($ci = 0; $ci -lt $n; $ci++) { $blank[$ci] = $true }
      foreach ($rw in $grid) {
        for ($ci = 0; $ci -lt $n; $ci++) {
          $cl = $rw.Cells($ci + 1); $text = ($cl.Range.Text -replace '[\a]', '').TrimEnd("`r")
          if (-not $text.Trim()) { if ($rw -ne $grid[0]) { $gap[$ci] = $true }; continue }
          $f = $cl.Range.Font; $name = if ($f.Name) { $f.Name } else { 'Arial' }
          $size = if ($f.Size -gt 0 -and $f.Size -lt 100) { [single]$f.Size } else { [single]10 }
          $bold = $f.Bold -ne 0
          if ($rw -ne $grid[0]) { $blank[$ci] = $false; if ($cl.Range.ParagraphFormat.Alignment -in 0, 3) { $left[$ci] = $true } }
          # a column heading may wrap (only its longest word counts), so a long heading cannot widen a money column
          $isHead = $n -ge 3 -and $rw -eq $grid[0] -and $grid.Count -gt 1
          foreach ($line in ($text -split "[\r\v]")) {
            $lw = (& $measure $line.Trim() $name $size $bold) + $pad[$ci]
            if ($isHead) { $hmax[$ci] = [math]::Max($hmax[$ci], $lw) } else { $max[$ci] = [math]::Max($max[$ci], $lw) }
            # Word can break after a hyphen or slash too
            foreach ($word in ($line -split '[\s ]+|(?<=[-/])')) { $min[$ci] = [math]::Max($min[$ci], (& $measure $word $name $size $bold) + $pad[$ci]) }
          }
        }
      }
      # a header-only column (all its data cells blank) is a box to write in
      for ($ci = 0; $ci -lt $n; $ci++) {
        if ($max[$ci] -lt $min[$ci]) { $max[$ci] = $min[$ci] }
        if ($blank[$ci]) { $min[$ci] = [math]::Max($min[$ci], 60); $max[$ci] = $min[$ci] }
      }
      $all = @(0..($n - 1))
      # a short column (a label, code, date or amount: no wider than 45% of the table unwrapped) never wraps;
      # the long ones share what is left
      $short = @($all | ? { -not $blank[$_] -and $max[$_] -le 0.45 * $tw }); $long = @($all | ? { $_ -notin $short })
      $sumOf = { param($arr, $ix) $t = 0.0; foreach ($i in $ix) { $t += $arr[$i] }; $t }
      $cw = New-Object double[] $n
      $rest = $tw - (& $sumOf $max $short)
      if ($rest -lt (& $sumOf $min $long)) {
        # not even that fits: every column its longest word, the rest shared by how much each still wraps
        $sumMin = & $sumOf $min $all; $give = 0.0; foreach ($ci in $all) { $give += $max[$ci] - $min[$ci] }
        foreach ($ci in $all) { $cw[$ci] = if ($sumMin -ge $tw -or $give -le 0) { $min[$ci] * $tw / $sumMin } else { $min[$ci] + ($tw - $sumMin) * ($max[$ci] - $min[$ci]) / $give } }
      } else {
        foreach ($ci in $short) { $cw[$ci] = $max[$ci] }
        $longMax = & $sumOf $max $long
        if ($long.Count -and $longMax -gt $rest) {
          $longMin = & $sumOf $min $long; $give = $longMax - $longMin
          foreach ($ci in $long) { $cw[$ci] = $min[$ci] + ($rest - $longMin) * ($max[$ci] - $min[$ci]) / $give }
        } else {
          foreach ($ci in $long) { $cw[$ci] = $max[$ci] }
          $spare = $rest - $longMax
          # spare width first lets a wrapped column heading sit on one line, the cheapest first
          foreach ($ci in ($all | sort { $hmax[$_] - $cw[$_] })) { $need = $hmax[$ci] - $cw[$ci]; if ($need -gt 0 -and $need -le $spare) { $cw[$ci] += $need; $spare -= $need } }
          # then to a writing box, else mostly to the widest left-aligned column, never to numbers or dates alone
          $fill = @($all | ? { $blank[$_] })
          # else a column with some empty cells (a signature or date box beside filled rows) is still a box to write in
          if (-not $fill.Count) { $fill = @($all | ? { $gap[$_] -and -not $blank[$_] }) }
          if ($fill.Count) { foreach ($ci in $fill) { $cw[$ci] += $spare / $fill.Count } }
          else {
            $pool = @($all | ? { $left[$_] }); if (-not $pool.Count) { $pool = $all }
            $target = $pool | sort { $max[$_] } -Descending | select -First 1
            $sumMax = & $sumOf $max $all
            foreach ($ci in $all) { $cw[$ci] += $spare * 0.25 * $max[$ci] / $sumMax + $(if ($ci -eq $target) { $spare * 0.75 } else { 0 }) }
          }
        }
      }
      # a heading that still wraps may borrow from a long column that wraps anyway
      foreach ($ci in ($all | sort { $hmax[$_] - $cw[$_] })) {
        $need = $hmax[$ci] - $cw[$ci]; if ($need -le 0) { continue }
        $donor = @($long | ? { $_ -ne $ci -and $cw[$_] -lt $max[$_] - 1 -and $cw[$_] - $need -ge $min[$_] }) | sort { $cw[$_] } -Descending | select -First 1
        if ($null -ne $donor) { $cw[$donor] -= $need; $cw[$ci] += $need }
      }
      $tb.AllowAutoFit = $false
      foreach ($rw in $rows) {
        # the title band ends on the same edge as the grid rows, or Word adds a sliver column
        if ($rw.Cells.Count -eq 1) { $rw.Cells(1).Width = [single][math]::Round($tw); continue }
        # whole points, the last column taking the remainder, so every row ends on the same line
        $used = 0
        for ($ci = 0; $ci -lt $n; $ci++) {
          $wd = if ($ci -lt $n - 1) { [math]::Round($cw[$ci]) } else { [math]::Round($tw) - $used }
          $rw.Cells($ci + 1).Width = [single]$wd; $used += $wd
        }
      }
      $done++
    }
  } finally { foreach ($fo in $fonts.Values) { $fo.Dispose() }; $gfx.Dispose(); $bmp.Dispose() }
  return "$done balanced, $skipped left as drawn"
}

# Every place the student or ACI signs or dates gets the template's own
# "Important" highlight: the pale orange fill with an orange rule round the
# empty box, and room to write in it. Covers the OSHC consent, the Offer
# Acknowledgement, Part K and Part L, including the table nested in the OSHC box.
function Set-SignBoxes($docObj, $look) {
  $boxCount = 0
  $allTables = New-Object System.Collections.Generic.List[object]
  foreach ($tb in $docObj.Tables) { $allTables.Add($tb); foreach ($inner in $tb.Tables) { $allTables.Add($inner) } }
  foreach ($tb in $allTables) {
    for ($ri = 1; $ri -le $tb.Rows.Count; $ri++) {
      $rowObj = $tb.Rows($ri)
      if ($rowObj.Cells.Count -ne 2) { continue }
      $label = Get-CellText $rowObj.Cells(1)
      if ($label -notmatch '^(Student Signature|Parent or Guardian Signature|Signature$|Date$|Date Signed$)') { continue }
      if (Get-CellText $rowObj.Cells(2)) { continue }
      $box = $rowObj.Cells(2)
      $box.Shading.BackgroundPatternColor = $look.noticeShade
      foreach ($edge in -1, -2, -3, -4) { $bd = $box.Borders.Item($edge); $bd.LineStyle = 1; $bd.LineWidth = 12; $bd.Color = $look.accentShade }
      $rowObj.Cells(1).Range.Font.Color = $look.accentText
      # no extra height: the template's own cell padding already leaves room to sign, and more pushes Part L over a page
      $boxCount++
    }
  }
  return $boxCount
}

# Page 1 cover, drawn only with what the template itself uses: Arial at the
# template's sizes (10 body, 10.5-14 headings), the template navy for the
# banner and title bands, and the same table look as every other table. The
# banner carries the letter title, course, student and issue date beside the
# course photo; under it come YOUR OFFER AT A GLANCE and a VIEW YOUR COURSE
# ONLINE table with a QR code to the course page (Word's own DISPLAYBARCODE
# field, no image service). The offer header then starts page 2.
function Add-Cover($docObj, $wordApp, $facts, [object[]]$courses, $look, $glanceBlock, [string]$headerPrefix = 'Bush Tukka Pty Ltd') {
  $WHITE = $look.headColor   # band text colour read from the template: white on navy, dark on light orange
  $hdrT = Find-Table $docObj $headerPrefix   # the offer header table that will open page 2
  $hdrT.Rows(1).Select(); $wordApp.Selection.SplitTable()   # puts an empty paragraph above the first table
  $cur = $docObj.Range(0, 0)
  $cur.Paragraphs(1).Style = $docObj.Styles.Item(-1)
  $fullW = $look.tableWidth

  # writes one paragraph at the end of a cell; the end-of-cell mark is kept out of every range
  function Add-CellLine($cellObj, [string]$text, [double]$size, [int]$colour, [bool]$bold, [double]$after, [switch]$First) {
    if (-not $First) { $cr = $cellObj.Range; $cr.MoveEnd(1, -1) | Out-Null; $cr.InsertParagraphAfter() }
    $pr = $cellObj.Range.Paragraphs($cellObj.Range.Paragraphs.Count).Range
    $pr.MoveEnd(1, -1) | Out-Null
    $pr.Text = $text
    $pr = $cellObj.Range.Paragraphs($cellObj.Range.Paragraphs.Count).Range
    $pr.Font.Size = $size; $pr.Font.Color = $colour; $pr.Font.Bold = [int]$bold; $pr.Font.Name = $look.font
    $pr.ParagraphFormat.SpaceAfter = $after; $pr.ParagraphFormat.SpaceBefore = 0
  }

  # ---- banner: template navy, template fonts
  $photo = $facts.photo
  $cur.InsertBefore("`r")
  $ban = $docObj.Tables.Add($docObj.Range($cur.Start, $cur.Start), 1, $(if ($photo) { 2 } else { 1 }))
  $ban.Borders.Enable = 0; $ban.Rows.LeftIndent = $look.leftIndent; $ban.Rows.AllowBreakAcrossPages = 0
  $ban.Range.ParagraphFormat.SpaceBefore = 0; $ban.Range.ParagraphFormat.SpaceAfter = 0
  $ban.Shading.BackgroundPatternColor = $look.headShade
  $ban.TopPadding = 12; $ban.BottomPadding = 12; $ban.LeftPadding = 12; $ban.RightPadding = 12
  if ($photo) { $ban.Columns(1).Width = [single]($fullW * 0.6); $ban.Columns(2).Width = [single]($fullW * 0.4) } else { $ban.Columns(1).Width = [single]$fullW }
  $lc = $ban.Cell(1, 1); $lc.VerticalAlignment = 1
  Add-CellLine $lc $(if ($facts.bannerTitle) { $facts.bannerTitle } else { 'CONDITIONAL LETTER OF OFFER FOR ENROLMENT AND WRITTEN AGREEMENT' }) 10 $WHITE $true 10 -First
  # three or more courses in a package: smaller titles and QR codes, so the cover still fits one page
  $many = $courses.Count -ge 3
  foreach ($co in $courses) { Add-CellLine $lc "$($co.code) $($co.title)" $(if ($many) { 11.5 } else { 14 }) $WHITE $true 2 }
  # the course line under the title: CRICOS and weeks for an international offer, or what the caller gives (domestic: no CRICOS)
  $courseLine = if ($facts.courseLine) { $facts.courseLine } else { ($courses | % { "CRICOS $($_.cricos)  |  $($_.durationWeeks) weeks" }) -join "`v" }
  Add-CellLine $lc $courseLine 10 $WHITE $false 12
  Add-CellLine $lc "Prepared for: $($facts.student)" 10.5 $WHITE $true 2
  Add-CellLine $lc ("Date of issue: {0}  |  Reference: {1}" -f $facts.issued, $facts.reference) 10 $WHITE $false 0
  if ($photo) {
    $rc = $ban.Cell(1, 2); $rc.VerticalAlignment = 1
    $pic = $docObj.InlineShapes.AddPicture($photo, $false, $true, $rc.Range)
    $ratio = $pic.Height / $pic.Width
    if (-not ($ratio -gt 0 -and $ratio -lt 10)) { $ratio = 0.75 }   # a freshly inserted picture can report no size; the cached photos are 4:3
    [single]$picW = $fullW * 0.4 - 24; $pic.LockAspectRatio = 0; $pic.Width = $picW; $pic.Height = [single]($picW * $ratio)
    $pic.AlternativeText = "Course photo: $($courses[0].title)"
    $rc.Range.ParagraphFormat.Alignment = 1
  }
  $cur = $docObj.Range($ban.Range.End, $ban.Range.End)

  # ---- the summary table, in the same look as every other table
  $cur = Add-Blocks $docObj $cur @($glanceBlock) $look -AfterTable

  # ---- QR code(s) to the course page, as a normal titled table
  $cur.InsertBefore("`r"); $gp = $docObj.Range($cur.Start, $cur.End); $gp.Font.Size = 6; $cur = $docObj.Range($cur.End, $cur.End)
  $cur.InsertBefore("`r")
  $qr = $docObj.Tables.Add($docObj.Range($cur.Start, $cur.Start), 2, 2)
  $qr.Rows.LeftIndent = $look.leftIndent; $qr.Rows.AllowBreakAcrossPages = 0
  $qr.Range.Font.Name = $look.font; $qr.Range.Font.Size = $look.size; $qr.Range.Font.Color = $look.bodyColor
  $qr.Range.ParagraphFormat.SpaceBefore = 0; $qr.Range.ParagraphFormat.SpaceAfter = 0
  $qr.TopPadding = 4; $qr.BottomPadding = 4; $qr.LeftPadding = 7; $qr.RightPadding = 7
  $multiCover = $courses.Count -gt 1
  [single]$qrW = $(if ($many) { 64 * $courses.Count + 14 } elseif ($multiCover) { 88 * $courses.Count + 14 } else { 84 })   # room for the codes side by side
  $qr.Columns(1).Width = $qrW; $qr.Columns(2).Width = [single]($fullW - $qrW)
  $qr.Borders.Enable = 0
  foreach ($edge in -1, -2, -3, -4, -5) { $bd = $qr.Borders.Item($edge); $bd.LineStyle = 1; $bd.LineWidth = 4; $bd.Color = $look.ruleColor }
  $qr.Rows(1).Cells.Merge()
  $tc = $qr.Cell(1, 1)
  $tc.Range.Text = $(if ($multiCover) { 'VIEW YOUR COURSES ONLINE  |  CONTACT US' } else { 'VIEW YOUR COURSE ONLINE' }); $tc.Shading.BackgroundPatternColor = $look.headShade
  $tc.Range.Font.Color = $look.headColor; $tc.Range.Font.Bold = 1; $tc.Range.Font.Size = 10; $tc.TopPadding = 5; $tc.BottomPadding = 5
  $qr.Rows(1).Range.ParagraphFormat.KeepWithNext = -1
  $qc = $qr.Cell(2, 1); $qc.VerticalAlignment = 1; $qc.Range.ParagraphFormat.Alignment = 1
  for ($qi = $courses.Count - 1; $qi -ge 0; $qi--) {   # each field goes in at the start of the cell, so add them last to first
    $at = $qc.Range; $at.Collapse(1)
    # DISPLAYBARCODE reads colours as 0xBBGGRR, the same order as Word's colour numbers; the dark label colour, so a light theme still scans
    [void]$docObj.Fields.Add($at, -1, ('DISPLAYBARCODE "{0}" QR \q 3 \s {2} \f 0x{1:X6}' -f $courses[$qi].url, [int]$look.labelColor, $(if ($many) { 28 } elseif ($multiCover) { 40 } else { 48 })), $false)
    if ($qi -gt 0) { $at = $qc.Range; $at.Collapse(1); $at.InsertBefore(' ') }
  }
  $txc = $qr.Cell(2, 2); $txc.VerticalAlignment = 1
  Add-CellLine $txc $(if ($many) { 'Scan a code for course details, timetable and units:' } else { 'Scan the QR code to see your course details, timetable and units of competency:' }) $look.size $look.bodyColor $false 3 -First
  # three or more courses: the long course URLs wrap to two lines each and push the box onto page 2
  # (ACI0018, 27 Nov 2026), so print the courses page once; each QR code still opens its own course page
  $urlText = if ($many) { 'Codes left to right: ' + (($courses | % { $_.code }) -join ', ') + "`v" + (($courses[0].url -replace '^https?://', '') -replace '/course/.*$', '/courses/') } else { ($courses | % { $_.url -replace '^https?://', '' }) -join "`v" }
  Add-CellLine $txc $urlText $look.size $look.labelColor $true $(if ($multiCover) { 6 } else { 0 })
  if ($multiCover) {   # a package's longer summary leaves no room for a separate contact table: same details, same box
    foreach ($cr in $facts.contacts) { Add-CellLine $txc ("{0}: {1}" -f $cr[0], $cr[1]) ($look.size - 1) $look.bodyColor $false 1 }
  }

  $cur = $docObj.Range($qr.Range.End, $qr.Range.End)

  # ---- college contact details close the cover; every value is read from the template itself
  if (-not $multiCover) { $cur = Add-Blocks $docObj $cur @(@{ kind = 'table'; title = ("CONTACT " + $facts.tradingName.ToUpper()); labelCol = $true; rows = $facts.contacts; widths = @(32, 68) }) $look -AfterTable }

  # ---- the offer header starts page 2 (page-break-before is ignored inside a table, so a real break)
  $pbr = $cur.Paragraphs(1).Range; $pbr.Font.Size = 6
  $pbr.Collapse(1); $pbr.InsertBreak(7)
  # the insertions leave empty paragraphs between the break and the offer header; they would open page 2 with a gap
  $hdrStart = (Find-Table $docObj $headerPrefix).Range.Start
  $probe = $docObj.Range($hdrStart, $hdrStart).Paragraphs(1).Previous()
  while ($probe -and -not $probe.Range.Information(12) -and -not $probe.Range.Text.Contains([string][char]12) -and -not ($probe.Range.Text -replace '[\r\a]', '').Trim()) {
    $up = $probe.Previous(); $probe.Range.Delete() | Out-Null; $probe = $up
  }
}

# The template's hard page breaks were placed for its own page fit; once the
# offer content changes length, six of them leave half-empty pages. Keep the
# breaks that open a major part, drop the rest, and stop tables from leaving
# a title band alone at the foot of a page or splitting a row.
function Set-PageFlow($docObj) {
  $dropBefore = '^(WHY WE COLLECT|WHAT HAPPENS IF|Course Description|A5 |C2 |J5 )'
  $dropped = 0
  foreach ($pa in @($docObj.Paragraphs)) {
    $txt = $pa.Range.Text
    if (-not $txt.Contains([string][char]12) -or $txt.Replace([string][char]12, '').Trim()) { continue }
    $nx = $pa.Next()
    if ($nx -and ($nx.Range.Text -replace '[\r\a\f]', ' ').Trim() -match $dropBefore) {
      $at = $txt.IndexOf([string][char]12)
      $docObj.Range($pa.Range.Start + $at, $pa.Range.Start + $at + 1).Delete() | Out-Null
      $dropped++
    } elseif ($nx -and -not $nx.Range.Information(12)) {
      # a kept break becomes "page break before" on the heading it opens: a hard break that
      # falls just after a full page (a long unit list) prints a blank page, this cannot
      $nx.PageBreakBefore = -1
      $at = $txt.IndexOf([string][char]12)
      $docObj.Range($pa.Range.Start + $at, $pa.Range.Start + $at + 1).Delete() | Out-Null
    }
  }
  foreach ($tb in @($docObj.Tables)) {
    $tb.Rows.AllowBreakAcrossPages = 0
    $tb.Rows(1).Range.ParagraphFormat.KeepWithNext = -1
    if ($tb.Rows.Count -ge 2 -and $tb.Rows(1).Cells.Count -eq 1) { $tb.Rows(2).Range.ParagraphFormat.KeepWithNext = -1 }   # title band + its first row
    if ($tb.Rows.Count -le 8) { $tb.Range.ParagraphFormat.KeepWithNext = -1; $tb.Rows($tb.Rows.Count).Range.ParagraphFormat.KeepWithNext = 0 }
  }
  return $dropped
}

# Turns the paragraph at $pos into an empty Normal paragraph cursor.
function New-Cursor($docObj, [int]$pos) {
  $cur = $docObj.Range($pos, $pos)
  $cur.InsertBefore("`r")
  $cur = $docObj.Range($cur.End, $cur.End)
  $cur.Paragraphs(1).Style = $docObj.Styles.Item(-1)
  return $cur
}

# The look of the template's own tables, copied onto every table the build adds:
# read from STUDENT PERSONAL DETAILS (or YOUR DETAILS in the domestic template),
# plus the highlight colours of the Important box and the WRITTEN AGREEMENT band.
function Get-LooLook($doc) {
  $srcT = @(Find-Tables $doc 'STUDENT PERSONAL DETAILS') + @(Find-Tables $doc 'YOUR DETAILS') | Select-Object -First 1
  if (-not $srcT) { throw 'No STUDENT PERSONAL DETAILS / YOUR DETAILS table to read the template look from.' }
  $look = @{
    font = $srcT.Cell(2, 1).Range.Font.Name; size = [double]$srcT.Cell(2, 1).Range.Font.Size
    headShade = $srcT.Cell(1, 1).Shading.BackgroundPatternColor; headColor = $srcT.Cell(1, 1).Range.Font.Color
    labelColor = $srcT.Cell(2, 1).Range.Font.Color; bandShade = $srcT.Cell(3, 1).Shading.BackgroundPatternColor
    ruleColor = $srcT.Borders.Item(-3).Color; bodyColor = 1710618; noteColor = 5855577
    tableWidth = $srcT.Cell(2, 1).Width + $srcT.Cell(2, 2).Width; leftIndent = $srcT.Rows.LeftIndent
  }
  $impT = @(Find-Tables $doc 'Payment Option') + @(Find-Tables $doc 'IMPORTANT') | Select-Object -First 1
  $look.noticeShade = $impT.Cell($impT.Rows.Count, 1).Shading.BackgroundPatternColor
  $look.accentText = $impT.Cell($impT.Rows.Count, 1).Range.Characters(1).Font.Color
  $waPara = $null; foreach ($pa in $doc.Paragraphs) { if ($pa.Range.Text.Trim() -like "WRITTEN AGREEMENT $EMDASH TERMS*") { $waPara = $pa; break } }
  $look.accentShade = if ($waPara) { $waPara.Shading.BackgroundPatternColor } else { 1735648 }
  foreach ($key in 'noticeShade', 'accentShade', 'accentText') { if ($look[$key] -lt 0 -or $look[$key] -eq 9999999) { throw "Template highlight colour '$key' unreadable ($($look[$key]))." } }
  if ($look.size -lt 8 -or $look.size -gt 12) { $look.size = 9.5 }
  foreach ($key in 'headShade', 'labelColor', 'bandShade', 'ruleColor') { if ($look[$key] -lt 0 -or $look[$key] -eq 9999999) { throw "Template table colour '$key' unreadable ($($look[$key]))." } }
  return $look
}

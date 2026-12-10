<#
.SYNOPSIS
  Derives a college's Letter of Offer template from the ACI Construction one,
  using the "derive" block of that college's profile (assets\profiles\<id>.json).

.DESCRIPTION
  Every trading name of Bush Tukka Pty Ltd shares one written agreement: the
  same entity, RTO, CRICOS, bank, policies and terms. Only the trading name,
  website, practical site, tagline, logo, footer properties and colours
  differ. This script makes exactly those changes and nothing else:
    1. text replacements in every story (body, headers, footers) and the
       hyperlink addresses behind them;
    2. the document properties that feed the footer field (RTOName,
       Construction_CompanyName, cmsDocLocation) and the document name;
    3. the header logo, at the construction logo's height;
    4. colours, by exact match only: font colours, cell shading, table and
       cell borders, paragraph shading and rules, header/footer rules, and the
       font colour and shading of the Heading 1 and Heading 2 styles. It never
       walks the whole Styles collection: touching the heading styles' list
       links there switched on the template's hidden outline numbering
       ("Section 1.01", "Article X.") on 28 Oct 2026.
  Ends by checking that no heading carries a list number and that no source
  trading name is left outside the course rows the build replaces.
  The new template keeps the construction document number (3922); give it its
  own controlled number in the DMS.
.PARAMETER College
  Profile id, e.g. aci-culinary.
#>
param([Parameter(Mandatory)][string]$College)
$ErrorActionPreference = 'Stop'
$assets = Join-Path $PSScriptRoot '..\assets'
$prof = [IO.File]::ReadAllText((Join-Path $assets "profiles\$College.json")) | ConvertFrom-Json
if (-not $prof.derive) { throw "Profile $College has no 'derive' block." }
$dv = $prof.derive
$src = (Resolve-Path (Join-Path $assets $dv.from)).Path
$dst = Join-Path (Resolve-Path $assets).Path $prof.template
$logo = (Resolve-Path (Join-Path $assets $dv.logo)).Path

function ConvertTo-WordColour([string]$hex) {   # '#RRGGBB' -> Word's BGR integer
  $h = $hex.TrimStart('#'); return [Convert]::ToInt32($h.Substring(0, 2), 16) + 256 * [Convert]::ToInt32($h.Substring(2, 2), 16) + 65536 * [Convert]::ToInt32($h.Substring(4, 2), 16)
}
$cmap = @{}; foreach ($pr in $dv.colours.PSObject.Properties) { $cmap[(ConvertTo-WordColour $pr.Name)] = ConvertTo-WordColour $pr.Value }
# text has its own map: a light band colour would be unreadable as text, so headings and labels can stay dark
$fmap = @{}; $fsrc = if ($dv.fontColours) { $dv.fontColours } else { $dv.colours }; foreach ($pr in $fsrc.PSObject.Properties) { $fmap[(ConvertTo-WordColour $pr.Name)] = ConvertTo-WordColour $pr.Value }
function Get-Mapped([int]$c) { if ($cmap.ContainsKey($c)) { return $cmap[$c] } return $null }

Copy-Item $src $dst -Force
$word = New-Object -ComObject Word.Application
$word.Visible = $false; $word.DisplayAlerts = 0
$tally = [ordered]@{ text = 0; links = 0; fonts = 0; cells = 0; borders = 0; paras = 0 }
try {
  $doc = $word.Documents.Open($dst, $false, $false)
  $doc.TrackRevisions = $false
  $bf = [System.Reflection.BindingFlags]

  # 1. text and links
  foreach ($pair in $dv.replace) {
    foreach ($story in $doc.StoryRanges) { $s = $story; while ($s) {
        $hits = ([regex]::Matches($s.Text, [regex]::Escape($pair[0]))).Count
        if ($hits) {
          $fd = $s.Find; $fd.ClearFormatting(); $fd.Replacement.ClearFormatting()
          [void]$fd.Execute($pair[0], $true, $false, $false, $false, $false, $true, 0, $false, $pair[1], 2); $tally.text += $hits
        }
        $s = $s.NextStoryRange } }
  }
  $fromHost = ([regex]::Match(($dv.replace | ? { $_[0] -like '*.sa.edu.au' } | select -First 1)[0], '^[a-z]+')).Value
  $toHost = ([regex]::Match(($dv.replace | ? { $_[0] -like '*.sa.edu.au' } | select -First 1)[1], '^[a-z]+')).Value
  foreach ($hl in $doc.Hyperlinks) { if ($fromHost -and $hl.Address -match $fromHost) { $hl.Address = $hl.Address -replace $fromHost, $toHost; $tally.links++ } }

  # 2. document properties behind the footer field
  foreach ($cp in $doc.CustomDocumentProperties) {
    $name = [System.__ComObject].InvokeMember('Name', $bf::GetProperty, $null, $cp, $null)
    $val = [string][System.__ComObject].InvokeMember('Value', $bf::GetProperty, $null, $cp, $null)
    $new = $val; foreach ($pair in $dv.replace) { $new = $new.Replace($pair[0], $pair[1]) }
    if ($name -eq 'cmsDocName') { $new = $dv.docName }
    if ($new -ne $val) { [void][System.__ComObject].InvokeMember('Value', $bf::SetProperty, $null, $cp, @($new)) }
  }

  # 3. header logo
  $hdr = $doc.Sections(1).Headers(1)
  $old = $hdr.Range.InlineShapes(1); $height = $old.Height; $at = $old.Range
  $old.Delete()
  $pic = $hdr.Range.InlineShapes.AddPicture($logo, $false, $true, $at)
  $ratio = $pic.Width / $pic.Height; $pic.Height = $height; $pic.Width = $height * $ratio
  $pic.AlternativeText = "$($prof.tradingName) logo"

  # 4. colours, exact matches only
  foreach ($oldC in @($fmap.Keys)) { foreach ($story in $doc.StoryRanges) { $s = $story; while ($s) {
        $fd = $s.Find; $fd.ClearFormatting(); $fd.Replacement.ClearFormatting(); $fd.Text = ''; $fd.Replacement.Text = ''; $fd.Format = $true
        $fd.Font.Color = $oldC; $fd.Replacement.Font.Color = $fmap[$oldC]
        if ($fd.Execute('', $false, $false, $false, $false, $false, $true, 0, $true, '', 2)) { $tally.fonts++ }
        $s = $s.NextStoryRange } } }
  foreach ($sn in 'Heading 1', 'Heading 2') {
    $st = $doc.Styles.Item($sn)
    if ($fmap.ContainsKey([int]$st.Font.Color)) { $st.Font.Color = $fmap[[int]$st.Font.Color] }
    $m = Get-Mapped ([int]$st.ParagraphFormat.Shading.BackgroundPatternColor); if ($null -ne $m) { $st.ParagraphFormat.Shading.BackgroundPatternColor = $m }
  }
  $tabs = New-Object System.Collections.Generic.List[object]
  foreach ($tb in $doc.Tables) { $tabs.Add($tb); foreach ($inner in $tb.Tables) { $tabs.Add($inner) } }
  foreach ($tb in $tabs) {
    foreach ($edge in -1, -2, -3, -4, -5, -6) { $bd = $tb.Borders.Item($edge); if ($bd.LineStyle -ne 0) { $m = Get-Mapped ([int]$bd.Color); if ($null -ne $m) { $bd.Color = $m; $tally.borders++ } } }
    foreach ($cl in $tb.Range.Cells) {
      $m = Get-Mapped ([int]$cl.Shading.BackgroundPatternColor); if ($null -ne $m) { $cl.Shading.BackgroundPatternColor = $m; $tally.cells++ }
      foreach ($edge in -1, -2, -3, -4) { $bd = $cl.Borders.Item($edge); if ($bd.LineStyle -ne 0) { $m = Get-Mapped ([int]$bd.Color); if ($null -ne $m) { $bd.Color = $m; $tally.borders++ } } }
    }
  }
  $allParas = New-Object System.Collections.Generic.List[object]
  foreach ($pa in $doc.Paragraphs) { $allParas.Add($pa) }
  foreach ($sec in $doc.Sections) { foreach ($hf in @($sec.Headers) + @($sec.Footers)) { foreach ($pa in $hf.Range.Paragraphs) { $allParas.Add($pa) } } }
  foreach ($pa in $allParas) {
    $m = Get-Mapped ([int]$pa.Shading.BackgroundPatternColor); if ($null -ne $m) { $pa.Shading.BackgroundPatternColor = $m; $tally.paras++ }
    foreach ($edge in -1, -3) { $bd = $pa.Borders.Item($edge); if ($bd.LineStyle -ne 0) { $m = Get-Mapped ([int]$bd.Color); if ($null -ne $m) { $bd.Color = $m; $tally.paras++ } } }
  }

  $doc.Fields.Update() | Out-Null
  foreach ($sec in $doc.Sections) { foreach ($ft in $sec.Footers) { $ft.Range.Fields.Update() | Out-Null } }

  # checks
  $numbered = 0; foreach ($pa in $doc.Paragraphs) { if ($pa.Range.ListFormat.ListString -match '^(Section|Article)') { $numbered++ } }
  $linked = @('Heading 1', 'Heading 2' | ? { $doc.Styles.Item($_).ListLevelNumber -gt 0 })
  $srcName = $dv.replace[1][0]
  $leftOver = 0; foreach ($story in $doc.StoryRanges) { $s = $story; while ($s) { $leftOver += ([regex]::Matches($s.Text, [regex]::Escape($srcName))).Count; $s = $s.NextStoryRange } }
  $footer = ($doc.Sections(1).Footers(1).Range.Text -replace '\s+', ' ').Trim()
  $doc.Save(); $doc.Close()
} finally { try { foreach ($od in @($word.Documents)) { $od.Saved = $true } } catch {}; try { $word.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($word) }

# 5. the same maps over the raw XML: catches what Word's object model does not
#    expose cleanly (table-level fills, inside borders, run colours in fields)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
function Get-HexMap($block) { $hm = @{}; foreach ($pr in $block.PSObject.Properties) { $hm[$pr.Name.TrimStart('#').ToUpper()] = $pr.Value.TrimStart('#').ToUpper() }; return $hm }
$fillMap = Get-HexMap $dv.colours
$textMap = Get-HexMap $(if ($dv.fontColours) { $dv.fontColours } else { $dv.colours })
$zip = [IO.Compression.ZipFile]::Open($dst, 'Update')
try {
  foreach ($entry in @($zip.Entries | ? { $_.FullName -match '^word/(document|styles|header\d*|footer\d*)\.xml$' })) {
    $rd = New-Object IO.StreamReader($entry.Open()); $xml = $rd.ReadToEnd(); $rd.Close()
    $before = $xml
    $xml = [regex]::Replace($xml, 'w:fill="([0-9A-Fa-f]{6})"', { param($m) $k = $m.Groups[1].Value.ToUpper(); if ($fillMap.ContainsKey($k)) { 'w:fill="' + $fillMap[$k] + '"' } else { $m.Value } })
    $xml = [regex]::Replace($xml, '(?<=<w:(?:top|left|bottom|right|insideH|insideV|between|start|end)\b[^>]*?)w:color="([0-9A-Fa-f]{6})"', { param($m) $k = $m.Groups[1].Value.ToUpper(); if ($fillMap.ContainsKey($k)) { 'w:color="' + $fillMap[$k] + '"' } else { $m.Value } })
    $xml = [regex]::Replace($xml, '<w:color w:val="([0-9A-Fa-f]{6})"', { param($m) $k = $m.Groups[1].Value.ToUpper(); if ($textMap.ContainsKey($k)) { '<w:color w:val="' + $textMap[$k] + '"' } else { $m.Value } })
    # a recoloured fill must not keep a theme link (w:themeFill="text2" ...): Word draws the theme colour over w:fill
    $targets = @($fillMap.Values)
    $xml = [regex]::Replace($xml, '<w:shd [^>]*/>', { param($m) $v = $m.Value; $fm = [regex]::Match($v, 'w:fill="([0-9A-Fa-f]{6})"'); if ($fm.Success -and $targets -contains $fm.Groups[1].Value.ToUpper()) { $v -replace '\s+w:themeFill(Tint|Shade)?="[^"]*"', '' } else { $v } })
    if ($xml -ne $before) {
      $name = $entry.FullName; $entry.Delete()
      $ne = $zip.CreateEntry($name); $wr = New-Object IO.StreamWriter($ne.Open(), (New-Object Text.UTF8Encoding $false)); $wr.Write($xml); $wr.Close()
      $tally["xml:$name"] = 1
    }
  }
} finally { $zip.Dispose() }
# nothing from the source palette may survive in fills, borders or text
$zip = [IO.Compression.ZipFile]::OpenRead($dst); $stray = @()
try { foreach ($entry in @($zip.Entries | ? { $_.FullName -match '^word/(document|styles|header\d*|footer\d*)\.xml$' })) {
    $rd = New-Object IO.StreamReader($entry.Open()); $xml = $rd.ReadToEnd(); $rd.Close()
    foreach ($k in $fillMap.Keys) { if ($xml -match ('w:fill="' + $k + '"')) { $stray += "$($entry.Name) fill $k" } }
    foreach ($k in $textMap.Keys) { if ($k -ne 'FFFFFF' -and $xml -match ('<w:color w:val="' + $k + '"')) { $stray += "$($entry.Name) text $k" } }
} } finally { $zip.Dispose() }
if ($stray) { throw "Source colours left: $($stray -join '; ')" }
$tally.GetEnumerator() | % { "  {0}: {1}" -f $_.Key, $_.Value }
"  footer: $footer"
if ($numbered -or $linked.Count) { throw "Heading numbering switched on ($numbered numbered headings; styles linked: $($linked -join ', '))." }
if ($leftOver) { throw "'$srcName' still appears $leftOver time(s)." }
"written: $dst"

<#
.SYNOPSIS
  Renders pages of a PDF to PNG with the Windows PDF API (no poppler on this
  machine), so the finished letter can be looked at with the Read tool.
.PARAMETER Pdf
  The PDF to render.
.PARAMETER OutDir
  Folder for p<N>.png files.
.PARAMETER Pages
  1-based page numbers; default all.
#>
param(
  [Parameter(Mandatory)][string]$Pdf,
  [Parameter(Mandatory)][string]$OutDir,
  [int[]]$Pages
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$extMethods = [System.WindowsRuntimeSystemExtensions].GetMethods() | ? { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$opTask = $extMethods | ? { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | select -First 1
$actTask = $extMethods | ? { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | select -First 1
function Wait-Op($op, [Type]$resultType) { $tk = $opTask.MakeGenericMethod($resultType).Invoke($null, @($op)); $tk.Wait(); return $tk.Result }

New-Item -ItemType Directory -Force $OutDir | Out-Null
$sf = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path $Pdf).Path)) ([Windows.Storage.StorageFile])
$pdfDoc = Wait-Op ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($sf)) ([Windows.Data.Pdf.PdfDocument])
if (-not $Pages) { $Pages = 1..$pdfDoc.PageCount }
foreach ($pn in $Pages) {
  if ($pn -lt 1 -or $pn -gt $pdfDoc.PageCount) { continue }
  $pg = $pdfDoc.GetPage($pn - 1)
  $ms = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
  $tk = $actTask.Invoke($null, @($pg.RenderToStreamAsync($ms))); $tk.Wait()
  $src = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($ms.GetInputStreamAt(0))
  $png = Join-Path $OutDir "p$pn.png"
  $fs = [IO.File]::Create($png); $src.CopyTo($fs); $fs.Close()
  $png
}

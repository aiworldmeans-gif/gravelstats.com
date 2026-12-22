# Converts the source images to responsive WebP files with keyword file names, using headless Chrome's WebP encoder.
# Usage: powershell -ExecutionPolicy Bypass -File tools\convert-images.ps1
$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$srcDir = Join-Path $root 'GravelMath Website Images'
$outDir = Join-Path $root 'src\assets\img'
$stage  = Join-Path $root 'public\_stage'
$chrome = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"
if (-not (Test-Path $chrome)) { $chrome = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" }
$port = 8091

New-Item -ItemType Directory -Force $outDir, $stage | Out-Null
$files = Get-ChildItem $srcDir -File | Sort-Object Name
$map = Import-Csv (Join-Path $PSScriptRoot 'image-map.csv')
$jobs = @()
foreach ($m in $map) {
  $f = $files[[int]$m.index]
  Copy-Item $f.FullName (Join-Path $stage "$($m.newname).jpg") -Force
  switch ($m.kind) {
    'wide'   { $jobs += "{n:'$($m.newname)',w:1344,q:0.7,t:'image/webp',ext:'webp'}"; $jobs += "{n:'$($m.newname)',w:768,q:0.72,t:'image/webp',ext:'768.webp'}"; $jobs += "{n:'$($m.newname)',w:160,h:160,q:0.75,t:'image/webp',ext:'thumb.webp'}" }
    'square' { $jobs += "{n:'$($m.newname)',w:800,q:0.72,t:'image/webp',ext:'webp'}"; $jobs += "{n:'$($m.newname)',w:400,q:0.74,t:'image/webp',ext:'400.webp'}"; $jobs += "{n:'$($m.newname)',w:160,h:160,q:0.75,t:'image/webp',ext:'thumb.webp'}" }
    'og'     { $jobs += "{n:'$($m.newname)',w:1200,h:630,q:0.86,t:'image/jpeg',ext:'jpg'}" }
  }
}
$page = @"
<!DOCTYPE html><html><body><div id="o"></div><script>
var jobs=[$($jobs -join ',')],o=document.getElementById('o');
function run(i){ if(i>=jobs.length){var d=document.createElement('p');d.id='done';o.appendChild(d);return;}
 var j=jobs[i],im=new Image(); im.onload=function(){
  var w=Math.min(j.w,im.naturalWidth),h=j.h||Math.round(w*im.naturalHeight/im.naturalWidth),c=document.createElement('canvas');c.width=w;c.height=h;
  var x=c.getContext('2d');x.imageSmoothingQuality='high';
  if(j.h){var s=Math.max(w/im.naturalWidth,h/im.naturalHeight),dw=im.naturalWidth*s,dh=im.naturalHeight*s;x.drawImage(im,(w-dw)/2,(h-dh)/2,dw,dh);}else x.drawImage(im,0,0,w,h);
  var t=document.createElement('textarea');t.setAttribute('data-f',j.n+'.'+j.ext);t.setAttribute('data-wh',w+'x'+h);t.textContent=c.toDataURL(j.t,j.q);o.appendChild(t);run(i+1);};
 im.onerror=function(){run(i+1)}; im.src='/_stage/'+j.n+'.jpg'; }
run(0);
</script></body></html>
"@
[IO.File]::WriteAllText((Join-Path $root 'public\_convert.html'), $page)

$server = Start-Process powershell -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $root 'serve.ps1'),'-Port',$port) -WindowStyle Hidden -PassThru
Start-Sleep 2
try {
  $prof = Join-Path $env:TEMP 'gm-chrome-convert'
  $dom = & $chrome --headless=new --disable-gpu --no-first-run "--user-data-dir=$prof" --virtual-time-budget=60000 --run-all-compositor-stages-before-draw --dump-dom "http://localhost:$port/_convert.html" | Out-String
  if ($dom -notmatch 'id="done"') { throw 'Conversion did not finish' }
  $n = 0
  foreach ($m in [regex]::Matches($dom, '<textarea data-f="([^"]+)" data-wh="([^"]+)">data:image/[a-z]+;base64,([^<]+)</textarea>')) {
    $bytes = [Convert]::FromBase64String($m.Groups[3].Value)
    [IO.File]::WriteAllBytes((Join-Path $outDir $m.Groups[1].Value), $bytes)
    "{0,-60} {1,10} {2,6} KB" -f $m.Groups[1].Value, $m.Groups[2].Value, [math]::Round($bytes.Length/1KB)
    $n++
  }
  "Wrote $n files to $outDir"
} finally {
  Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue
  Remove-Item (Join-Path $root 'public\_convert.html') -Force -ErrorAction SilentlyContinue
  Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}

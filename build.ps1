# ============================================================
#  GravelStats static site builder (Windows PowerShell 5.1+)
#  Usage:  powershell -ExecutionPolicy Bypass -File build.ps1
#  Output: .\public\  (upload this folder to your host)
# ============================================================
$ErrorActionPreference = 'Stop'

# ---------- SITE SETTINGS: change these before going live ----------
$SiteName    = 'GravelStats'
$SiteUrl     = 'https://gravelstats.com'     # your domain, no trailing slash
$ContactMail = 'hello@gravelstats.com'            # your public contact email
$Updated     = '2026-12-19'                   # ISO date for schema + sitemap
$UpdatedText = 'December 19, 2026'
$Published   = '2026-12-19'
# -------------------------------------------------------------------

$Root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Src     = Join-Path $Root 'src'
$Out     = Join-Path $Root 'public'
$Utf8    = New-Object System.Text.UTF8Encoding($false)
$AssetV  = (Get-Date).ToString('yyyyMMddHHmm')

function Enc([string]$s) { return [System.Net.WebUtility]::HtmlEncode($s) }
function Save([string]$path, [string]$text) {
  $dir = Split-Path -Parent $path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
  [IO.File]::WriteAllText($path, $text, $Utf8)
}
function PageUrl([string]$slug) { if ($slug -eq '') { return "$SiteUrl/" } return "$SiteUrl/$slug/" }
function PagePath([string]$slug) { if ($slug -eq '') { return '/' } return "/$slug/" }

# ---------- Load pages ----------
$pages = @()
foreach ($f in Get-ChildItem (Join-Path $Src 'content') -Filter *.html) {
  $raw = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
  $m = [regex]::Match($raw, '(?s)^\s*<!--META\s*(.*?)-->')
  if (-not $m.Success) { throw "No META block in $($f.Name)" }
  $meta = $m.Groups[1].Value | ConvertFrom-Json
  $meta | Add-Member -NotePropertyName body -NotePropertyValue $raw.Substring($m.Length) -Force
  $pages += $meta
}
$pages = $pages | Sort-Object { [double]$_.order }
$bySlug = @{}; foreach ($p in $pages) { $bySlug[$p.slug] = $p }

# ---------- Calculator widgets ----------
$Materials = @(
  @('average','Average gravel (mixed)',1.40), @('pea','Pea gravel',1.45), @('crushed','Crushed stone (#57)',1.60),
  @('river','River rock',1.40), @('dg','Decomposed granite',1.50), @('limestone','Crushed limestone',1.60),
  @('crusherrun','Crusher run / road base',1.62), @('bank','Bank run gravel',1.50), @('sand','Sand',1.35),
  @('riprap','Rip rap',1.55), @('topsoil','Topsoil (dry)',1.10), @('mulch','Mulch',0.30), @('custom','Custom density',$null))
$Bags = @(
  @('cuft:0.5','0.5 cu ft bag'), @('cuft:1','1 cu ft bag'), @('lb:50','50 lb bag'), @('lb:40','40 lb bag'),
  @('kg:25','25 kg bag'), @('lb:2000','1-ton bulk bag (super sack)'))

function Get-Params([string]$s) {
  $h = @{}
  foreach ($m in [regex]::Matches($s, '(\w+)="([^"]*)"|(\w+)=(\S+)')) {
    if ($m.Groups[1].Success) { $h[$m.Groups[1].Value] = $m.Groups[2].Value } else { $h[$m.Groups[3].Value] = $m.Groups[4].Value }
  }
  return $h
}
function Opt($h, $k, $def) { if ($h.ContainsKey($k)) { return $h[$k] } return $def }
function Material-Options([string]$sel) {
  $o = ''
  foreach ($mt in $Materials) {
    $s = ''; if ($mt[0] -eq $sel) { $s = ' selected' }
    $label = $mt[1]; if ($mt[2]) { $label += ' (' + (N2 $mt[2]) + ' t/yd³)' }
    $o += "<option value=`"$($mt[0])`"$s>$label</option>"
  }
  return $o
}
function Material-Density([string]$sel) {
  foreach ($mt in $Materials) { if ($mt[0] -eq $sel -and $mt[2]) { return (N2 $mt[2]) } }
  return '1.40'
}
function N2($v) { return ([double]$v).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture) }

function Calc-Gravel($h) {
  $title = Opt $h 'title' 'Gravel Calculator'
  $sub   = Opt $h 'sub' 'Enter your area and depth, then press Calculate.'
  $mat   = Opt $h 'material' 'average'
  $shape = Opt $h 'shape' 'rect'
  $bag   = Opt $h 'bag' 'cuft:0.5'
  $pu    = Opt $h 'priceunit' 'weight'
  $bagOpts = ''
  foreach ($b in $Bags) { $s=''; if ($b[0] -eq $bag) { $s=' selected' }; $bagOpts += "<option value=`"$($b[0])`"$s>$($b[1])</option>" }
  $sr = ''; $sc = ''; $st = ''
  switch ($shape) { 'circle' { $sc = ' checked' } 'triangle' { $st = ' checked' } default { $sr = ' checked' } }
  $puw = ''; $puv = ''; if ($pu -eq 'volume') { $puv = ' selected' } else { $puw = ' selected' }
  $t = @'
<form class="gcalc" data-calc="gravel" id="calculator" aria-label="{{TITLE}}" novalidate>
  <div class="gcalc-head"><h2>{{TITLE}}</h2><p>{{SUB}}</p></div>
  <div class="gcalc-body">
    <div class="gcalc-form">
      <div class="grid2">
        <div><div class="seg-title">Units</div>
          <div class="seg" role="radiogroup" aria-label="Units">
            <label><input type="radio" name="units" value="imperial" checked> ft / in</label>
            <label><input type="radio" name="units" value="metric"> m / cm</label>
          </div></div>
        <div><div class="seg-title">Shape</div>
          <div class="seg" role="radiogroup" aria-label="Area shape">
            <label><input type="radio" name="shape" value="rect"{{SR}}> Rect</label>
            <label><input type="radio" name="shape" value="circle"{{SC}}> Circle</label>
            <label><input type="radio" name="shape" value="triangle"{{ST}}> Triangle</label>
          </div></div>
      </div>
      <div class="grid3">
        <label class="fld"><span class="lb" data-o="lbl-len">Length</span><span class="inp"><input name="length" type="number" inputmode="decimal" min="0" step="any" value="{{L}}"><em data-o="u-len">ft</em></span></label>
        <label class="fld" data-f="width"><span class="lb" data-o="lbl-wid">Width</span><span class="inp"><input name="width" type="number" inputmode="decimal" min="0" step="any" value="{{W}}"><em data-o="u-wid">ft</em></span></label>
        <label class="fld"><span class="lb">Depth</span><span class="inp"><input name="depth" type="number" inputmode="decimal" min="0" step="any" value="{{D}}"><em data-o="u-dep">in</em></span></label>
      </div>
      <div class="grid2">
        <label class="fld"><span class="lb">Gravel type</span><select name="material">{{MATOPTS}}</select></label>
        <label class="fld"><span class="lb">Density</span><span class="inp"><input name="density" type="number" inputmode="decimal" min="0" step="0.01" value="{{DENS}}"><em>t/yd³</em></span></label>
      </div>
      <div class="grid3">
        <label class="fld"><span class="lb">Extra / waste</span><span class="inp"><input name="waste" type="number" inputmode="decimal" min="0" step="1" value="{{WASTE}}"><em>%</em></span></label>
        <label class="fld"><span class="lb">Bulk price</span><span class="inp"><em>$</em><input name="price" type="number" inputmode="decimal" min="0" step="any" value="{{PRICE}}"></span></label>
        <label class="fld"><span class="lb">Priced</span><select name="priceunit"><option value="weight"{{PUW}}>per ton</option><option value="volume"{{PUV}}>per cubic yard</option></select></label>
      </div>
      <div class="grid2">
        <label class="fld"><span class="lb">Bag size</span><select name="bag">{{BAGOPTS}}</select></label>
        <label class="fld"><span class="lb">Price per bag</span><span class="inp"><em>$</em><input name="bagprice" type="number" inputmode="decimal" min="0" step="any" value="{{BAGPRICE}}"></span></label>
      </div>
      <p class="gcalc-err" role="alert" hidden></p>
      <div class="btns"><button class="btn" type="submit">Calculate gravel</button><button class="btn ghost" type="button" data-reset>Reset</button></div>
    </div>
    {{TYPES}}
    <div class="gcalc-out" aria-live="polite" tabindex="-1" hidden>
      <div class="out-head"><strong>Your gravel estimate</strong><span class="stale-note">Inputs changed. Press <b>Calculate gravel</b> to update.</span></div>
      <div class="big">
        <div class="stat"><b data-o="vol">—</b><small data-o="vol-u">Cubic yards</small><i data-o="vol-sub"></i></div>
        <div class="stat"><b data-o="wt">—</b><small data-o="wt-u">Tons (US)</small><i data-o="wt-sub"></i></div>
        <div class="stat hl"><b data-o="cost">—</b><small>Bulk material cost</small><i data-o="pricenote"></i></div>
        <div class="stat"><b data-o="bags">—</b><small>Bags needed</small><i data-o="bags-sub"></i></div>
      </div>
      <ul class="rows">
        <li><span>Area</span><span data-o="area">—</span></li>
        <li><span>Volume with extra</span><span data-o="cuft">—</span></li>
        <li><span>Exact need</span><span data-o="exact">—</span></li>
        <li><span>Density used</span><span data-o="dens">—</span></li>
        <li><span>Coverage at this depth</span><span data-o="cover">—</span></li>
        <li><span>Truckloads</span><span data-o="trucks">—</span></li>
      </ul>
      <p class="fine">All totals include your extra % for waste and compaction. Densities are planning averages; your supplier's scale ticket is the final word. Delivery and tax are not included.</p>
    </div>
  </div>
</form>
'@
  return $t.Replace('{{TITLE}}', (Enc $title)).Replace('{{SUB}}', (Enc $sub)).
    Replace('{{SR}}',$sr).Replace('{{SC}}',$sc).Replace('{{ST}}',$st).
    Replace('{{L}}',(Opt $h 'length' '20')).Replace('{{W}}',(Opt $h 'width' '10')).Replace('{{D}}',(Opt $h 'depth' '4')).
    Replace('{{MATOPTS}}',(Material-Options $mat)).Replace('{{DENS}}',(Material-Density $mat)).
    Replace('{{WASTE}}',(Opt $h 'waste' '10')).Replace('{{PRICE}}',(Opt $h 'price' '45')).
    Replace('{{PUW}}',$puw).Replace('{{PUV}}',$puv).
    Replace('{{BAGOPTS}}',$bagOpts).Replace('{{BAGPRICE}}',(Opt $h 'bagprice' '5.50')).Replace('{{TYPES}}',(Types-Panel))
}

function Calc-Convert($h) {
  $title = Opt $h 'title' 'Yards to Tons Converter'
  $dir = Opt $h 'dir' 'yd2t'
  $mat = Opt $h 'material' 'average'
  $dirs = @(@('yd2t','Cubic yards → tons'),@('t2yd','Tons → cubic yards'),@('ft2t','Cubic feet → tons'),@('t2ft','Tons → cubic feet'),@('m2t','Cubic meters → tonnes'),@('t2m','Tonnes → cubic meters'))
  $dirOpts = ''
  foreach ($d in $dirs) { $s=''; if ($d[0] -eq $dir) { $s=' selected' }; $dirOpts += "<option value=`"$($d[0])`"$s>$($d[1])</option>" }
  $t = @'
<form class="gcalc" data-calc="convert" id="calculator" aria-label="{{TITLE}}" novalidate>
  <div class="gcalc-head"><h2>{{TITLE}}</h2><p>Convert gravel volume and weight both ways. Pick a material or type your own density.</p></div>
  <div class="gcalc-body">
    <div class="gcalc-form">
      <label class="fld"><span class="lb">Convert</span><select name="dir">{{DIROPTS}}</select></label>
      <label class="fld"><span class="lb">Amount</span><span class="inp"><input name="amount" type="number" inputmode="decimal" min="0" step="any" value="{{AMT}}"><em data-o="from-u">cubic yards</em></span></label>
      <div class="grid2">
        <label class="fld"><span class="lb">Material</span><select name="material">{{MATOPTS}}</select></label>
        <label class="fld"><span class="lb">Density</span><span class="inp"><input name="density" type="number" inputmode="decimal" min="0" step="0.01" value="{{DENS}}"><em>t/yd³</em></span></label>
      </div>
      <p class="gcalc-err" role="alert" hidden></p>
      <div class="btns"><button class="btn" type="submit">Convert</button><button class="btn ghost" type="button" data-reset>Reset</button></div>
    </div>
    {{TYPES}}
    <div class="gcalc-out" aria-live="polite" tabindex="-1" hidden>
      <div class="out-head"><strong>Result</strong><span class="stale-note">Inputs changed. Press <b>Convert</b> to update.</span></div>
      <div class="conv-result" data-o="res">—</div>
      <ul class="rows">
        <li><span>Math</span><span data-o="how">—</span></li>
        <li><span>Weight</span><span data-o="lbft">—</span></li>
        <li><span>Volume per ton</span><span data-o="yd-per-ton">—</span></li>
        <li><span>Metric density</span><span data-o="metric">—</span></li>
      </ul>
      <p class="fine">US short ton = 2,000 lb. Metric tonne = 1,000 kg (2,204.6 lb). Densities are loose, dry planning values.</p>
    </div>
  </div>
</form>
'@
  return $t.Replace('{{TITLE}}',(Enc $title)).Replace('{{DIROPTS}}',$dirOpts).Replace('{{AMT}}',(Opt $h 'amount' '1')).
    Replace('{{MATOPTS}}',(Material-Options $mat)).Replace('{{DENS}}',(Material-Density $mat)).Replace('{{TYPES}}',(Types-Panel))
}

# Right-hand panel inside every calculator: links to the other calculators (the current page is left out).
$CurrentSlug = $null
function Types-Panel {
  $items = ''
  foreach ($c in $calcPages) {
    if ($c.slug -eq $CurrentSlug) { continue }
    $thumb = ''
    if ($c.thumb) { $thumb = "<img src=`"/assets/img/$($c.thumb).thumb.webp`" width=`"48`" height=`"48`" alt=`"`" loading=`"lazy`" decoding=`"async`">" }
    $items += "<li><a class=`"ctype`" href=`"$(PagePath $c.slug)`">$thumb<span><strong>$(Enc $c.nav)</strong><small>$(Enc $c.blurb)</small></span></a></li>"
  }
  return "<nav class=`"gcalc-types`" aria-label=`"Gravel calculator types`"><div class=`"types-title`">Gravel calculator types</div><ul>$items</ul></nav>"
}

# ---------- Images ----------
# Square images have .400.webp + .webp (800px); wide images have .768.webp + .webp (1344px).
$SquareImgs = @('crushed-limestone-gravel','crushed-stone-57-gravel','drainage-gravel-washed-stone','decomposed-granite-gravel',
  'bank-run-gravel','l-shaped-gravel-area','pea-gravel','river-rock','crusher-run-road-base','gravel-cubic-meter-metric')
$ShortImgs = @('gravel-delivery-dump-truck','gravel-driveway-layers-cross-section','not-enough-gravel-mistake','crusher-run-compaction')
function Img-Tag([string]$name, [string]$alt, [string]$sizes, [bool]$eager) {
  $imgDir = Join-Path $Src 'assets\img'
  if (-not (Test-Path (Join-Path $imgDir "$name.webp"))) { Write-Warning "Missing image: $name.webp" }
  if ($SquareImgs -contains $name) { $w=800; $h=800; $set="/assets/img/$name.400.webp 400w, /assets/img/$name.webp 800w" }
  else { $w=1344; $h=756; if ($ShortImgs -contains $name) { $h=750 }; $set="/assets/img/$name.768.webp 768w, /assets/img/$name.webp 1344w" }
  $load = 'loading="lazy" decoding="async"'
  if ($eager) { $load = 'fetchpriority="high" decoding="async"' }
  return "<img src=`"/assets/img/$name.webp`" srcset=`"$set`" sizes=`"$sizes`" width=`"$w`" height=`"$h`" alt=`"$(Enc $alt)`" $load>"
}
function Render-Img($h) {
  $cls = Opt $h 'cls' ''
  $sizes = '(max-width: 820px) 100vw, 760px'
  if ($cls -eq 'side') { $sizes = '(max-width: 640px) 100vw, 340px' }
  if ($cls -eq 'side-sq') { $sizes = '(max-width: 640px) 60vw, 200px' }
  $img = Img-Tag (Opt $h 'src' '') (Opt $h 'alt' '') $sizes ($h.ContainsKey('eager'))
  $cap = Opt $h 'cap' ''
  $fc = ''; if ($cap) { $fc = "<figcaption>$(Enc $cap)</figcaption>" }
  return "<figure class=`"fig $cls`">$img$fc</figure>"
}
function Render-Card($h) {
  $img = Img-Tag (Opt $h 'src' '') (Opt $h 'alt' '') '(max-width: 520px) 50vw, 240px' $false
  $title = Enc (Opt $h 'title' ''); $desc = Opt $h 'desc' ''
  $d = ''; if ($desc) { $d = "<span>$(Enc $desc)</span>" }
  $href = Opt $h 'href' ''
  if ($href) { return "<a class=`"img-card`" href=`"$href`">$img<strong>$title</strong>$d</a>" }
  return "<div class=`"img-card`">$img<strong>$title</strong>$d</div>"
}

# ---------- Shared chrome ----------
$calcPages  = @($pages | Where-Object { $_.section -eq 'Calculators' })
$guidePages = @($pages | Where-Object { $_.section -eq 'Guides' })
$coPages    = @($pages | Where-Object { $_.section -eq 'Company' })

function Link-List($list, [string]$current) {
  $s = ''
  foreach ($p in $list) { if ($p.slug -ne $current) { $s += "<li><a href=`"$(PagePath $p.slug)`">$(Enc $p.nav)</a></li>" } }
  return $s
}
function Menu-Links($list) { $s=''; foreach ($p in $list) { $s += "<a href=`"$(PagePath $p.slug)`">$(Enc $p.nav)</a>" }; return $s }

$Header = @'
<a class="skip" href="#main">Skip to content</a>
<header class="site-header"><div class="wrap">
  <a class="logo" href="/" aria-label="{{SITE}} home">{{LOGOSVG}}<span>Gravel<b>Stats</b></span></a>
  <button class="menu-btn" aria-controls="nav" aria-expanded="false">Menu</button>
  <nav class="nav" id="nav" aria-label="Main">
    <div class="dd"><button aria-expanded="false">Calculators ▾</button><div class="dd-menu">{{CALCMENU}}</div></div>
    <div class="dd"><button aria-expanded="false">Guides ▾</button><div class="dd-menu">{{GUIDEMENU}}</div></div>
    <a href="/about/">About</a>
    <a class="cta" href="/#calculator">Calculate now</a>
  </nav>
</div></header>
'@
$LogoSvg = ([IO.File]::ReadAllText((Join-Path $Src 'assets\favicon.svg'))).Trim().Replace('<svg xmlns="http://www.w3.org/2000/svg" ','<svg aria-hidden="true" ')
$Header = $Header.Replace('{{LOGOSVG}}',$LogoSvg).Replace('{{SITE}}',$SiteName).Replace('{{CALCMENU}}',(Menu-Links $calcPages)).Replace('{{GUIDEMENU}}',(Menu-Links $guidePages))

$Footer = @'
<footer class="site-footer"><div class="wrap">
  <div class="fgrid">
    <div><h2>{{SITE}}</h2><p>Free gravel calculators and plain-English guides for US homeowners, landscapers and contractors. Estimate cubic yards, tons, bags and cost before you call a supplier.</p></div>
    <div><h2>Calculators</h2><ul>{{CALCS}}</ul></div>
    <div><h2>Guides</h2><ul>{{GUIDES}}</ul></div>
    <div><h2>Company</h2><ul>{{CO}}</ul></div>
  </div>
  <div class="legal">© {{YEAR}} {{SITE}}. Estimates are for planning only and are not a quote. Confirm quantities, density and prices with your local supplier.</div>
</div></footer>
'@
$Footer = $Footer.Replace('{{SITE}}',$SiteName).Replace('{{YEAR}}',(Get-Date).Year).
  Replace('{{CALCS}}',(Link-List $calcPages '~')).Replace('{{GUIDES}}',(Link-List $guidePages '~')).Replace('{{CO}}',(Link-List $coPages '~'))

$Layout = @'
<!DOCTYPE html>
<html lang="en-US">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{TITLE}}</title>
<meta name="description" content="{{DESC}}">
<meta name="robots" content="{{ROBOTS}}">
<link rel="canonical" href="{{URL}}">
<meta property="og:type" content="{{OGTYPE}}">
<meta property="og:site_name" content="{{SITE}}">
<meta property="og:title" content="{{TITLE}}">
<meta property="og:description" content="{{DESC}}">
<meta property="og:url" content="{{URL}}">
<meta property="og:locale" content="en_US">
<meta property="og:image" content="{{OGIMG}}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Gravel calculator: cubic yards, tons, bags and cost">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:image" content="{{OGIMG}}">
<meta name="twitter:title" content="{{TITLE}}">
<meta name="twitter:description" content="{{DESC}}">
<meta name="theme-color" content="#2f5a45">
<link rel="icon" href="/assets/favicon.svg" type="image/svg+xml">
<link rel="stylesheet" href="/assets/style.css?v={{V}}">
<script type="application/ld+json">{{JSONLD}}</script>
</head>
<body>
{{HEADER}}
<main id="main">
<div class="wrap">
  {{CRUMBS}}
  <div class="page-head"><h1>{{H1}}</h1>{{BYLINE}}</div>
  {{TOPCALC}}
  <div class="layout">
    <article class="content">
{{BODY}}
{{RELATED}}
{{AUTHOR}}
    </article>
    <aside class="side" aria-label="More tools">
      <div class="side-box"><h2>Gravel calculators</h2><ul>{{SIDECALCS}}</ul></div>
      <div class="side-box"><h2>Planning guides</h2><ul>{{SIDEGUIDES}}</ul></div>
    </aside>
  </div>
</div>
</main>
{{FOOTER}}
<script src="/assets/calc.js?v={{V}}" defer></script>
</body>
</html>
'@

function Strip([string]$s) {
  $s = $s -replace '<[^>]+>', ' '
  $s = [System.Net.WebUtility]::HtmlDecode($s)
  return ($s -replace '\s+', ' ').Trim()
}

# ---------- Render ----------
$sitemap = New-Object System.Text.StringBuilder
[void]$sitemap.AppendLine('<?xml version="1.0" encoding="UTF-8"?>')
[void]$sitemap.AppendLine('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">')

foreach ($p in $pages) {
  $is404 = $p.slug -eq '404'
  $url = PageUrl $p.slug
  $body = $p.body

  $CurrentSlug = $p.slug
  # Calculator pages: lift the first calculator out of the article and show it full width right under the H1.
  $topCalc = ''
  if ($p.type -eq 'calculator') {
    $cm = [regex]::Match($body, '\{\{CALC_(GRAVEL|CONVERT)([^}]*)\}\}')
    if ($cm.Success) {
      $prm = Get-Params $cm.Groups[2].Value
      if ($cm.Groups[1].Value -eq 'GRAVEL') { $topCalc = Calc-Gravel $prm } else { $topCalc = Calc-Convert $prm }
      $topCalc = "<div class=`"calc-top`">$topCalc</div>"
      $body = $body.Remove($cm.Index, $cm.Length)
    }
  }
  # calculators
  $body = [regex]::Replace($body, '\{\{CALC_GRAVEL([^}]*)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) Calc-Gravel (Get-Params $m.Groups[1].Value) })
  $body = [regex]::Replace($body, '\{\{CALC_CONVERT([^}]*)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) Calc-Convert (Get-Params $m.Groups[1].Value) })
  $body = [regex]::Replace($body, '\{\{IMG([^}]*)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) Render-Img (Get-Params $m.Groups[1].Value) })
  $body = [regex]::Replace($body, '\{\{CARD([^}]*)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) Render-Card (Get-Params $m.Groups[1].Value) })
  # site tokens
  $body = $body.Replace('{{SITE}}',$SiteName).Replace('{{EMAIL}}',$ContactMail).Replace('{{UPDATED}}',$UpdatedText).Replace('{{SITEURL}}',$SiteUrl)

  # internal link check
  foreach ($lm in [regex]::Matches($body, 'href="/([a-z0-9\-]*)/?(#[^"]*)?"')) {
    $target = $lm.Groups[1].Value
    if ($target -ne '' -and $target -ne 'assets' -and -not $bySlug.ContainsKey($target)) { Write-Warning "$($p.slug): broken internal link /$target/" }
  }

  # breadcrumbs
  $crumbItems = @(,@('Home', "$SiteUrl/"))
  if ($p.slug -ne '' -and -not $is404) {
    if ($p.section -eq 'Guides') { $crumbItems += ,@('Guides', $null) }
    $crumbItems += ,@($p.nav, $url)
  }
  $crumbs = ''
  if ($p.slug -ne '' -and -not $is404) {
    $li = ''
    for ($i=0; $i -lt $crumbItems.Count; $i++) {
      $c = $crumbItems[$i]
      if ($i -eq $crumbItems.Count-1) { $li += "<li aria-current=`"page`">$(Enc $c[0])</li>" }
      elseif ($c[1]) { $li += "<li><a href=`"$($c[1].Replace($SiteUrl,''))`">$(Enc $c[0])</a></li>" }
      else { $li += "<li>$(Enc $c[0])</li>" }
    }
    $crumbs = "<nav class=`"crumbs`" aria-label=`"Breadcrumb`"><ol>$li</ol></nav>"
  } else { $crumbs = '<div style="height:14px"></div>' }

  # JSON-LD
  $org = [ordered]@{ '@type'='Organization'; '@id'="$SiteUrl/#org"; name=$SiteName; url="$SiteUrl/"; logo="$SiteUrl/assets/favicon.svg" }
  $site = [ordered]@{ '@type'='WebSite'; '@id'="$SiteUrl/#website"; name=$SiteName; url="$SiteUrl/"; publisher=@{ '@id'="$SiteUrl/#org" }; inLanguage='en-US' }
  $graph = @($org, $site)
  $bcList = @(); $pos = 1
  foreach ($c in $crumbItems) { if ($c[1]) { $bcList += [ordered]@{ '@type'='ListItem'; position=$pos; name=$c[0]; item=$c[1] }; $pos++ } }
  $webpage = [ordered]@{ '@type'='WebPage'; '@id'="$url#webpage"; url=$url; name=$p.title; description=$p.description; isPartOf=@{ '@id'="$SiteUrl/#website" }; inLanguage='en-US'; dateModified=$Updated }
  if ($bcList.Count -gt 1) {
    $graph += [ordered]@{ '@type'='BreadcrumbList'; '@id'="$url#breadcrumb"; itemListElement=$bcList }
    $webpage['breadcrumb'] = @{ '@id'="$url#breadcrumb" }
  }
  $graph += $webpage
  if ($p.type -eq 'calculator') {
    $graph += [ordered]@{ '@type'='WebApplication'; name=$p.h1; url=$url; applicationCategory='UtilitiesApplication'; operatingSystem='Any'; browserRequirements='Requires JavaScript'; description=$p.description; offers=[ordered]@{ '@type'='Offer'; price='0'; priceCurrency='USD' }; publisher=@{ '@id'="$SiteUrl/#org" } }
  }
  if ($p.type -eq 'calculator' -or $p.type -eq 'guide') {
    $firstImg = [regex]::Match($p.body, '\{\{IMG[^}]*src=([\w\-]+)')
    $artImg = "$SiteUrl/assets/img/og-gravel-calculator.jpg"
    if ($firstImg.Success) { $artImg = "$SiteUrl/assets/img/$($firstImg.Groups[1].Value).webp" }
    $graph += [ordered]@{ '@type'='Article'; image=$artImg; headline=$p.h1; description=$p.description; mainEntityOfPage=@{ '@id'="$url#webpage" }; datePublished=$Published; dateModified=$Updated; author=@{ '@id'="$SiteUrl/#org" }; publisher=@{ '@id'="$SiteUrl/#org" }; inLanguage='en-US' }
  }
  $faqs = @()
  foreach ($fm in [regex]::Matches($body, '(?s)<details>\s*<summary>(.*?)</summary>(.*?)</details>')) {
    $faqs += [ordered]@{ '@type'='Question'; name=(Strip $fm.Groups[1].Value); acceptedAnswer=[ordered]@{ '@type'='Answer'; text=(Strip $fm.Groups[2].Value) } }
  }
  if ($faqs.Count -gt 0) { $graph += [ordered]@{ '@type'='FAQPage'; mainEntity=$faqs } }
  $jsonld = ([ordered]@{ '@context'='https://schema.org'; '@graph'=$graph } | ConvertTo-Json -Depth 12 -Compress)

  # related cards
  $related = ''
  if ($p.related -and $p.related.Count -gt 0) {
    $cards = ''
    foreach ($r in $p.related) {
      if (-not $bySlug.ContainsKey($r)) { Write-Warning "$($p.slug): related slug '$r' not found"; continue }
      $rp = $bySlug[$r]
      $cards += "<a class=`"card`" href=`"$(PagePath $rp.slug)`"><strong>$(Enc $rp.nav)</strong><span>$(Enc $rp.blurb)</span></a>"
    }
    $related = "<h2>Related calculators and guides</h2><div class=`"cards`">$cards</div>"
  }
  $byline = ''; $author = ''
  if ($p.type -eq 'calculator' -or $p.type -eq 'guide') {
    $byline = "<p class=`"byline`">By the $SiteName editorial team · Last updated <time datetime=`"$Updated`">$UpdatedText</time></p>"
    $author = "<div class=`"author`"><div class=`"av`">GM</div><p><strong>About this page.</strong> Written and fact-checked by the $SiteName editorial team. Every formula on this page is shown in full so you can check the math yourself. Density and price figures are planning values for the United States; see our <a href=`"/about/#methodology`">methodology</a> for sources and assumptions.</p></div>"
  }

  $robots = 'index, follow, max-image-preview:large, max-snippet:-1'
  if ($is404) { $robots = 'noindex, follow' }
  $ogtype = 'article'; if ($p.slug -eq '') { $ogtype = 'website' }

  $html = $Layout.Replace('{{TITLE}}',(Enc $p.title)).Replace('{{DESC}}',(Enc $p.description)).Replace('{{URL}}',$url).
    Replace('{{ROBOTS}}',$robots).Replace('{{OGTYPE}}',$ogtype).Replace('{{SITE}}',$SiteName).Replace('{{V}}',$AssetV).
    Replace('{{OGIMG}}',"$SiteUrl/assets/img/og-gravel-calculator.jpg").Replace('{{JSONLD}}',$jsonld).Replace('{{HEADER}}',$Header).Replace('{{FOOTER}}',$Footer).Replace('{{CRUMBS}}',$crumbs).
    Replace('{{H1}}',(Enc ($p.h1.Replace('{{SITE}}',$SiteName)))).Replace('{{BYLINE}}',$byline).Replace('{{RELATED}}',$related).Replace('{{AUTHOR}}',$author).
    Replace('{{SIDECALCS}}',(Link-List $calcPages $p.slug)).Replace('{{SIDEGUIDES}}',(Link-List $guidePages $p.slug)).
    Replace('{{TOPCALC}}',$topCalc).Replace('{{BODY}}',$body)

  if ($is404) { Save (Join-Path $Out '404.html') $html }
  elseif ($p.slug -eq '') { Save (Join-Path $Out 'index.html') $html }
  else { Save (Join-Path $Out "$($p.slug)\index.html") $html }

  if (-not $is404) {
    $words = (Strip ($p.body -replace '(?s)\{\{[^}]*\}\}','')).Split(' ').Count
    Write-Host ("{0,-34} {1,5} words  {2}" -f (PagePath $p.slug), $words, $p.title)
    [void]$sitemap.AppendLine("  <url><loc>$url</loc><lastmod>$Updated</lastmod></url>")
  }
}
[void]$sitemap.AppendLine('</urlset>')
Save (Join-Path $Out 'sitemap.xml') $sitemap.ToString()
Save (Join-Path $Out 'robots.txt') "User-agent: *`nAllow: /`n`nSitemap: $SiteUrl/sitemap.xml`n"

# .htaccess for Apache / cPanel hosting (Namecheap etc.): HTTPS, one canonical host, 404 page, compression, caching.
$SiteHost = ([Uri]$SiteUrl).Host
$htaccess = @"
# Generated by build.ps1
Options -Indexes
DirectoryIndex index.html
ErrorDocument 404 /404.html

<IfModule mod_rewrite.c>
  RewriteEngine On
  # Let SSL certificate checks (AutoSSL / Let's Encrypt) through untouched
  RewriteRule ^\.well-known/ - [L]
  # Force HTTPS
  RewriteCond %{HTTPS} off
  RewriteCond %{HTTP:X-Forwarded-Proto} !https
  RewriteRule ^ https://$SiteHost%{REQUEST_URI} [L,R=301]
  # One host only: send every other host name (e.g. www.) to $SiteHost
  RewriteCond %{HTTP_HOST} !^$([regex]::Escape($SiteHost))$ [NC]
  RewriteRule ^ https://$SiteHost%{REQUEST_URI} [L,R=301]
  # /page -> /page/ when that folder exists
  RewriteCond %{REQUEST_FILENAME} -d
  RewriteCond %{REQUEST_URI} !/$
  RewriteRule ^(.*)$ https://$SiteHost/`$1/ [L,R=301]
</IfModule>

<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/css application/javascript text/javascript image/svg+xml application/xml text/xml text/plain application/json
</IfModule>

<IfModule mod_mime.c>
  AddType image/webp .webp
  AddType image/svg+xml .svg
</IfModule>

<IfModule mod_expires.c>
  ExpiresActive On
  ExpiresDefault "access plus 1 hour"
  ExpiresByType text/html "access plus 0 seconds"
  ExpiresByType text/css "access plus 1 month"
  ExpiresByType application/javascript "access plus 1 month"
  ExpiresByType text/javascript "access plus 1 month"
  ExpiresByType image/webp "access plus 1 year"
  ExpiresByType image/jpeg "access plus 1 year"
  ExpiresByType image/svg+xml "access plus 1 month"
</IfModule>

<IfModule mod_headers.c>
  Header always set X-Content-Type-Options "nosniff"
  Header always set Referrer-Policy "strict-origin-when-cross-origin"
  Header always set X-Frame-Options "SAMEORIGIN"
</IfModule>
"@
Save (Join-Path $Out '.htaccess') $htaccess

# assets
$assetsOut = Join-Path $Out 'assets'
if (-not (Test-Path $assetsOut)) { New-Item -ItemType Directory -Force $assetsOut | Out-Null }
Copy-Item (Join-Path $Src 'assets\*') $assetsOut -Recurse -Force
Copy-Item (Join-Path $Src 'assets\favicon.svg') (Join-Path $Out 'favicon.svg') -Force
# Root-level files copied as-is (e.g. Google Search Console verification file)
$staticDir = Join-Path $Src 'static'
if (Test-Path $staticDir) { Copy-Item (Join-Path $staticDir '*') $Out -Recurse -Force }
Write-Host "`nBuilt $($pages.Count) pages into $Out"

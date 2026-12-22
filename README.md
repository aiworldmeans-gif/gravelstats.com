# GravelStats – Website (gravelstats.com)

A static, SEO-ready website: a pillar gravel calculator plus calculator and guide pages that link to each other.

## Folders
- `src/content/*.html` – page content (each file starts with a `<!--META ... -->` JSON block: title, description, H1, related links).
- `src/assets/` – `style.css`, `calc.js` (all calculators), `favicon.svg`.
- `build.ps1` – builds the site into `public/` (layout, nav, breadcrumbs, JSON-LD schema, sitemap, robots.txt).
- `serve.ps1` – local preview at http://localhost:8080/
- `public/` – **the finished site. Upload this folder to your host.**

## Before going live
1. Open `build.ps1` and set `$SiteUrl` (your domain), `$ContactMail`, `$Updated` and `$UpdatedText`.
2. To rename the brand, change `$SiteName`, the logo text `Gravel<b>Stats</b>` in `build.ps1` (logo icon = `src/assets/favicon.svg`),
   and the brand name in the META titles/descriptions of `about`, `contact`, `privacy-policy`, `terms`, `404`.
3. Rebuild: `powershell -ExecutionPolicy Bypass -File build.ps1`
4. Preview: `powershell -ExecutionPolicy Bypass -File serve.ps1` → http://localhost:8080/

## Hosting
Any static host works (Netlify, Cloudflare Pages, Vercel, GitHub Pages, cPanel). Upload the contents of `public/`.
Set `404.html` as the error page. The URLs end in `/` (`/driveway-gravel-calculator/` → `index.html`).

## After launch
- Submit `https://yourdomain.com/sitemap.xml` in Google Search Console and Bing Webmaster Tools.
- Test a few pages in Google's Rich Results Test.
- Add Google Analytics / AdSense script tags to the `<head>` of the layout in `build.ps1` if you need them (the privacy policy already covers ads and analytics).

## Images
- Original images: `GravelMath Website Images\` (kept as they are).
- Web-ready images: `src\assets\img\`, renamed to keyword names, in WebP. Each image has two sizes:
  wide images are 1344px and `.768.webp`; square images are 800px and `.400.webp`. Phones download the small file.
- To re-convert after changing originals: edit `tools\image-map.csv` (number = position in the folder sorted by name),
  then run `powershell -ExecutionPolicy Bypass -File tools\convert-images.ps1` and then `build.ps1`.
- Place an image in any content file:
  `{{IMG src=gravel-driveway alt="keyword alt text" cap="caption" cls=side}}`
  `cls`: empty = full width, `side` = beside the text (desktop), `side-sq` = small square beside the text, `hero` = wide banner.
- Image card grid: `<div class="img-cards">{{CARD src=pea-gravel href=/pea-gravel-calculator/ title="Pea gravel" desc="..." alt="..."}}</div>`
  (add class `wide` for landscape cards).
- Social share image: `src\assets\img\og-gravel-calculator.jpg` (1200×630), used on every page.

## Adding a page
Copy any file in `src/content/`, change the META block (`slug`, `order`, `section`: Calculators/Guides/Company),
and place a calculator anywhere in the body with:
`{{CALC_GRAVEL material=crushed length=20 width=10 depth=4 waste=10 price=45}}` or `{{CALC_CONVERT material=pea dir=yd2t}}`.
Material keys: average, pea, crushed, river, dg, limestone, crusherrun, bank, sand, riprap.
Then run the build again; navigation, sidebar, footer, sitemap and schema update automatically.

# Fairtrail landing page

Static page (`index.html`, `style.css`, `app.js`) plus two Cloudflare Pages Functions in `functions/api/`.

## Deploy (Cloudflare Pages)
- Connect the `priyanshnama/fairtrail` repo; set **Root directory** to `landing`, no build command, output directory `.`
- Add custom domain `fairtrail.ganax.app`
- `_redirects` serves `/join/<code>` from `join/index.html` (invite links, noindex)
- Create a KV namespace and bind it to the Pages project as `FAIRTRAIL` (Settings → Functions → KV namespace bindings)

## Reading results
KV keys: `count:view`, `count:cta_click`, `count:price_click:{free,single,pro}`, `count:survey_start`, `count:signup`, `count:survey_complete`, and `signup:<email>` (full survey answers).
Pass criteria from the brief: of ~300 visitors, ≥10% email, ≥20 price clicks, some already paying for OurFamilyWizard/AppClose.

## Local preview
`npx wrangler pages dev . --kv FAIRTRAIL` from this folder.

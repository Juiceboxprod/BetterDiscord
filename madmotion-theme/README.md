# Mad Motion Media theme

A native Shopify Online Store 2.0 theme. `theme/` is the source; `dist/mad-motion-theme.zip` is what you upload.
No build step, no apps, no extra hosting. Products, cart and checkout come from your existing store.

**Status:** matched to your public storefront (current theme: Horizon 4.1.5) and tested locally. Not yet uploaded to your store.

## Install (your live theme is not touched)
1. Shopify admin > Online Store > Themes > Add theme / Import theme > upload `dist/mad-motion-theme.zip`.
2. It appears unpublished in the theme library. Use **Preview** and **Customize**. Do not press Publish yet.
3. The theme already points at your logo, hero photo, `mad-motion` collection, LUT pack and existing pages
   (`work`, `services`, `about-mad-motion-media`, `contact`). Check each appears; re-pick in Customize if one is blank.

### Previewing those pages before publishing
The page template dropdown lists only the live theme's templates. While previewing this theme, add `?view=` to the address:
`/pages/work?view=work`, `/pages/services?view=services`, `/pages/about-mad-motion-media?view=about`, `/pages/contact?view=contact`.
Until templates are assigned (after publishing), the plain addresses show a basic page.

## Publish and roll back
Publish only when you are happy. Then immediately assign templates: each page > Theme template (`work`, `services`,
`about` for the About page, `contact`), and your LUT pack product > Theme template `digital`.
Roll back: Themes > your old theme > Publish. It stays in the library. Page and product template choices are store
data, so note the previous values before changing them.
App embeds are per theme: check Customize > App embeds and switch on the ones your current theme uses.

## Your assets (Customize > Theme settings)
| Item | Where |
|---|---|
| Logo | Brand > Logo. Preset to your current header logo file. It is scaled, never cropped. |
| Art Dystopia | Upload your licensed `.woff2` in Content > Files, then enter its exact file name under Brand. Confirm the licence covers web use. Until then a system font stands in. |
| Colors, body font, favicon | Theme settings |
| Email, Instagram, TikTok, YouTube | Contact and social. Add an email only after you have confirmed it receives mail. |
| Hero photo / showreel | Customize > Home > Hero |
| Featured products, LUT spotlight | Customize > Home > Featured shop |
| Service text, rates, sample photos | Customize > Services (the home and Services pages are edited separately) |
| Profile photo and About text | Customize > About |

## Intro screen
A first-visit intro on the homepage: your logo animates in and a cursor or finger spotlight reveals a photo.
Customize > Home > **Intro screen** changes the photo, text, button, how often it shows and the auto-enter delay;
hide or remove the section to turn it off. Replay it by adding `?intro=1` to the homepage address. It is skipped for
visitors with reduced motion enabled or JavaScript off, and it does not show when someone lands on another page.

## Before you have portfolio photos
Visitors never see "Placeholder" tiles: the homepage portfolio section stays hidden until a project has a photo, the
Work page shows a short note with your Instagram, and empty service and profile photo slots collapse. Placeholders
still appear in Customize. To show them everywhere: Theme settings > Brand > Show empty photo placeholders.

## Adding portfolio projects (no code)
Quick way: Customize > Portfolio gallery > add a **Project** block (photo, title, category, context, optional link).
Without a link the photo opens full size. The home and Work pages each have their own blocks.

Full case studies (recommended):
1. Settings > Custom data > Metaobjects > Add definition, type **exactly** `project`, with these field keys:
   `title` (single line), `category` (single line), `summary` (multi-line), `cover` (file: image),
   `gallery` (list of files: images), `video` (file: video, optional), `video_url` (URL, YouTube or Vimeo),
   `location` (single line), `client` (single line), `featured` (true/false).
2. On the definition enable **Storefronts access** and **Publish entries as web pages** (URL prefix `projects`).
3. Content > Metaobjects > Project > add an entry and set it to Active.
4. Theme editor > template dropdown > Metaobjects > project > create the template, then add the **Project case study** section.

Once any project entry exists, entries replace the placeholder blocks. Categories must match the filter names
(Wrestling, Music Videos, Portraits, Commercial; editable). Turn on "Only projects marked featured" for the home page.
Only enter client names you have permission to show.

## Digital products
Assign template `digital` to get What's included / Supported software / How to install / Download info.
Each reads a product metafield in the `custom` namespace (`whats_included`, `compatibility`, `instructions`,
`download_info`) and stays hidden when empty. Delivery stays with your current digital download app.
Physical products can use `size_guide` and `materials` the same way.

## Inquiry form
It uses Shopify's contact form, which emails the address in Settings > Notifications (sender / customer email).
Check that inbox works. Then send one test yourself from the preview. Fields arrive labelled in the email.

## Local fixture preview (developers)
`npm i liquidjs && node preview/server.js`, then open http://localhost:4173. All products there are fake fixtures.

## Test report
Run against the local renderer (an approximation of Shopify) in Chromium:
- Shopify Theme Check (recommended rules): 0 offenses.
- Widths 360, 390, 768, 1100, 1440: no horizontal overflow on the 12 pages checked.
- axe accessibility scan at 390 and 1440: 0 violations on those pages.
- Intro screen: passed at 390x844, 360x640, 844x390 and 1440x900 (open, spotlight, Enter, Escape, once per visit, auto-enter).
- Visitor view with no portfolio photos: no placeholder text, booking button visible at 360 to 1440.
- Passed: mobile menu (open, Escape, focus return), portfolio filters, variant price/URL/sold-out,
  add to cart, quantity, remove, empty cart, service prefill, required-field blocking, no-JavaScript fallbacks.

**Not tested:** anything on real Shopify (upload, theme editor, Liquid behaviour, checkout, payments, discounts,
customer accounts, contact email delivery, app blocks, digital delivery, hero video, real images, lightbox with
real photos, product recommendations, search results), Safari, Firefox, real phones, Core Web Vitals.

## Limitations
- Only your public storefront was read, not your admin or current theme code. SEO titles and URLs are store data and
  are left as they are, but anything your current theme adds (custom sections, tracking snippets pasted into code) will not carry over.
- No collection filtering sidebar or predictive search.
- Selling plans (subscriptions) have no selector.
- Only English theme text is included.

## After launch, in priority order
1. Real hero photo and 6 to 10 strong projects. This matters more than anything else.
2. Confirm the inquiry email arrives, and reply quickly.
3. Put a short, approved "starting at" rate on the services you are comfortable pricing.
4. LUT pack: before/after images from your own footage, plus compatibility details.
5. Point the Instagram and TikTok bio links at the Work page or quote form.
6. Add real client quotes once you have permission.

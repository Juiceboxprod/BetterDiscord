// Local FIXTURE preview. Approximates Shopify Liquid with liquidjs; it is not Shopify.
// Usage: npm i liquidjs && node server.js   -> http://localhost:4173
const fs = require('fs'), path = require('path'), http = require('http');
const { Liquid, Hash, evalToken } = require('liquidjs');
const T = path.join(__dirname, '..', 'theme');
const read = (p) => fs.readFileSync(path.join(T, p), 'utf8');
const locale = JSON.parse(read('locales/en.default.json'));
const money = (c) => '$' + (Number(c || 0) / 100).toFixed(2);

const engine = new Liquid({ root: [path.join(T, 'snippets')], extname: '.liquid', jsTruthy: false });
const svg = (label, w, h) => 'data:image/svg+xml,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><rect width="100%" height="100%" fill="#242424"/><text x="50%" y="50%" fill="#8a8a8a" font-family="sans-serif" font-size="${w / 18}" text-anchor="middle">${label}</text></svg>`);
const img = (label) => ({ src: svg(label, 800, 1000), alt: label, toString() { return this.src; } });

engine.registerFilter('image_url', (i) => (i && (i.src || i.preview_image?.src)) || '');
engine.registerFilter('image_tag', (url, ...a) => {
  const o = Object.fromEntries(a.filter(Array.isArray));
  return `<img src="${url}" alt="${String(o.alt || '').replace(/"/g, '&quot;')}" class="${o.class || ''}" loading="${o.loading || 'lazy'}" width="800" height="1000">`;
});
engine.registerFilter('asset_url', (f) => '/assets/' + f);
engine.registerFilter('stylesheet_tag', (u) => `<link rel="stylesheet" href="${u}">`);
engine.registerFilter('money', money);
engine.registerFilter('money_with_currency', (c) => money(c) + ' USD');
engine.registerFilter('t', (key, ...a) => {
  const o = Object.fromEntries(a.filter(Array.isArray));
  let v = key.split('.').reduce((x, k) => x?.[k], locale) ?? key;
  if (typeof v === 'object') v = o.count === 1 ? v.one : v.other;
  return v.replace(/{{\s*(\w+)\s*}}/g, (_, k) => o[k] ?? '');
});
engine.registerFilter('handleize', (s) => String(s || '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, ''));
engine.registerFilter('file_url', (f) => '/assets/' + f);
for (const f of ['font_face', 'structured_data', 'default_errors', 'payment_button', 'video_tag', 'metafield_tag', 'payment_type_svg_tag', 'format_address', 'format_code']) engine.registerFilter(f, () => '');
engine.registerFilter('font_modify', (f) => f);

function block(name, render) {
  engine.registerTag(name, {
    parse(token, rest) {
      this.args = token.args; this.tpls = [];
      const stream = this.liquid.parser.parseStream(rest)
        .on('tag:end' + name, () => stream.stop()).on('template', (t) => this.tpls.push(t))
        .on('end', () => { throw new Error('unclosed ' + name); });
      stream.start();
    },
    render,
  });
}
block('schema', function* () { return ''; });
block('form', function* (ctx, emitter) {
  const type = this.args.match(/'([^']+)'/)[1];
  const id = /id:\s*'([^']+)'/.exec(this.args)?.[1] || (/id: form_id/.test(this.args) ? ctx.getSync(['form_id']) : type);
  const action = { product: '/cart/add', contact: '/contact' }[type] || '#';
  const cls = /class:\s*'([^']+)'/.exec(this.args)?.[1] || '';
  ctx.push({ form: { errors: null, 'posted_successfully?': false } });
  emitter.write(`<form method="post" action="${action}" id="${id}" class="${cls}"${/data-type/.test(this.args) ? ' data-type="add-to-cart"' : ''}>`);
  yield this.liquid.renderer.renderTemplates(this.tpls, ctx, emitter);
  emitter.write('</form>'); ctx.pop();
});
block('paginate', function* (ctx, emitter) {
  ctx.push({ paginate: { pages: 1 } });
  yield this.liquid.renderer.renderTemplates(this.tpls, ctx, emitter);
  ctx.pop();
});
engine.registerTag('layout', { parse() {}, render() { return ''; } });

const variant = (id, options, price, available = true, ship = true) => ({ id, title: options.join(' / '), options, price, compare_at_price: null, available, requires_shipping: ship, quantity_rule: { min: 1, increment: 1 }, featured_media: null });
function product(handle, title, type, variants, names, extra = {}) {
  const media = [1, 2].map((n) => { const i = img(`FIXTURE ${title} ${n}`); return { ...i, id: `${handle}-${n}`, media_type: 'image', preview_image: i }; });
  const p = { handle, title, type, variants, media: extra.noImages ? [] : media, images: extra.noImages ? [] : media,
    featured_image: extra.noImages ? null : media[0], url: '/products/' + handle, description: '<p>Fixture description for local testing only.</p>',
    available: variants.some((v) => v.available), price: variants[0].price, price_min: Math.min(...variants.map((v) => v.price)),
    price_varies: new Set(variants.map((v) => v.price)).size > 1, compare_at_price: 0, metafields: { custom: {} },
    has_only_default_variant: !names.length,
    options_with_values: names.map((name, i) => ({ name, values: [...new Set(variants.map((v) => v.options[i]))], selected_value: variants[0].options[i] })),
    selected_or_first_available_variant: variants.find((v) => v.available) || variants[0] };
  return p;
}
const products = [
  product('fixture-tee', 'Fixture Tee', 'Clothing', [variant(1, ['S'], 2500), variant(2, ['M'], 2700), variant(3, ['L'], 2500, false)], ['Size']),
  product('fixture-lut', 'Fixture LUT Pack', 'Digital Assets', [variant(4, ['Default Title'], 1900, true, false)], []),
  product('fixture-print', 'Fixture 3D Print', '3D Prints', [variant(5, ['Default Title'], 1200, false)], []),
  product('fixture-sticker', 'Fixture Sticker (no image)', 'Accessories', [variant(6, ['Default Title'], 400)], [], { noImages: true }),
];
// STORE_DIR=<folder with products.json, mad-motion.json, img/> previews public store data.
const STORE = process.env.STORE_DIR;
if (STORE) {
  const cents = (v) => Math.round(Number(v) * 100);
  const local = (src) => '/store-img/' + path.basename(src.split('?')[0]);
  const list = JSON.parse(fs.readFileSync(path.join(STORE, 'products.json'))).products;
  products.length = 0;
  for (const x of list) {
    const variants = x.variants.map((v) => ({ ...variant(v.id, [v.option1], cents(v.price), v.available, v.requires_shipping), title: v.title }));
    const pr = product(x.handle, x.title, x.product_type, variants, x.options[0].name === 'Title' ? [] : [x.options[0].name]);
    pr.media = x.images.map((i) => ({ src: local(i.src), alt: x.title, id: i.id, media_type: 'image', preview_image: { src: local(i.src) } }));
    pr.images = pr.media; pr.featured_image = pr.media[0] || null; pr.description = x.body_html;
    products.push(pr);
  }
}
const pick = (h) => products.find((x) => x.handle === h);
const coll = (handle, title, items) => ({ handle, title, url: '/collections/' + handle, products: items, products_count: items.length });
const merch = STORE ? coll('mad-motion', 'MAD MOTION MERCH', JSON.parse(fs.readFileSync(path.join(STORE, 'mad-motion.json'))).products.map((x) => pick(x.handle))) : null;
function resolve(key, value) {
  if (typeof value !== 'string' && !Array.isArray(value)) return value;
  if (Array.isArray(value)) return STORE ? value.map((h) => coll(h, h.replace(/-/g, ' '), h === 'mad-motion' ? merch.products : products)) : [];
  if (value.startsWith('shopify://shop_images/')) return STORE ? { src: '/store-img/' + value.split('/').pop(), alt: '' } : null;
  if (key === 'collection') return merch || '';
  if (key === 'spotlight') return pick(value) || '';
  return value;
}
const settings = {};
for (const g of JSON.parse(read('config/settings_schema.json'))) for (const s of g.settings || []) if (s.default !== undefined) settings[s.id] = s.default;
Object.assign(settings, JSON.parse(read('config/settings_data.json')).current);
for (const k in settings) settings[k] = resolve(k, settings[k]);
if (process.env.PLACEHOLDERS) settings.show_placeholders = true;
settings.body_font = { family: 'system-ui', fallback_families: 'sans-serif' };

let cartItems = [];
const cart = () => ({
  items: cartItems.map(({ p, v, q }) => ({ product: p, variant: v, quantity: q, url: p.url, title: p.title, image: p.featured_image, final_line_price: v.price * q, url_to_remove: '#', properties: [], line_level_discount_allocations: [] })),
  item_count: cartItems.reduce((n, i) => n + i.q, 0), total_price: cartItems.reduce((n, i) => n + i.q * i.v.price, 0), cart_level_discount_applications: [],
});
const all = { title: 'All products', url: '/collections/all', products, products_count: products.length, sort_options: [{ value: 'manual', name: 'Featured' }], default_sort_by: 'manual', filters: [] };
function globals(extra) {
  return { settings, cart: cart(), collections: { all }, request: { locale: { iso_code: 'en' }, page_type: 'page' },
    shop: { name: 'Mad Motion Media', policies: [], enabled_payment_types: [], customer_accounts_enabled: true, metaobjects: { project: { values: [] } } },
    routes: { root_url: '/', cart_url: '/cart', cart_add_url: '/cart/add', cart_change_url: '/cart/change', search_url: '/search', account_url: '/account', all_products_collection_url: '/collections/all', product_recommendations_url: '/recommendations' },
    current_page: 1, ...extra };
}

function withDefaults(type, conf) {
  const src = read(`sections/${type}.liquid`);
  const schema = JSON.parse(/{% schema %}([\s\S]*?){% endschema %}/.exec(src)[1]);
  const defs = (list) => Object.fromEntries((list || []).filter((s) => s.id).map((s) => [s.id, s.default ?? null]));
  const st = { ...defs(schema.settings), ...(conf.settings || {}) };
  for (const k in st) if (typeof st[k] === 'string' && st[k].startsWith('shopify://') && !st[k].includes('shop_images')) st[k] = st[k].replace('shopify:/', '');
  for (const k in st) st[k] = resolve(k, st[k]);
  if (type === 'footer') st.menu = { links: [] };
  const blocks = (conf.block_order || []).map((id) => {
    const b = conf.blocks[id];
    return { id, type: b.type, shopify_attributes: '', settings: { ...defs(schema.blocks.find((x) => x.type === b.type).settings), ...b.settings } };
  });
  return { src, section: { id: conf.id, settings: st, blocks } };
}
async function renderSection(id, conf, g) {
  const { src, section } = withDefaults(conf.type, { ...conf, id });
  const html = await engine.parseAndRender(src, { ...g, section }, { globals: { ...g, section } });
  return `<div id="shopify-section-${id}" class="shopify-section">${html}</div>`;
}
const group = async (name, g) => {
  const j = JSON.parse(read(`sections/${name}.json`));
  return (await Promise.all(j.order.map((k) => renderSection(k, j.sections[k], g)))).join('');
};
async function page(template, extra = {}) {
  const g = globals({ template: { name: template.split('.')[0] }, page_title: 'Mad Motion Media', page: { title: extra.title || '', content: '' }, ...extra });
  const j = JSON.parse(read(`templates/${template}.json`));
  let content = '';
  for (const k of j.order) content += await renderSection(k, j.sections[k], g);
  let layout = read('layout/theme.liquid')
    .replace("{% sections 'header-group' %}", await group('header-group', g))
    .replace("{% sections 'footer-group' %}", await group('footer-group', g))
    .replace("{% section 'cart-drawer' %}", await renderSection('cart-drawer', { type: 'cart-drawer' }, g));
  return engine.parseAndRender(layout, { ...g, content_for_layout: content, content_for_header: '' }, { globals: g });
}

http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url, 'http://x');
    const send = (body, type = 'text/html', code = 200) => { res.writeHead(code, { 'content-type': type.startsWith('image') ? type : type + '; charset=utf-8' }); res.end(body); };
    const p = url.pathname;
    if (STORE && p.startsWith('/store-img/')) return send(fs.readFileSync(path.join(STORE, 'img', path.basename(p))), 'image/' + (p.endsWith('.png') ? 'png' : 'jpeg'));
    if (p.startsWith('/assets/')) return send(read('assets/' + path.basename(p)), p.endsWith('.css') ? 'text/css' : 'text/javascript');
    let body = '';
    for await (const c of req) body += c;
    if (p === '/cart/add.js' || p === '/cart/change.js') {
      if (p === '/cart/add.js') {
        const id = Number(/name="id"\r\n\r\n(\d*)/.exec(body)[1]);
        const q = Number(/name="quantity"\r\n\r\n(\d+)/.exec(body)[1]);
        const prod = products.find((x) => x.variants.some((v) => v.id === id));
        const v = prod?.variants.find((x) => x.id === id);
        if (!v?.available) return send(JSON.stringify({ description: 'Sold out' }), 'application/json', 422);
        const found = cartItems.find((i) => i.v === v);
        if (found) found.q += q; else cartItems.push({ p: prod, v, q });
      } else {
        const { line, quantity } = JSON.parse(body);
        if (quantity) cartItems[line - 1].q = quantity; else cartItems.splice(line - 1, 1);
      }
      const drawer = await renderSection('cart-drawer', { type: 'cart-drawer' }, globals({ template: { name: 'x' } }));
      return send(JSON.stringify({ sections: { 'cart-drawer': drawer } }), 'application/json');
    }
    if (p === '/__reset') { cartItems = []; return send('ok'); }
    const pages = { '/': 'index', '/pages/work': 'page.work', '/pages/services': 'page.services', '/pages/about': 'page.about', '/pages/contact': 'page.contact', '/cart': 'cart', '/search': 'search', '/collections': 'list-collections' };
    if (pages[p]) return send(await page(pages[p], { title: p.split('/').pop(), search: { performed: false, terms: '' } }));
    if (p === '/collections/all') return send(await page('collection', { collection: all }));
    if (p === '/collections/empty') return send(await page('collection', { collection: { ...all, title: 'Empty', products: [], products_count: 0 } }));
    const prod = products.find((x) => p === '/products/' + x.handle);
    if (prod) {
      const chosen = prod.variants.find((v) => String(v.id) === url.searchParams.get('variant'));
      const pr = chosen ? { ...prod, selected_or_first_available_variant: chosen } : prod;
      return send(await page(prod.handle === 'fixture-lut' ? 'product.digital' : 'product', { product: pr }));
    }
    send(await page('404'), 'text/html', 404);
  } catch (e) { console.error(e); res.writeHead(500); res.end(String(e)); }
}).listen(4173, () => console.log('http://localhost:4173 (fixtures)'));

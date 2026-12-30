(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const motionOK = !window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* Dialog drawers */
  function openDialog(id) {
    const d = document.getElementById(id);
    if (d && !d.open) d.showModal();
  }
  function initDrawers() {
    $$('[data-open]').forEach((b) => (b.hidden = false));
  }
  document.addEventListener('click', (e) => {
    const opener = e.target.closest('[data-open]');
    if (opener) openDialog(opener.dataset.open);
    const closer = e.target.closest('[data-close]');
    if (closer) closer.closest('dialog').close();
    if (e.target.matches('dialog.drawer')) e.target.close();
    const cartLink = e.target.closest('[data-cart-link]');
    if (cartLink && $('#cart-drawer') && !e.metaKey && !e.ctrlKey) {
      e.preventDefault();
      openDialog('cart-drawer');
    }
  });

  /* Cart */
  function renderCart(html) {
    const next = new DOMParser().parseFromString(html, 'text/html');
    const fresh = $('[data-cart-content]', next);
    const current = $('[data-cart-content]');
    if (!fresh || !current) return;
    current.replaceWith(fresh);
    const count = Number($('[data-drawer-count]', fresh)?.textContent || 0);
    $$('[data-cart-count]').forEach((el) => {
      el.textContent = count;
      el.hidden = count === 0;
    });
  }

  async function cartRequest(url, options) {
    const res = await fetch(url, options);
    const data = await res.json();
    if (!res.ok) throw new Error(data.description || data.message || window.themeStrings.error);
    return data;
  }

  document.addEventListener('submit', async (e) => {
    const form = e.target;
    if (!form.matches('form[data-type="add-to-cart"]') || !$('#cart-drawer')) return;
    if (e.submitter && e.submitter.name !== 'add') return;
    e.preventDefault();
    const button = $('[name="add"]', form);
    const error = $('[data-form-error]', form);
    error.textContent = '';
    button.setAttribute('aria-busy', 'true');
    button.disabled = true;
    try {
      const body = new FormData(form);
      body.append('sections', 'cart-drawer');
      const data = await cartRequest(window.themeRoutes.cartAdd + '.js', {
        method: 'POST', body, headers: { Accept: 'application/json' },
      });
      renderCart(data.sections['cart-drawer']);
      openDialog('cart-drawer');
    } catch (err) {
      error.textContent = err.message;
    } finally {
      button.removeAttribute('aria-busy');
      button.disabled = false;
    }
  });

  async function changeLine(line, quantity) {
    const error = $('[data-cart-error]');
    try {
      const data = await cartRequest(window.themeRoutes.cartChange + '.js', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ line, quantity, sections: ['cart-drawer'] }),
      });
      renderCart(data.sections['cart-drawer']);
      $(`#cart-drawer [data-line="${line}"]`)?.focus();
    } catch (err) {
      if (error) error.textContent = err.message;
    }
  }
  document.addEventListener('change', (e) => {
    const input = e.target.closest('#cart-drawer [data-line]');
    if (input && input.value !== '') changeLine(Number(input.dataset.line), Number(input.value));
    if (e.target.closest('[data-auto-submit] select')) e.target.form.submit();
  });
  document.addEventListener('click', (e) => {
    const remove = e.target.closest('#cart-drawer [data-remove]');
    if (!remove) return;
    e.preventDefault();
    changeLine(Number(remove.dataset.remove), 0);
  });

  /* Product variants and media */
  function showMedia(root, id) {
    const track = $('[data-media-track]', root);
    const item = $(`[data-media-id="${id}"]`, root);
    if (!track || !item) return;
    track.scrollTo({ left: item.offsetLeft - track.firstElementChild.offsetLeft, behavior: motionOK ? 'smooth' : 'auto' });
    $$('[data-thumb]', root).forEach((t) => t.setAttribute('aria-current', t.dataset.thumb === String(id)));
  }

  function initProduct(root) {
    const thumbs = $('[data-thumbs]', root);
    if (thumbs) {
      thumbs.hidden = false;
      thumbs.addEventListener('click', (e) => {
        const b = e.target.closest('[data-thumb]');
        if (b) showMedia(root, b.dataset.thumb);
      });
      const io = new IntersectionObserver((entries) => {
        entries.filter((x) => x.isIntersecting).forEach((x) => {
          $$('[data-thumb]', root).forEach((t) => t.setAttribute('aria-current', t.dataset.thumb === x.target.dataset.mediaId));
        });
      }, { root: $('[data-media-track]', root), threshold: 0.6 });
      $$('[data-media-id]', root).forEach((m) => io.observe(m));
    }

    const json = $('[data-variants]', root);
    if (!json) return;
    const variants = JSON.parse(json.textContent);
    const options = $('[data-options]', root);
    const idInput = $('[data-variant-id]', root);
    options.hidden = false;
    idInput.disabled = false;
    let request = 0;

    options.addEventListener('change', async () => {
      const chosen = $$('fieldset', options).map((f) => $('input:checked', f)?.value);
      const variant = variants.find((v) => v.options.every((o, i) => o === chosen[i]));
      const button = $('[name="add"]', root);
      const dynamic = $('[data-dynamic-checkout]', root);
      const token = ++request;
      button.disabled = true;
      if (!variant) {
        idInput.value = '';
        button.textContent = root.dataset.unavailable || 'Unavailable';
        if (dynamic) dynamic.hidden = true;
        return;
      }
      idInput.value = variant.id;
      history.replaceState({}, '', `${root.dataset.url}?variant=${variant.id}`);
      if (variant.featured_media) showMedia(root, variant.featured_media.id);
      if (dynamic) dynamic.hidden = !variant.available;
      try {
        const res = await fetch(`${root.dataset.url}?variant=${variant.id}&section_id=${root.dataset.section}`);
        const html = new DOMParser().parseFromString(await res.text(), 'text/html');
        if (token !== request) return;
        ['price', 'buttons'].forEach((key) => {
          const from = $(`[data-live="${key}"]`, html);
          const to = $(`[data-live="${key}"]`, root);
          if (from && to) to.innerHTML = from.innerHTML;
        });
      } catch {
        if (token !== request) return;
        /* Fall back to a full load so price and stock stay truthful. */
        location.assign(`${root.dataset.url}?variant=${variant.id}`);
      }
    });
  }

  /* Gift card recipient: Shopify only emails them when the flag is submitted too */
  document.addEventListener('input', (e) => {
    if (e.target.name !== 'properties[Recipient email]') return;
    const flag = $('[data-gift-flag]', e.target.form);
    if (flag) flag.disabled = e.target.value.trim() === '';
  });

  async function initRecommendations(el) {
    try {
      const res = await fetch(el.dataset.url);
      const html = new DOMParser().parseFromString(await res.text(), 'text/html');
      const fresh = $('[data-recommendations]', html);
      if (fresh && fresh.children.length) {
        el.innerHTML = fresh.innerHTML;
        reveal(el);
      }
    } catch { /* optional content */ }
  }

  /* Portfolio layout and filters */
  function layoutGrid(grid) {
    const pattern = ['is-a', 'is-b', 'is-c', 'is-d'];
    $$('.project', grid).filter((p) => !p.hidden).forEach((p, i) => {
      p.classList.remove(...pattern);
      p.classList.add(pattern[i % 4]);
    });
  }
  function initWork(section) {
    const grid = $('[data-work-grid]', section);
    layoutGrid(grid);
    const filters = $('[data-filters]', section);
    if (!filters) return;
    filters.hidden = false;
    filters.addEventListener('click', (e) => {
      const button = e.target.closest('[data-filter]');
      if (!button) return;
      const value = button.dataset.filter;
      $$('[data-filter]', filters).forEach((b) => b.setAttribute('aria-pressed', b === button));
      let visible = 0;
      $$('.project', grid).forEach((p) => {
        p.hidden = value !== 'all' && p.dataset.category !== value;
        p.classList.remove('is-hidden');
        if (!p.hidden) visible++;
      });
      $('[data-filter-empty]', section).hidden = visible > 0;
      layoutGrid(grid);
    });
  }

  /* Lightbox */
  let box, links = [], index = 0;
  function show(i) {
    index = (i + links.length) % links.length;
    const link = links[index];
    const img = $('img', box);
    img.src = link.href;
    img.alt = link.dataset.caption || '';
    $('figcaption', box).textContent = link.dataset.caption || '';
  }
  function buildBox() {
    box = document.createElement('dialog');
    box.className = 'lightbox';
    box.setAttribute('aria-label', 'Image viewer');
    box.innerHTML = '<figure><img alt=""><figcaption aria-live="polite"></figcaption></figure>' +
      '<button type="button" data-lb-close aria-label="Close">×</button>' +
      '<button type="button" data-lb-prev aria-label="Previous image">‹</button>' +
      '<button type="button" data-lb-next aria-label="Next image">›</button>';
    document.body.append(box);
    box.addEventListener('click', (e) => {
      if (e.target.closest('[data-lb-close]')) box.close();
      if (e.target.closest('[data-lb-prev]')) show(index - 1);
      if (e.target.closest('[data-lb-next]')) show(index + 1);
    });
    box.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowLeft') show(index - 1);
      if (e.key === 'ArrowRight') show(index + 1);
    });
  }
  document.addEventListener('click', (e) => {
    const link = e.target.closest('a[data-lightbox]');
    if (!link || e.metaKey || e.ctrlKey || e.shiftKey) return;
    e.preventDefault();
    if (!box) buildBox();
    links = $$('a[data-lightbox]', link.closest('.shopify-section') || document).filter((a) => !a.closest('[hidden]'));
    $$('[data-lb-prev],[data-lb-next]', box).forEach((b) => (b.hidden = links.length < 2));
    show(links.indexOf(link));
    box.showModal();
  });

  /* Scroll reveals: only elements below the fold are ever hidden */
  const revealer = 'IntersectionObserver' in window && motionOK && new IntersectionObserver((entries) => {
    entries.forEach((x) => {
      if (x.isIntersecting) {
        x.target.classList.remove('is-hidden');
        revealer.unobserve(x.target);
      }
    });
  }, { rootMargin: '0px 0px -40px' });
  function reveal(root = document) {
    if (!revealer || window.Shopify?.designMode) return;
    $$('[data-reveal]', root).forEach((el) => {
      if (el.getBoundingClientRect().top > innerHeight) {
        el.classList.add('is-hidden');
        revealer.observe(el);
      }
    });
  }

  /* Hero video */
  function initVideo(video) {
    if (!motionOK || navigator.connection?.saveData || /2g/.test(navigator.connection?.effectiveType || '')) return;
    $$('source[data-src]', video).forEach((s) => (s.src = s.dataset.src));
    const toggle = video.parentElement.querySelector('[data-video-toggle]');
    video.addEventListener('playing', () => {
      video.classList.add('is-playing');
      toggle.hidden = false;
    });
    toggle.addEventListener('click', () => {
      const pause = !video.paused;
      pause ? video.pause() : video.play();
      toggle.setAttribute('aria-pressed', pause);
    });
    video.load();
    video.play().catch(() => {});
  }

  /* Inquiry form */
  function initForm(root) {
    const select = $('[data-service]', root);
    const wanted = new URLSearchParams(location.search).get('service');
    if (select && wanted) {
      const words = wanted.toLowerCase().split(/\W+/).filter((w) => w.length > 4);
      const match = [...select.options].find((o) => words.some((w) => o.text.toLowerCase().includes(w)));
      if (match) select.value = match.value;
    }
    $('#InquiryForm', root)?.addEventListener('invalid', (e) => e.target.form.classList.add('was-validated'), true);
    $('[data-focus]', root)?.focus();
  }

  function init(root = document) {
    initDrawers();
    $$('[data-product]', root).forEach(initProduct);
    $$('[data-recommendations]', root).forEach(initRecommendations);
    $$('[data-work-grid]', root).forEach((g) => initWork(g.closest('section')));
    $$('[data-hero-video]', root).forEach(initVideo);
    initForm(root);
    reveal(root);
  }
  init();
  document.addEventListener('shopify:section:load', (e) => init(e.target));
})();

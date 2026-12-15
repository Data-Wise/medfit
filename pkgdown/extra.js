// External SVG labels are hidden behind <img>. Read only the value from
// the same badge URL and keep the descriptive alt if Shields is unavailable.
(() => {
  const formats = new Map([
    ['GitHub', /^v?\d+(?:\.\d+){1,3}$/],
    ['CRAN', /^v?\d+(?:[.-]\d+){1,3}$/],
    ['CRAN downloads', /^\d+$/]
  ]);

  async function describe(img) {
    if (!img.naturalWidth) return;
    try {
      const url = new URL(img.src);
      const label = url.searchParams.get('label');
      if (url.origin !== 'https://img.shields.io' || !formats.has(label)) return;

      const response = await fetch(img.src, { credentials: 'omit', referrerPolicy: 'no-referrer' });
      if (!response.ok) return;
      const svg = new DOMParser().parseFromString(await response.text(), 'image/svg+xml').documentElement;
      if (svg.localName !== 'svg') return;
      const text = svg.getAttribute('aria-label') || '';
      const prefix = label + ': ';
      const value = text.slice(prefix.length);
      if (text.startsWith(prefix) && formats.get(label).test(value)) img.alt += ': ' + value;
    } catch {
      // The link still names its destination without a live value.
    }
  }

  function init() {
    document.querySelectorAll('.package-badges img').forEach(img => {
      if (img.complete) describe(img);
      else img.addEventListener('load', () => describe(img), { once: true });
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();

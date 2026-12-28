// Run with node --test scripts/test-badge-access.cjs. No network or npm dependencies.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync('pkgdown/extra.js', 'utf8');
const config = fs.readFileSync('_pkgdown.yml', 'utf8');

async function render(labels, broken = false) {
  const images = [...config.matchAll(/<img alt="([^"]+)"[^>]+src="(https:\/\/img\.shields\.io\/[^"]+)"/g)]
    .map(([, alt, src]) => ({ alt, src: src.replaceAll('&amp;', '&'), complete: true, naturalWidth: broken ? 0 : 100 }));
  const calls = [];
  vm.runInNewContext(source, {
    URL,
    document: { querySelectorAll: () => images },
    fetch: async (url, options) => {
      calls.push([url, options.credentials]);
      const label = labels[images.findIndex(img => img.src === url)];
      if (!label) throw new Error('offline');
      return { ok: true, text: async () => label };
    },
    DOMParser: class {
      parseFromString(label) {
        return { documentElement: { localName: 'svg', getAttribute: () => label } };
      }
    }
  });
  await new Promise(resolve => setImmediate(resolve));
  assert.deepEqual(calls, broken ? [] : images.map(img => [img.src, 'omit']));
  return images.map(img => img.alt);
}

const names = ['Latest GitHub release', 'Current CRAN version', 'CRAN downloads, RStudio mirror'];
test('each link includes its own live value', async () => {
  const result = await render(['GitHub: v3.2.1', 'CRAN: v3.1.0', 'CRAN downloads: 4321']);
  assert.deepEqual(result, names.map((name, i) => name + ': ' + ['v3.2.1', 'v3.1.0', '4321'][i]));
});
test('wrong label, offline, invalid count and broken images retain descriptive names', async () => {
  assert.deepEqual(await render(['CRAN: v1.2.3', null, 'CRAN downloads: unknown']), names);
  assert.deepEqual(await render([], true), names);
});

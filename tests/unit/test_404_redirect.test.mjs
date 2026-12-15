import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const html = readFileSync(new URL('../../404.html', import.meta.url), 'utf8');
const script = html.match(/<script>(\s*\/\/ Redirect canonicalizer[\s\S]*?)<\/script>/)[1];

function redirectFrom(pathname) {
  let destination = null;
  const location = { pathname, search: '?a=1', hash: '#linux', replace: (url) => { destination = url; } };
  new Function('window', script)({ location });
  return destination;
}

test('404 page sends any WinGovernor casing to the real page', () => {
  for (const path of ['/wingovernor', '/wingovernor/', '/WINGOVERNOR/', '/WinGovernor/INDEX.html', '/winGovernor/index']) {
    assert.equal(redirectFrom(path), '/WinGovernor/?a=1#linux', path);
  }
});

test('404 page leaves other missing paths on the 404 page without looping', () => {
  for (const path of ['/WinGovernor/', '/wingovernor-old', '/wingovernor/missing', '/nope']) {
    assert.equal(redirectFrom(path), '/404.html?a=1#linux', path);
  }
  assert.equal(redirectFrom('/404.html'), null);
});

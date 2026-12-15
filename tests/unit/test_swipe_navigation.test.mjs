import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../../assets/js/modules/haptics.js', import.meta.url), 'utf8');

function gesture(pathname, { cancel = false, vertical = 0, scrollable = false } = {}) {
  const listeners = {};
  const location = { pathname };
  const target = { closest: () => null, clientWidth: 320, scrollWidth: scrollable ? 600 : 320 };
  const indicator = { classList: { add() {}, remove() {} } };
  const context = {
    location,
    SITE: { navLinks: [{ href: '/projects.html' }, { href: '/experience.html' }] },
    window: { matchMedia: () => ({ matches: true }) },
    document: {
      querySelector: () => indicator,
      addEventListener: (name, handler) => { listeners[name] = handler; },
    },
    getComputedStyle: () => ({ overflowX: 'auto' }),
  };
  runInNewContext(source + '\ninitSwipeNav();', context);
  return dx => {
    const end = { clientX: 160 + dx, clientY: 200 + vertical };
    listeners.touchstart({ touches: [{ clientX: 160, clientY: 200 }], target });
    listeners.touchmove({ touches: [end] });
    if (cancel) listeners.touchcancel();
    listeners.touchend({ changedTouches: [end] });
    return location.href;
  };
}

test('swipe navigation includes Home, Work and Background in both directions', () => {
  for (const home of ['/', '/index.html']) {
    assert.equal(gesture(home)(-120), '/projects.html');
    assert.equal(gesture(home)(120), undefined);
  }
  assert.equal(gesture('/projects.html')(120), '/index.html');
  assert.equal(gesture('/projects')(-120), '/experience.html');
  assert.equal(gesture('/experience.html')(120), '/projects.html');
  assert.equal(gesture('/contact.html')(-120), undefined);
});

test('short, vertical, cancelled and nested scrolling gestures stay on the page', () => {
  assert.equal(gesture('/')(45), undefined);
  for (const options of [{ cancel: true }, { vertical: 150 }, { scrollable: true }]) {
    assert.equal(gesture('/', options)(-120), undefined);
  }
});

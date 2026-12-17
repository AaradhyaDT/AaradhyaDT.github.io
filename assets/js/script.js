/* ============================================================
   SHARED SCRIPT — aaradhyadt.github.io (v60.33)
   Loaded on every page via <script src="assets/js/script.js">.
   Orchestrates core modules from assets/js/modules/
   ============================================================ */

/* ── Dynamic Module Loader (v60.33) — Tiered Parallel ─────────── */
window.__modulesLoadedPromise = (async function () {
  // Modules grouped by dependency tier — each group loads concurrently via
  // Promise.all, but tiers execute sequentially (tier N+1 waits for tier N).
  // Tier 0: data & constants have no dependencies; loading them in parallel
  // cuts the boot waterfall from 13 sequential round-trips to ~3.
  const GROUPS = [
    // Tier 0 — Data & constants (no inter-dependencies)
    [
      'assets/js/data/releases.js',
      ...(document.getElementById('hero') ? [] : ['assets/js/data/search-index.js']),
      'assets/js/data/resume-data.js',
      // graph-data.js (172 KB) is fetched by openGraphModal() on first open
      'assets/js/modules/constants.js',
    ],
    // Tier 1 — Core runtime (depends on data/constants globals)
    [
      'assets/js/modules/core.js',
      'assets/js/modules/tour.js',
      'assets/js/modules/cmdk.js',
    ],
    // Tier 2 — UI & feature modules (depend on core globals)
    [
      'assets/js/modules/ui.js',
      'assets/js/modules/shortcuts.js',
      'assets/js/modules/access.js',
      'assets/js/modules/audio.js',
      'assets/js/modules/terminal.js',
      'assets/js/modules/graph-modal.js',
      'assets/js/modules/haptics.js',
      'assets/js/modules/evidence.js',
      'assets/js/modules/home-widgets.js',
    ],
  ];

  window.__failedModules = [];
  const allResults = [];

  function loadOne(src) {
    // Classic script tag injection: guarantees evaluation in the global window scope
    // so that module functions and declarations properly attach to window.
    return new Promise(function (resolve) {
      var existing = document.querySelector('script[src="' + src + '"]');
      if (existing) return resolve({ src: src, ok: true, cached: true });

      var s = document.createElement('script');
      s.src = src;
      s.async = false;
      var timer = setTimeout(function () {
        console.warn('[Module Loader] Module load timed out after 5s:', src);
        window.__failedModules.push({ src: src, reason: 'timeout' });
        resolve({ src: src, ok: false, reason: 'timeout' });
      }, 5000);
      s.onload = function () {
        clearTimeout(timer);
        resolve({ src: src, ok: true, type: 'classic' });
      };
      s.onerror = function (err) {
        clearTimeout(timer);
        console.error('[Module Loader] Failed to load module:', src, err);
        window.__failedModules.push({ src: src, reason: 'error', error: err });
        resolve({ src: src, ok: false, reason: 'error' });
      };
      document.head.appendChild(s);
    });
  }

  // Load each tier concurrently; tiers are sequential (dependency order preserved)
  for (const group of GROUPS) {
    const tierResults = await Promise.all(group.map(loadOne));
    allResults.push(...tierResults);
  }

  const failed = allResults.filter(function (r) { return r && !r.ok; });
  if (failed.length > 0) {
    const CRITICAL = ['core.js', 'ui.js'];
    const criticalFailed = failed.filter(function (f) {
      return CRITICAL.some(function (c) { return f.src.includes(c); });
    });
    console.error('[Module Loader] ' + failed.length + ' module(s) failed to load:', failed.map(function (f) { return f.src; }).join(', '));
    if (typeof window.dispatchEvent === 'function' && typeof CustomEvent === 'function') {
      window.dispatchEvent(new CustomEvent('moduleloadererror', { detail: { failed: failed } }));
    }
    // Show a user-visible banner if critical modules failed to load
    if (criticalFailed.length > 0) {
      var showBanner = function () {
        if (document.getElementById('adt-module-err-banner')) return;
        var banner = document.createElement('div');
        banner.id = 'adt-module-err-banner';
        banner.setAttribute('role', 'alert');
        banner.setAttribute('aria-live', 'assertive');
        banner.style.cssText = [
          'position:fixed;top:0;left:0;right:0;z-index:99999',
          'background:rgba(127,29,29,0.97)',
          'color:#fef2f2',
          'font-family:var(--mono,monospace)',
          'font-size:0.78rem',
          'padding:0.55rem 1.2rem',
          'text-align:center',
          'letter-spacing:0.03em',
          'display:flex;align-items:center;justify-content:center;gap:0.75rem',
        ].join(';');
        var msg = document.createElement('span');
        msg.textContent = 'Some site features could not load. Try refreshing the page — if the issue persists, check your connection.';
        var closeBtn = document.createElement('button');
        closeBtn.textContent = '×';
        closeBtn.setAttribute('aria-label', 'Dismiss notice');
        closeBtn.style.cssText = 'background:none;border:none;color:inherit;font-size:1.1rem;cursor:pointer;padding:0 0.2rem;flex-shrink:0;';
        closeBtn.onclick = function () { banner.remove(); };
        banner.appendChild(msg);
        banner.appendChild(closeBtn);
        if (document.body) {
          document.body.prepend(banner);
        } else {
          document.addEventListener('DOMContentLoaded', function () { document.body.prepend(banner); });
        }
      };
      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', showBanner);
      } else {
        showBanner();
      }
    }
  }
  return allResults;
})();


/* -- Static site data -----------------------------------------
   SITE_RELEASES       -> assets/js/data/releases.js
   SEARCH_STATIC_INDEX -> assets/js/data/search-index.js
   Both load ahead of the core modules via the MODULES array
   above; the dynamic loader preserves insertion order (async=false).
   ------------------------------------------------------------- */



/* ── Boot ─────────────────────────────────────────────────── */
function bootSite() {
  if (typeof initTheme === 'function') initTheme();        // must run first — sets data-theme before paint
  if (typeof computeLiveDates === 'function') computeLiveDates(); // compute before any page script reads LIVE
  if (typeof renderSiteNav === 'function') renderSiteNav();
  if (typeof setActiveNav === 'function') setActiveNav();
  if (typeof renderQuickNav === 'function') renderQuickNav();
  if (typeof initThemeToggle === 'function') initThemeToggle();
  if (typeof initStatusDate === 'function') initStatusDate();
  if (typeof initHamburger === 'function') initHamburger();
  if (typeof initAccessControl === 'function') initAccessControl();
  if (typeof renderSiteFooter === 'function') renderSiteFooter();

  function bootInteractive() {
    if (typeof initKeyNav === 'function') initKeyNav();
    if (typeof initScroll === 'function') initScroll();
    if (typeof initReveal === 'function') initReveal();
    if (typeof initCountUp === 'function') initCountUp();
    if (typeof initTypedCaption === 'function') initTypedCaption();
    if (typeof initCursor === 'function') initCursor();
    if (typeof initLightbox === 'function') initLightbox();
    if (typeof initGlobalSearch === 'function') initGlobalSearch();
  }

  function bootEnhancements() {
    if (typeof initServiceWorker === 'function') initServiceWorker();
    if (typeof initNetworkStatusListeners === 'function') initNetworkStatusListeners();
    if (typeof initTour === 'function') initTour();
    if (typeof initTouchGestures === 'function') initTouchGestures();
    if (typeof initSkillBars === 'function') initSkillBars();
    if (typeof initScrollParallax === 'function') initScrollParallax();
    if (typeof initSwipeNav === 'function') initSwipeNav();
    if (typeof initAudioCues === 'function') initAudioCues();
    if (typeof initReadingMetrics === 'function') initReadingMetrics();
    if (typeof initFilterCountIndicators === 'function') initFilterCountIndicators();
    if (typeof initSkillRadar === 'function') initSkillRadar(false);
    if (typeof scheduleGA4 === 'function') scheduleGA4();
    else if (typeof loadGA4 === 'function') window.addEventListener('load', loadGA4);
  }

  if (window.matchMedia && window.matchMedia('(max-width: 600px)').matches) {
    setTimeout(function () {
      bootInteractive();
      setTimeout(bootEnhancements, 0);
    }, 0);
  } else {
    bootInteractive();
    bootEnhancements();
  }
}

if (window.__modulesLoadedPromise) {
  window.__modulesLoadedPromise.then(function () {
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', bootSite);
    } else {
      bootSite();
    }
  });
} else {
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', bootSite);
  } else {
    bootSite();
  }
}


function initServiceWorker() {
  if ('serviceWorker' in navigator) {
    const register = () => {
      navigator.serviceWorker.register('./sw.js').catch(err => {
        console.debug('ServiceWorker registration skipped or failed:', err);
      });
    };
    if (document.readyState === 'complete') {
      register();
    } else {
      window.addEventListener('load', register, { once: true });
    }
  }
}

function initNetworkStatusListeners() {
  window.addEventListener('online', () => {
    if (typeof showToast === 'function') showToast('Connection restored — back online');
    void syncQueuedContactMessages();
  });
  window.addEventListener('offline', () => {
    if (typeof showToast === 'function') showToast('You are currently offline');
  });

  // Retry retained submissions when the site is opened while already online.
  if (navigator.onLine) void syncQueuedContactMessages();
}

const CONTACT_QUEUE_STORAGE_KEY = 'adt_queued_contact_submissions';

function createContactQueueId() {
  if (window.crypto && typeof window.crypto.randomUUID === 'function') {
    return window.crypto.randomUUID();
  }
  return 'contact-' + Date.now() + '-' + Math.random().toString(36).slice(2);
}

async function syncQueuedContactMessages() {
  if (!navigator.onLine) return 0;
  if (window.__adtContactQueueSync) return window.__adtContactQueueSync;

  const syncPromise = (async () => {
    try {
      const raw = localStorage.getItem(CONTACT_QUEUE_STORAGE_KEY);
      if (!raw) return 0;

      const storedQueue = JSON.parse(raw);
      if (!Array.isArray(storedQueue) || storedQueue.length === 0) return 0;

      // Preserve old queue records while assigning IDs needed for safe per-item removal.
      if (!storedQueue.every((entry) =>
        entry && typeof entry === 'object' && !Array.isArray(entry) &&
        typeof entry.name === 'string' && typeof entry.email === 'string' &&
        typeof entry.message === 'string'
      )) {
        console.warn('Contact queue contains an invalid record; it was left untouched.');
        return 0;
      }

      const pending = storedQueue.map((entry) => ({
        ...entry,
        _queueId: entry._queueId || createContactQueueId(),
        _queuedAt: entry._queuedAt || new Date().toISOString(),
      }));

      // Persist IDs before attempting delivery. Do not clear the queue up front.
      localStorage.setItem(CONTACT_QUEUE_STORAGE_KEY, JSON.stringify(pending));

      let deliveredCount = 0;

      for (const entry of pending) {
        if (!navigator.onLine) break;

        try {
          if (typeof window.deliverContactMessage === 'function') {
            await window.deliverContactMessage(entry);
          } else {
            // On non-contact pages, use the verified Formspree endpoint.
            const formspreeId = (typeof SITE !== 'undefined' && SITE.formspreeId)
              ? SITE.formspreeId
              : 'mrejgjyd';
            const response = await fetch('https://formspree.io/f/' + formspreeId, {
              method: 'POST',
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: JSON.stringify({
                name: entry.name,
                email: entry.email,
                subject: entry.subject || 'Portfolio Contact',
                message: entry.message,
              }),
            });

            if (!response.ok) {
              throw new Error('Formspree returned HTTP ' + response.status + '.');
            }
          }
        } catch (deliveryError) {
          console.warn('Queued contact delivery deferred; the message remains stored.', deliveryError);
          break;
        }

        // Remove only the acknowledged item, preserving pending and newly added records.
        try {
          const latestRaw = localStorage.getItem(CONTACT_QUEUE_STORAGE_KEY) || '[]';
          const latestQueue = JSON.parse(latestRaw);
          if (!Array.isArray(latestQueue)) {
            throw new Error('Stored contact queue is not an array.');
          }

          const remaining = latestQueue.filter((candidate) => candidate._queueId !== entry._queueId);
          localStorage.setItem(CONTACT_QUEUE_STORAGE_KEY, JSON.stringify(remaining));
          deliveredCount += 1;
        } catch (storageError) {
          console.warn('A contact message was delivered, but its queue entry could not be cleared.', storageError);
          break;
        }
      }

      if (deliveredCount > 0) {
        const label = deliveredCount === 1 ? 'message' : 'messages';
        if (typeof showToast === 'function') {
          showToast(deliveredCount + ' queued contact ' + label + ' delivered.');
        }
        if (typeof playAudioCue === 'function') playAudioCue('chime');
      }

      return deliveredCount;
    } catch (error) {
      console.warn('Sync queued contact messages:', error);
      return 0;
    }
  })();

  window.__adtContactQueueSync = syncPromise;
  try {
    return await syncPromise;
  } finally {
    if (window.__adtContactQueueSync === syncPromise) {
      window.__adtContactQueueSync = null;
    }
  }
}

function queueOfflineContactMessage(formData) {
  try {
    const raw = localStorage.getItem(CONTACT_QUEUE_STORAGE_KEY);
    const list = raw ? JSON.parse(raw) : [];
    if (!Array.isArray(list)) throw new Error('Stored contact queue is not an array.');

    const entry = {
      ...formData,
      _queueId: createContactQueueId(),
      _queuedAt: new Date().toISOString(),
    };

    list.push(entry);
    localStorage.setItem(CONTACT_QUEUE_STORAGE_KEY, JSON.stringify(list));

    // Return true only after a read-back confirms that the entry was persisted.
    const persisted = JSON.parse(localStorage.getItem(CONTACT_QUEUE_STORAGE_KEY) || '[]');
    return Array.isArray(persisted) && persisted.some((item) => item._queueId === entry._queueId);
  } catch (error) {
    console.warn('Queue offline contact message:', error);
    return false;
  }
}

window.queueOfflineContactMessage = queueOfflineContactMessage;
window.syncQueuedContactMessages = syncQueuedContactMessages;
# Accent picker archive (#104)

The accent picker (gold, emerald, violet, cyan, ruby, prism) was removed from the site in #104. The design-taste house look keeps gold as the only lead accent and does not allow violet. This file keeps the removed code verbatim so the picker can be restored.

Source commit: [`4ab6696`](https://github.com/AaradhyaDT/AaradhyaDT.github.io/commit/4ab6696cec993b44ea267c17ee7164068c461f45). Every block below starts with a `---- <file> lines A-B ----` header that gives its original location at that commit.

| Section | Contents |
| --- | --- |
| Tokens (CSS) | `html[data-accent=*]` overrides for dark and light themes, plus the `--glow-violet*` tokens |
| Picker styles (CSS) | `.color-picker-*` and `.color-swatch-*` rules, and the selectors that referenced them in base, layout and print CSS |
| Picker code (JS and docs) | Nav popover markup, the accent branches of `getBrandAssets`, `applyAccent`, `cycleAccent`, `initAccent`, `initAccentPicker`, the Alt+0 handlers, boot calls, cmdk entries, and the terminal `accent`/`color`/`brand` commands, plus the doc lines that described them |

The crest artwork (`assets/images/branding/adt-{emerald,violet,cyan,ruby,titanium}.*`) stays in place. The terminal `brand` command still shows it as a gallery.

## Restore

1. Check out the source commit's copies of the listed files, or paste each block back at its recorded location: `git show 4ab6696:assets/js/modules/core.js`.
2. Re-add `initAccent()` and `initAccentPicker()` to `bootSite()` in `assets/js/script.js`.
3. Run `python scripts/build_css.py` and `python scripts/build_site.py`, then `python scripts/verify.py`.
4. Expect `design-taste` check errors for violet. Exempt them with `design-ok` comments, or drop the violet preset.

## Tokens

```css
/* ---- assets/css/modules/tokens.css lines 112-114 ---- */
  --glow-violet: #a78bfa;
  --glow-violet-a35: rgba(167, 139, 250, 0.35);
  --glow-violet-a50: rgba(167, 139, 250, 0.5);

/* ---- assets/css/modules/tokens.css lines 152-153 ---- */
  --glow-violet: #7c3aed;
  --glow-violet-a35: rgba(124, 58, 237, 0.25);

/* ---- assets/css/modules/tokens.css lines 162-244 ---- */
/* ── Dynamic Accent Color Themes ───────────────────────────── */

/* Cyber Emerald ⚡ */
html[data-accent="emerald"] {
  --accent: #10b981;
  --accent2: #3b82f6;
  --accent-a07: rgba(16, 185, 129, 0.07);
  --accent-a12: rgba(16, 185, 129, 0.12);
  --accent-a35: rgba(16, 185, 129, 0.35);
  --accent-a40: rgba(16, 185, 129, 0.4);
  --accent-a45: rgba(16, 185, 129, 0.45);
  --accent-a80: rgba(16, 185, 129, 0.8);
}

/* Electric Violet 🔮 */
html[data-accent="violet"] {
  --accent: #a855f7;
  --accent2: #ec4899;
  --accent-a07: rgba(168, 85, 247, 0.07);
  --accent-a12: rgba(168, 85, 247, 0.12);
  --accent-a35: rgba(168, 85, 247, 0.35);
  --accent-a40: rgba(168, 85, 247, 0.4);
  --accent-a45: rgba(168, 85, 247, 0.45);
  --accent-a80: rgba(168, 85, 247, 0.8);
}

/* Ocean Cyan 🌊 */
html[data-accent="cyan"] {
  --accent: #06b6d4;
  --accent2: #6366f1;
  --accent-a07: rgba(6, 182, 212, 0.07);
  --accent-a12: rgba(6, 182, 212, 0.12);
  --accent-a35: rgba(6, 182, 212, 0.35);
  --accent-a40: rgba(6, 182, 212, 0.4);
  --accent-a45: rgba(6, 182, 212, 0.45);
  --accent-a80: rgba(6, 182, 212, 0.8);
}

/* Ruby Flame 🔴 */
html[data-accent="ruby"] {
  --accent: #f43f5e;
  --accent2: #fb923c;
  --accent-a07: rgba(244, 63, 94, 0.07);
  --accent-a12: rgba(244, 63, 94, 0.12);
  --accent-a35: rgba(244, 63, 94, 0.35);
  --accent-a40: rgba(244, 63, 94, 0.4);
  --accent-a45: rgba(244, 63, 94, 0.45);
  --accent-a80: rgba(244, 63, 94, 0.8);
}

/* Midnight Prism 🌌 */
html[data-accent="prism"] {
  --accent: #cbd5e1;
  --accent2: #94a3b8;
  --accent-a07: rgba(203, 213, 225, 0.07);
  --accent-a12: rgba(203, 213, 225, 0.12);
  --accent-a35: rgba(203, 213, 225, 0.35);
  --accent-a40: rgba(203, 213, 225, 0.4);
  --accent-a45: rgba(203, 213, 225, 0.45);
  --accent-a80: rgba(203, 213, 225, 0.8);
}

/* Light theme overrides for accent presets */
html[data-theme="light"][data-accent="emerald"] {
  --accent: #059669;
  --accent2: #2563eb;
}
html[data-theme="light"][data-accent="violet"] {
  --accent: #9333ea;
  --accent2: #db2777;
}
html[data-theme="light"][data-accent="cyan"] {
  --accent: #0891b2;
  --accent2: #4f46e5;
}
html[data-theme="light"][data-accent="ruby"] {
  --accent: #e11d48;
  --accent2: #ea580c;
}
html[data-theme="light"][data-accent="prism"] {
  --accent: #475569;
  --accent2: #64748b;
}
```

## Picker styles

```css
/* ---- assets/css/modules/components.css lines 3-112 ---- */
/* ── Color Accent Picker Component ───────────────────────────── */
.color-picker-wrap {
  position: relative;
  display: inline-flex;
  align-items: center;
}

.color-picker-toggle {
  background: var(--glass-bg);
  border: 1px solid var(--glass-border);
  border-radius: 9999px;
  width: 38px;
  height: 38px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--text);
  cursor: pointer;
  transition: transform 0.2s cubic-bezier(0.34, 1.56, 0.64, 1), border-color 0.2s ease, background-color 0.2s ease;
  padding: 0;
  position: relative;
}

.color-picker-toggle:hover,
.color-picker-toggle[aria-expanded="true"] {
  border-color: var(--accent);
  background: var(--accent-a12);
  transform: scale(1.08);
}

.color-picker-toggle .picker-dot {
  width: 15px;
  height: 15px;
  border-radius: 50%;
  background: linear-gradient(135deg, var(--accent) 0%, var(--accent2) 100%);
  box-shadow: 0 0 10px var(--accent-a45);
  transition: background 0.3s ease, box-shadow 0.3s ease;
}

.color-picker-popover {
  position: absolute;
  top: calc(100% + 10px);
  right: 0;
  background: var(--surface);
  border: 1px solid var(--glass-border);
  border-radius: 16px;
  padding: 12px;
  box-shadow: 0 16px 40px rgba(0, 0, 0, 0.4);
  -webkit-backdrop-filter: blur(20px);
  backdrop-filter: blur(20px);
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 8px;
  min-width: 200px;
  z-index: 1000;
  opacity: 0;
  visibility: hidden;
  transform: translateY(-8px) scale(0.96);
  transition: opacity 0.2s cubic-bezier(0.16, 1, 0.3, 1), transform 0.2s cubic-bezier(0.16, 1, 0.3, 1), visibility 0.2s;
}

.color-picker-popover.active {
  opacity: 1;
  visibility: visible;
  transform: translateY(0) scale(1);
}

.color-swatch-btn {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 8px 6px;
  background: var(--glass-bg);
  border: 1px solid var(--line);
  border-radius: 10px;
  cursor: pointer;
  color: var(--text);
  font-size: 0.7rem;
  font-family: var(--sans);
  font-weight: 500;
  transition: border-color 0.2s ease, transform 0.2s ease, background-color 0.2s ease;
}

.color-swatch-btn:hover {
  border-color: var(--accent);
  transform: translateY(-2px);
  background: var(--accent-a07);
}

.color-swatch-btn.active {
  border-color: var(--accent);
  background: var(--accent-a12);
  box-shadow: 0 0 8px var(--accent-a35);
}

.color-swatch-circle {
  width: 20px;
  height: 20px;
  border-radius: 50%;
  border: 2px solid rgba(255, 255, 255, 0.2);
}

.color-swatch-circle.gold { background: linear-gradient(135deg, #d4a85a, #6dbfaa); }
.color-swatch-circle.emerald { background: linear-gradient(135deg, #10b981, #3b82f6); }
.color-swatch-circle.violet { background: linear-gradient(135deg, #a855f7, #ec4899); }
.color-swatch-circle.cyan { background: linear-gradient(135deg, #06b6d4, #6366f1); }
.color-swatch-circle.ruby { background: linear-gradient(135deg, #f43f5e, #fb923c); }
.color-swatch-circle.prism { background: linear-gradient(135deg, #cbd5e1, #94a3b8); }

/* ---- assets/css/modules/base.css lines 186-198 ---- */
body:has(a:hover) .cursor-ring,
body:has(button:hover) .cursor-ring,
body:has([role="button"]:hover) .cursor-ring,
body:has(.proj-filter-btn:hover) .cursor-ring,
body:has(.resume-role-btn:hover) .cursor-ring,
body:has(.theme-toggle:hover) .cursor-ring,
body:has(.color-picker-toggle:hover) .cursor-ring {
  width: 48px;
  height: 48px;
  border-color: var(--accent);
  background-color: var(--accent-a07);
  box-shadow: 0 0 16px var(--accent-a20);
}

/* ---- assets/css/modules/layout.css lines 959-964 ---- */
  #nav .theme-toggle,
  #nav .nav-search-btn,
  #nav .nav-access-btn,
  #nav .color-picker-toggle,
  #nav .nav-hamburger {
    width: 44px;

/* ---- assets/css/modules/layout.css lines 992-997 ---- */
  #nav .theme-toggle,
  #nav .nav-search-btn,
  #nav .nav-access-btn,
  #nav .color-picker-toggle,
  #nav .nav-hamburger {
    width: 34px;

/* ---- assets/css/modules/layout.css lines 1061-1066 ---- */
  #nav .theme-toggle,
  #nav .nav-search-btn,
  #nav .nav-access-btn,
  #nav .color-picker-toggle,
  #nav .nav-hamburger {
    width: 30px;

/* ---- assets/css/modules/print.css lines 65-66 ---- */
  .color-picker-wrap,
  .color-picker-popover,
```

## Picker code and doc lines

```js
/* ---- assets/js/modules/core.js lines 56-86 ---- */
        <div class="color-picker-wrap" id="colorPickerWrap">
          <button class="color-picker-toggle" id="colorPickerToggle" aria-label="Theme accents and crests" title="Theme Accents (Gold, Emerald, Violet...)" aria-haspopup="true" aria-expanded="false">
            <div class="picker-dot"></div>
          </button>
          <div class="color-picker-popover" id="colorPickerPopover" role="menu" aria-label="Color accent presets">
            <button class="color-swatch-btn active" data-accent-swatch="gold" role="menuitem" aria-label="Amber Gold">
              <div class="color-swatch-circle gold"></div>
              <span>Gold</span>
            </button>
            <button class="color-swatch-btn" data-accent-swatch="emerald" role="menuitem" aria-label="Cyber Emerald">
              <div class="color-swatch-circle emerald"></div>
              <span>Emerald</span>
            </button>
            <button class="color-swatch-btn" data-accent-swatch="violet" role="menuitem" aria-label="Electric Violet">
              <div class="color-swatch-circle violet"></div>
              <span>Violet</span>
            </button>
            <button class="color-swatch-btn" data-accent-swatch="cyan" role="menuitem" aria-label="Ocean Cyan">
              <div class="color-swatch-circle cyan"></div>
              <span>Cyan</span>
            </button>
            <button class="color-swatch-btn" data-accent-swatch="ruby" role="menuitem" aria-label="Ruby Flame">
              <div class="color-swatch-circle ruby"></div>
              <span>Ruby</span>
            </button>
            <button class="color-swatch-btn" data-accent-swatch="prism" role="menuitem" aria-label="Midnight Prism">
              <div class="color-swatch-circle prism"></div>
              <span>Prism</span>
            </button>
          </div>
        </div>

/* ---- assets/js/modules/core.js lines 316-382 ---- */
/* ── Dynamic Branding & Crest Binding ─────────────────────── */
function getBrandAssets(theme, accent) {
  const currentTheme = theme || document.documentElement.getAttribute('data-theme') || 'dark';
  const currentAccent = accent || localStorage.getItem('adt-accent') || 'gold';

  if (currentTheme === 'light') {
    return {
      crest: 'assets/images/branding/adt-parchment.webp',
      crestJpg: 'assets/images/branding/adt-parchment.jpg',
      icon: 'assets/images/branding/adt-parchment-icon-192.webp',
      favicon: 'assets/images/branding/adt-parchment-favicon.png',
      alt: 'ADT Monogram — Calligraphic Ink on Parchment'
    };
  }

  switch (currentAccent) {
    case 'emerald':
      return {
        crest: 'assets/images/branding/adt-emerald.webp',
        crestJpg: 'assets/images/branding/adt-emerald.jpg',
        icon: 'assets/images/branding/adt-emerald-icon-192.webp',
        favicon: 'assets/images/branding/adt-emerald-favicon.png',
        alt: 'ADT Monogram — Cyber Emerald & Gold'
      };
    case 'violet':
      return {
        crest: 'assets/images/branding/adt-violet.webp',
        crestJpg: 'assets/images/branding/adt-violet.jpg',
        icon: 'assets/images/branding/adt-violet-icon-192.webp',
        favicon: 'assets/images/branding/adt-violet-favicon.png',
        alt: 'ADT Monogram — Electric Violet & Copper'
      };
    case 'cyan':
      return {
        crest: 'assets/images/branding/adt-cyan.webp',
        crestJpg: 'assets/images/branding/adt-cyan.jpg',
        icon: 'assets/images/branding/adt-cyan-icon-192.webp',
        favicon: 'assets/images/branding/adt-cyan-favicon.png',
        alt: 'ADT Monogram — Electric Cyan & Neon Energy'
      };
    case 'ruby':
      return {
        crest: 'assets/images/branding/adt-ruby.webp',
        crestJpg: 'assets/images/branding/adt-ruby.jpg',
        icon: 'assets/images/branding/adt-ruby-icon-192.webp',
        favicon: 'assets/images/branding/adt-ruby-favicon.png',
        alt: 'ADT Monogram — Crimson Ruby & Polished Bronze'
      };
    case 'prism':
      return {
        crest: 'assets/images/branding/adt-titanium.webp',
        crestJpg: 'assets/images/branding/adt-titanium.jpg',
        icon: 'assets/images/branding/adt-titanium-icon-192.webp',
        favicon: 'assets/images/branding/adt-titanium-favicon.png',
        alt: 'ADT Monogram — Brushed Titanium'
      };
    case 'gold':
    default:
      return {
        crest: 'assets/images/branding/adt-gold.webp',
        crestJpg: 'assets/images/branding/adt-gold.jpg',
        icon: 'assets/images/branding/adt-gold-icon-192.webp',
        favicon: 'assets/images/branding/adt-gold-favicon.png',
        alt: 'ADT Monogram — Burnished Gold Leaf'
      };
  }
}

/* ---- assets/js/modules/core.js lines 419-423 ---- */
/* ── Theme toggle ─────────────────────────────────────────── */
function applyTheme(theme) {
  document.documentElement.setAttribute('data-theme', theme);
  syncBrandLogos(theme, localStorage.getItem('adt-accent') || 'gold');
}

/* ---- assets/js/modules/core.js lines 484-496 ---- */
    const isZeroCode = e.code === 'Digit0' || e.code === 'Numpad0' || e.keyCode === 48 || e.keyCode === 96;
    const isAltZero = e.altKey && (isZeroCode || e.key === '0');
    const isPlainZero = !e.altKey && !e.shiftKey && (isZeroCode || e.key === '0');

    if (isAltZero) {
      const now = Date.now();
      if (now - (window.__lastAccentToggle || 0) < 250) return;
      window.__lastAccentToggle = now;

      e.preventDefault();
      cycleAccent();
      return;
    }

/* ---- assets/js/modules/core.js lines 511-583 ---- */
/* ── Accent Color Theme Management ───────────────────────── */
function applyAccent(accent) {
  const validAccents = ['gold', 'emerald', 'violet', 'cyan', 'ruby', 'prism'];
  const target = validAccents.includes(accent) ? accent : 'gold';
  if (target === 'gold') {
    document.documentElement.removeAttribute('data-accent');
  } else {
    document.documentElement.setAttribute('data-accent', target);
  }
  localStorage.setItem('adt-accent', target);

  document.querySelectorAll('[data-accent-swatch]').forEach(btn => {
    if (btn.dataset.accentSwatch === target) {
      btn.classList.add('active');
    } else {
      btn.classList.remove('active');
    }
  });

  syncBrandLogos(document.documentElement.getAttribute('data-theme') || 'dark', target);
}

function cycleAccent() {
  const validAccents = ['gold', 'emerald', 'violet', 'cyan', 'ruby', 'prism'];
  const current = localStorage.getItem('adt-accent') || 'gold';
  const idx = validAccents.indexOf(current);
  const next = validAccents[(idx + 1) % validAccents.length];
  applyAccent(next);
  if (typeof triggerHapticFeedback === 'function') triggerHapticFeedback(14);
  if (typeof playAudioCue === 'function') playAudioCue('click');
  return next;
}

function initAccent() {
  const savedAccent = localStorage.getItem('adt-accent') || 'gold';
  applyAccent(savedAccent);
}

function initAccentPicker() {
  const toggleBtn = document.getElementById('colorPickerToggle');
  const popover = document.getElementById('colorPickerPopover');

  const togglePopover = (show) => {
    if (!popover || !toggleBtn) return;
    const isExpanded = show !== undefined ? show : !popover.classList.contains('active');
    popover.classList.toggle('active', isExpanded);
    toggleBtn.setAttribute('aria-expanded', isExpanded ? 'true' : 'false');
  };

  if (toggleBtn && popover) {
    toggleBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      triggerHapticFeedback(10);
      togglePopover();
    });
  }

  document.querySelectorAll('[data-accent-swatch]').forEach(btn => {
    btn.addEventListener('click', (e) => {
      e.stopPropagation();
      triggerHapticFeedback(14);
      const chosen = btn.dataset.accentSwatch;
      applyAccent(chosen);
      togglePopover(false);
    });
  });

  document.addEventListener('click', (e) => {
    if (!e.target.closest('#colorPickerWrap')) {
      togglePopover(false);
    }
  });
}

/* ---- assets/js/modules/core.js lines 1018-1019 ---- */
window.applyAccent = applyAccent;
window.cycleAccent = cycleAccent;

/* ---- assets/js/script.js lines 147-147 ---- */
  if (typeof initAccent === 'function') initAccent();       // sets data-accent before paint

/* ---- assets/js/script.js lines 153-153 ---- */
  if (typeof initAccentPicker === 'function') initAccentPicker();

/* ---- assets/js/modules/cmdk.js lines 55-60 ---- */
  { title: 'Accent Color: Amber Gold (Default 👑)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('gold')", text: 'accent color amber gold default theme' },
  { title: 'Accent Color: Cyber Emerald (⚡)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('emerald')", text: 'accent color cyber emerald green theme' },
  { title: 'Accent Color: Electric Violet (🔮)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('violet')", text: 'accent color electric violet purple theme' },
  { title: 'Accent Color: Ocean Cyan (🌊)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('cyan')", text: 'accent color ocean cyan blue theme' },
  { title: 'Accent Color: Ruby Flame (🔴)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('ruby')", text: 'accent color ruby flame red theme' },
  { title: 'Accent Color: Midnight Prism (🌌)', type: 'action', meta: 'Theme', href: "javascript:applyAccent('prism')", text: 'accent color midnight prism rainbow theme' },

/* ---- assets/js/modules/ui.js lines 462-472 ---- */
    const isPlainZero = !e.altKey && !e.shiftKey && (isZeroCode || e.key === '0');

    if (isAltZero) {
      const now = Date.now();
      if (now - (window.__lastAccentToggle || 0) < 250) return;
      window.__lastAccentToggle = now;

      e.preventDefault();
      if (typeof cycleAccent === 'function') cycleAccent();
      return;
    }

/* ---- assets/js/modules/terminal.js lines 62-62 ---- */
  <span class="term-gold">accent [name]</span> - Easter egg color themes (gold, emerald, violet, cyan, ruby, prism)<br>

/* ---- assets/js/modules/terminal.js lines 357-360 ---- */
        // 4. Theme/Accent state
        const theme = document.documentElement.getAttribute('data-theme') || 'dark';
        const accent = localStorage.getItem('adt-accent') || 'gold';
        checks.push('<span class="term-green">\u2713</span> Theme: ' + theme + ' / Accent: ' + accent);

/* ---- assets/js/modules/terminal.js lines 419-466 ---- */
        return '<span class="term-green">Color theme toggled!</span>';
      },
      accent: (arg) => {
        const val = (arg || '').toLowerCase().trim();
        const themes = ['gold', 'emerald', 'violet', 'cyan', 'ruby', 'prism'];
        if (!val) {
          const current = localStorage.getItem('adt-accent') || 'gold';
          return `<span class="term-green">▶ Available Accent Themes (Easter Egg):</span><br>` +
            themes.map(t => `  • <span class="term-gold">${t}</span>${t === current ? ' <span class="term-cyan">(active)</span>' : ''}`).join('<br>') +
            `<br><br>Type <span class="term-cyan">'accent [theme]'</span> (e.g. <span class="term-gold">accent emerald</span>, <span class="term-gold">accent violet</span>) to activate!`;
        }
        if (themes.includes(val)) {
          if (typeof applyAccent === 'function') applyAccent(val);
          return `<span class="term-green">Accent color theme updated to: <strong>${escapeHtml(val)}</strong></span>`;
        }
        return `<span class="term-gold">Unknown accent: '${escapeHtml(val)}'. Available options: ${themes.join(', ')}</span>`;
      },
      color: (arg) => COMMANDS.accent(arg),
      brand: () => {
        const theme = document.documentElement.getAttribute('data-theme') || 'dark';
        const accent = localStorage.getItem('adt-accent') || 'gold';
        return `
<span class="term-gold">╔═══════════════════════════════════════════════════════════════╗</span><br>
<span class="term-gold">║               ADT BRAND CRESTS &amp; MONOGRAM SUITE              ║</span><br>
<span class="term-gold">╚═══════════════════════════════════════════════════════════════╝</span><br><br>
<span class="term-cyan">▶ Master Creed:</span> "ENGINEERING INTELLIGENT SYSTEMS"<br>
<span class="term-green">▶ Active Theme:</span> ${escapeHtml(theme)} / <span class="term-gold">Accent:</span> ${escapeHtml(accent)}<br><br>
<span class="term-gold">● 1. Burnished Gold Leaf:</span> 24K gold foil on obsidian (Primary: <code>accent gold</code>)<br>
<span class="term-green">● 2. Cyber Emerald:</span> Crystalline jade &amp; gold filigree (Hardware/Robotics: <code>accent emerald</code>)<br>
<span class="term-violet">● 3. Electric Violet:</span> Amethyst crystal &amp; copper bevel (AI/ML &amp; Vault: <code>accent violet</code>)<br>
<span class="term-cyan">● 4. Electric Cyan:</span> High-voltage cyan &amp; neon flux (Systems Engineering: <code>accent cyan</code>)<br>
<span class="term-red">● 5. Crimson Ruby:</span> Faceted ruby crystal &amp; rose gold (Autonomous Robotics: <code>accent ruby</code>)<br>
<span class="term-cyan">● 6. Brushed Titanium:</span> High-relief steel systems crest (Foundational: <code>accent prism</code>)<br>
<span class="term-gold">● 7. Calligraphic Ink:</span> Sumi ink on handmade parchment (Light Mode: <code>theme</code>)<br><br>
<div class="term-brand-gallery" aria-label="ADT logo variants">
  <img src="assets/images/branding/adt-gold.webp" width="96" height="60" loading="lazy" alt="Gold Crest" />
  <img src="assets/images/branding/adt-emerald.webp" width="96" height="60" loading="lazy" alt="Emerald Crest" />
  <img src="assets/images/branding/adt-violet.webp" width="96" height="60" loading="lazy" alt="Violet Crest" />
  <img src="assets/images/branding/adt-cyan.webp" width="96" height="60" loading="lazy" alt="Cyan Crest" />
  <img src="assets/images/branding/adt-ruby.webp" width="96" height="60" loading="lazy" alt="Ruby Crest" />
  <img src="assets/images/branding/adt-titanium.webp" width="96" height="60" loading="lazy" alt="Titanium Crest" />
  <img src="assets/images/branding/adt-parchment.webp" width="96" height="60" loading="lazy" alt="Parchment Crest" />
</div>
<span class="term-muted">Type 'accent [theme]' to switch accents and bind logos live across the entire interface!</span>
`;
      },
      logo: () => COMMANDS.brand(),
      crests: () => COMMANDS.brand(),

/* ---- assets/js/modules/terminal.js lines 581-582 ---- */
            accent: ['gold', 'emerald', 'violet', 'cyan', 'ruby', 'prism'],
            color: ['gold', 'emerald', 'violet', 'cyan', 'ruby', 'prism']

/* ---- docs/INTERACTIONS_AND_KEYMAP.md lines 15-15 ---- */
| `Alt+0` | Cycle color theme accent (250 ms debounce) | `initKeyNav()` → `cycleAccent()` |

/* ---- README.md lines 185-185 ---- */
- `accent [theme]`: Easter egg color theme switcher (gold, emerald, violet, cyan, ruby, prism).
```

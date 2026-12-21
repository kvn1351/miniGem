// Runs in a private WKContentWorld for the main miniGem window.
// No native functions are exposed to the page.
(() => {
  if (location.origin !== 'https://gemini.google.com') return;
  if (globalThis.__miniGemBridgeInstalled) return;
  globalThis.__miniGemBridgeInstalled = true;

  const isChat = () => /^\/(?:u\/\d+\/)?(?:$|app(?:\/|$))/.test(location.pathname);
  const compactLayout = matchMedia(`(max-width: ${compactWidth}px)`);
  const editor = () => document.querySelector('rich-textarea [contenteditable="true"], .ql-editor[contenteditable="true"], [aria-label="Enter a prompt for Gemini"]');
  const previews = () => document.querySelectorAll('uploader-file-preview');
  const signIn = () => [...document.querySelectorAll('a[href], button')]
    .find(control => !control.closest('message-content') && control.getClientRects().length && (
      (control.hostname === 'accounts.google.com' && /^\/(?:ServiceLogin|InteractiveLogin|v\d\/signin)(?:\/|$)/.test(control.pathname))
      || /^sign in(?: to google| with google)?$/i.test((control.getAttribute('aria-label') || control.textContent).trim())
    ));
  const imageInput = () => document.querySelector('input[type="file"][accept*="image/"]:not([capture]):enabled')
    || document.querySelector('input[type="file"][accept*=".png"]:enabled');
  const wait = async (find, timeout = 15000) => {
    const end = Date.now() + timeout;
    do {
      const result = find();
      if (result) return result;
      await new Promise(resolve => setTimeout(resolve, 100));
    } while (Date.now() < end);
  };
  let attaching = false;

  // --- Native macOS Translucent Glass Sidebar (geometry-driven for all Gemini UI versions) ---
  const sidebarStyle = document.createElement('style');
  sidebarStyle.id = 'minigem-macos-glass-sidebar';
  sidebarStyle.textContent = `
    /* Prevent accidental horizontal page swipe/rubber-banding of the whole UI */
    html, body {
      overscroll-behavior-x: none !important;
    }

    @media (width > ${compactWidth}px) {
    /* The compact window uses Gemini's own mobile drawer, not the desktop glass sidebar. */

    html.minigem-glass-active,
    html.minigem-glass-active body,
    html.minigem-glass-active [data-minigem-shell="1"],
    html.minigem-glass-active [data-minigem-sidebar="1"],
    html.minigem-glass-active [data-minigem-glass-clear="1"],
    html.minigem-glass-active [data-minigem-gradient-clear="1"] {
      background: transparent !important;
      background-color: transparent !important;
      background-image: none !important;
      box-shadow: none !important;
    }

    /* Main chat canvas paints its own opaque surface + hairline border in the exact same WebKit compositor frame */
    html.minigem-glass-active [data-minigem-main-pane="1"] {
      background-color: var(--minigem-main-surface, var(--gem-sys-color--surface, #ffffff)) !important;
      border-left: 1px solid var(--minigem-divider-color, rgba(128, 128, 128, 0.18)) !important;
      box-sizing: border-box !important;
    }

    /* Remove opaque linear-gradient scroll fade strips drawn by pseudo-elements inside the glass sidebar */
    [data-minigem-sidebar="1"] *::before,
    [data-minigem-sidebar="1"] *::after {
      background-image: none !important;
      box-shadow: none !important;
    }

    /* Clear macOS traffic lights + theme button cleanly above the Gemini sidebar header */
    [data-minigem-sidebar="1"] {
      margin-top: 38px !important;
      height: calc(100% - 38px) !important;
      max-height: calc(100vh - 38px) !important;
      box-sizing: border-box !important;
      border-right-color: transparent !important;
    }

    /* Native macOS sidebar feel: prevent accidental text selection/dragging in sidebar (preserve inline rename inputs) */
    [data-minigem-sidebar="1"],
    [data-minigem-sidebar="1"] * {
      user-select: none !important;
      -webkit-user-select: none !important;
      -webkit-user-drag: none !important;
    }
    [data-minigem-sidebar="1"] input,
    [data-minigem-sidebar="1"] textarea,
    [data-minigem-sidebar="1"] [contenteditable="true"] {
      user-select: text !important;
      -webkit-user-select: text !important;
    }

    /* Hide redundant hover tooltip pills (Material, GDS/Luminous, CDK, Popover) while hovering sidebar items */
    html:has([data-minigem-sidebar="1"]:hover) .cdk-overlay-pane.mat-mdc-tooltip-panel,
    html:has([data-minigem-sidebar="1"]:hover) mat-tooltip-component,
    html:has([data-minigem-sidebar="1"]:hover) [role="tooltip"],
    html:has([data-minigem-sidebar="1"]:hover) gem-tooltip,
    html:has([data-minigem-sidebar="1"]:hover) gds-tooltip,
    html:has([data-minigem-sidebar="1"]:hover) [popover="hint"],
    html:has([data-minigem-sidebar="1"]:hover) .cdk-overlay-pane:not(:has(button, a, input, [role="button"], [role="menu"], [role="menuitem"], [role="dialog"], [role="listbox"], [role="option"], [role="switch"], [role="checkbox"], [role="radio"], [tabindex="0"], gem-menu, gem-menu-item, .mat-mdc-menu-panel)),
    html:has([data-minigem-sidebar="1"]:hover) [popover]:popover-open:not(:has(button, a, input, [role="button"], [role="menu"], [role="menuitem"], [role="dialog"], [role="listbox"], [role="option"], [role="switch"], [role="checkbox"], [role="radio"], [tabindex="0"], gem-menu, gem-menu-item)),
    [data-minigem-sidebar="1"] [role="tooltip"],
    [data-minigem-sidebar="1"] gem-tooltip,
    [data-minigem-sidebar="1"] gds-tooltip {
      display: none !important;
      opacity: 0 !important;
      visibility: hidden !important;
      pointer-events: none !important;
    }

    /* Keep Gemini's fixed top-left brand logo aligned on the same row as the shifted search & sidebar toggle buttons */
    [data-minigem-logo="1"] {
      transform: translateY(38px) !important;
    }

    /* Liquid Glass styling for compact Settings/More popovers
       (leaves gem-menu, mat-mdc-menu-panel, at-mentions, and luminous-hover-card to gemini-refined) */
    [data-minigem-glass-popover="1"] {
      background: var(--minigem-popover-bg, rgba(255, 255, 255, 0.76)) !important;
      background-color: var(--minigem-popover-bg, rgba(255, 255, 255, 0.76)) !important;
      backdrop-filter: blur(22px) saturate(175%) !important;
      -webkit-backdrop-filter: blur(22px) saturate(175%) !important;
      box-shadow: var(--minigem-popover-shadow, 0 12px 32px rgba(0, 0, 0, 0.14), inset 0 1px 0 rgba(255, 255, 255, 0.85), inset 0 0 0 1px rgba(255, 255, 255, 0.50)) !important;
    }
    [data-minigem-popover-inner="1"] {
      background: transparent !important;
      background-color: transparent !important;
    }

    /* Static top nav (New chat, Library, Images, Scheduled, Customise, More) + ONE unified scrollable area for Notebooks + All */
    [data-minigem-static-host="1"] {
      display: flex !important;
      flex-direction: column !important;
      flex: 1 1 auto !important;
      overflow: hidden !important;
      min-height: 0 !important;
      height: auto !important;
      max-height: none !important;
    }
    [data-minigem-static-item="1"] {
      flex: 0 0 auto !important;
    }
    [data-minigem-unified-scroll="1"] {
      flex: 1 1 auto !important;
      min-height: 0 !important;
      max-height: none !important;
      margin-bottom: 0 !important;
      padding-bottom: 6px !important;
      overflow-y: auto !important;
      overflow-x: hidden !important;
      scrollbar-width: none !important;
    }
    [data-minigem-sidebar="1"] ::-webkit-scrollbar,
    [data-minigem-unified-scroll="1"]::-webkit-scrollbar {
      display: none !important;
      width: 0 !important;
      height: 0 !important;
    }
    #minigem-sidebar-scrollbar {
      position: fixed;
      width: 5px;
      border-radius: 999px;
      background-color: var(--minigem-scrollbar-thumb, rgba(0, 0, 0, 0.42));
      opacity: 0;
      pointer-events: none;
      z-index: 2147482999;
      transition: opacity 220ms ease, background-color 120ms ease;
      will-change: transform, opacity;
    }
    #minigem-sidebar-scrollbar.visible {
      opacity: 1;
      transition: opacity 70ms ease, background-color 120ms ease;
    }
    [data-minigem-unified-scroll="1"] > * {
      flex: 0 0 auto !important;
      overflow: visible !important;
      height: auto !important;
      max-height: none !important;
    }
    [data-minigem-unified-scroll="1"] [data-minigem-unscroll="1"] {
      overflow: visible !important;
      height: auto !important;
      max-height: none !important;
    }

    /* Resizable sidebar width override (applied only when expanded) */
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] {
      width: var(--minigem-sidebar-width) !important;
      min-width: var(--minigem-sidebar-width) !important;
      max-width: var(--minigem-sidebar-width) !important;
      flex: 0 0 var(--minigem-sidebar-width) !important;
      overflow-x: hidden !important;
    }
    /* Keep sidebar columns fluid without ever affecting popovers/menus mounted inside the sidebar */
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] [data-minigem-sidebar-fill="1"],
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] [data-minigem-static-host="1"],
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] [data-minigem-unified-scroll="1"] {
      width: 100% !important;
      min-width: 0 !important;
      max-width: 100% !important;
      box-sizing: border-box !important;
    }
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] [data-minigem-sidebar-inset="1"]:not([data-minigem-sidebar-row="1"]) {
      width: 100% !important;
      min-width: 0 !important;
      max-width: 100% !important;
      box-sizing: border-box !important;
    }
    /* Keep inset sidebar buttons/rows cleanly inside symmetric 12px left & right margins at ALL sidebar widths */
    [data-minigem-sidebar="1"] [data-minigem-sidebar-row="1"],
    [data-minigem-sidebar="1"][data-minigem-custom-width="1"] [data-minigem-sidebar-row="1"] {
      min-width: 0 !important;
      max-width: calc(var(--minigem-live-sidebar-w, 280px) - 24px) !important;
      box-sizing: border-box !important;
    }
    [data-minigem-sidebar="1"] [data-minigem-sidebar-row="1"] > :not([popover]):not([role="menu"]):not([role="dialog"]):not(gem-menu) {
      max-width: 100% !important;
      box-sizing: border-box !important;
    }
    [data-minigem-pane-offset="1"] {
      margin-left: var(--minigem-sidebar-width) !important;
    }
    [data-minigem-grid="1"] {
      grid-template-columns: var(--minigem-sidebar-width) minmax(0, 1fr) !important;
    }

    /* Native-feeling invisible drag grip along the sidebar right edge (stays below menus/popovers) */
    #minigem-sidebar-resizer {
      position: fixed;
      top: 0;
      bottom: 0;
      width: 9px;
      margin-left: -4px;
      z-index: 100;
      cursor: col-resize;
      background: transparent;
      display: none;
      touch-action: none;
    }
    html:has(bard-sidenav[data-minigem-sidebar]:not(.sidenav-open)) #minigem-sidebar-resizer {
      display: none !important;
    }
    /* Gemini uses a resize cursor on the rail even without miniGem's grip. */
    [data-minigem-sidebar] .rail .sidenav-with-history-container.collapsed {
      cursor: auto !important;
    }
    #minigem-sidebar-resizer::after {
      content: '';
      position: absolute;
      top: 0;
      bottom: 0;
      left: 4px;
      width: 2px;
      background: transparent;
      transition: background-color 120ms ease;
    }
    #minigem-sidebar-resizer:hover::after,
    #minigem-sidebar-resizer.dragging::after {
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 24%, transparent);
    }
    html.minigem-resizing,
    html.minigem-resizing * {
      cursor: col-resize !important;
      user-select: none !important;
      -webkit-user-select: none !important;
      transition: none !important;
    }
    html.minigem-resizing body > *:not(#minigem-sidebar-resizer) {
      pointer-events: none !important;
    }
    html.minigem-resizing [data-minigem-main-pane="1"] * {
      backdrop-filter: none !important;
      -webkit-backdrop-filter: none !important;
    }

    /* Soft macOS-style translucent hover states inside the glass sidebar */
    [data-minigem-sidebar="1"] a:hover,
    [data-minigem-sidebar="1"] [role="listitem"]:hover,
    [data-minigem-sidebar="1"] .conversation:hover {
      backdrop-filter: none !important;
    }

    /* Keep any full-screen lightbox root cleanly sized when clearing macOS traffic lights */
    [data-minigem-lightbox-header="1"] {
      box-sizing: border-box !important;
    }

    /* Compact macOS-scale typography for the sidebar footer profile name & plan label */
    [data-minigem-profile-name="1"] {
      font-size: 13.5px !important;
      line-height: 17px !important;
    }
    [data-minigem-profile-sub="1"] {
      font-size: 11.5px !important;
      line-height: 14px !important;
    }

    /* Fix stray top-left bullet dot: ensure ul li establishes the positioning context for gemini-refined's ::before bullet */
    message-content .markdown-main-panel ul li {
      position: relative !important;
    }

    /* When sidebar is collapsed/hidden, offset top-left controls past macOS traffic lights */
    html.minigem-sidebar-hidden top-bar-actions .left-section,
    html.minigem-sidebar-hidden .top-bar-actions .left-section,
    html.minigem-sidebar-hidden bard-mode-switcher,
    html.minigem-sidebar-hidden .mobile-controls {
      padding-left: 72px !important;
    }
    }
  `;
  (document.head || document.documentElement).appendChild(sidebarStyle);

  const parseRGBA = (str) => {
    if (!str || str === 'transparent') return null;
    const trimmed = str.trim();
    const m = trimmed.match(/^rgba?\(\s*([\d.]+)\s*[, ]\s*([\d.]+)\s*[, ]\s*([\d.]+)(?:\s*[,/]\s*([\d.]+))?\s*\)$/i);
    if (m) {
      return {
        r: Number(m[1]),
        g: Number(m[2]),
        b: Number(m[3]),
        a: m[4] === undefined ? 1 : Number(m[4]),
      };
    }
    const hex = trimmed.match(/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
    if (hex) {
      const h = hex[1];
      if (h.length === 3) {
        return {
          r: parseInt(h[0] + h[0], 16),
          g: parseInt(h[1] + h[1], 16),
          b: parseInt(h[2] + h[2], 16),
          a: 1,
        };
      }
      return {
        r: parseInt(h.slice(0, 2), 16),
        g: parseInt(h.slice(2, 4), 16),
        b: parseInt(h.slice(4, 6), 16),
        a: h.length === 8 ? parseInt(h.slice(6, 8), 16) / 255 : 1,
      };
    }
    return null;
  };

  // Detect the full-height left sidebar container purely by layout geometry (resilient to Gemini DOM changes)
  const findSidebarElement = () => {
    const vh = window.innerHeight;
    const vw = window.innerWidth;
    if (vh < 200 || vw < 320) return null;

    const sampleYs = [Math.round(vh * 0.25), Math.round(vh * 0.5), Math.round(vh * 0.75)];
    const hitCounts = new Map();

    for (const y of sampleYs) {
      const stack = document.elementsFromPoint(24, y);
      for (const el of stack) {
        if (el === document.documentElement || el === document.body) continue;
        const r = el.getBoundingClientRect();
        if (r.left <= 4 && r.top <= 56 && r.height >= vh * 0.65 && r.width >= 52 && r.width <= Math.min(520, vw * 0.5)) {
          hitCounts.set(el, (hitCounts.get(el) || 0) + 1);
        }
      }
    }

    // Choose the outermost full-height left sidebar element
    let best = null;
    for (const [el, hits] of hitCounts.entries()) {
      if (hits < 2) continue;
      if (!best || el.contains(best)) {
        best = el;
      }
    }
    return best;
  };

  let cachedTheme = null;
  const readThemeSurfaceColor = (force = false) => {
    if (!force && cachedTheme) return cachedTheme;
    const isDark = document.body?.classList.contains('dark-theme')
      || document.documentElement.classList.contains('dark-theme')
      || document.body?.getAttribute('data-theme') === 'dark'
      || document.documentElement.style.colorScheme === 'dark'
      || (document.documentElement.style.colorScheme !== 'light'
          && window.matchMedia?.('(prefers-color-scheme: dark)')?.matches);

    // Read Gemini's stable theme surface token directly without mutating the DOM
    if (document.body) {
      const token = getComputedStyle(document.body).getPropertyValue('--gem-sys-color--surface').trim()
        || getComputedStyle(document.documentElement).getPropertyValue('--gem-sys-color--surface').trim();
      const parsed = parseRGBA(token);
      if (parsed) {
        const lum = 0.299 * parsed.r + 0.587 * parsed.g + 0.114 * parsed.b;
        cachedTheme = { surface: parsed, isDark: lum < 128 };
        return cachedTheme;
      }
    }
    cachedTheme = {
      surface: isDark ? { r: 19, g: 19, b: 20, a: 1 } : { r: 255, g: 255, b: 255, a: 1 },
      isDark: Boolean(isDark),
    };
    return cachedTheme;
  };

  let activeSidebar = null;
  let activeMainPane = null;
  let activeGridParent = null;
  let activeLogo = null;
  let activePaneOffset = null;
  let finishSidebarResize = null;
  let sidebarToggleUntil = 0;
  let savedSidebarWidth = null;
  let taggedFluidNodes = new WeakSet();
  let clearedCheckedNodes = new WeakSet();
  let unscrollCheckedNodes = new WeakSet();
  try {
    const rawW = Number(localStorage.getItem('minigem:sidebarWidth'));
    if (Number.isFinite(rawW) && rawW >= 200 && rawW <= 520) savedSidebarWidth = Math.round(rawW);
  } catch (_) {}

  const findMainPaneElement = (sidebar) => {
    if (!sidebar) return null;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const sr = sidebar.getBoundingClientRect();

    // Walk up 0..2 levels looking for the sibling right-hand chat pane
    let node = sidebar;
    for (let depth = 0; depth < 3 && node && node.parentElement; depth++) {
      for (const sib of node.parentElement.children) {
        if (sib === node || sib.id === 'minigem-sidebar-resizer') continue;
        const r = sib.getBoundingClientRect();
        if (r.left >= sr.right - 10 && r.width >= vw * 0.4 && r.height >= vh * 0.65) {
          return sib;
        }
      }
      node = node.parentElement;
    }

    // Fallback: geometry probe to the right of the sidebar
    const probeX = Math.min(vw - 24, Math.max(sr.right + 48, Math.round(vw * 0.6)));
    let best = null;
    for (const el of document.elementsFromPoint(probeX, Math.round(vh * 0.5))) {
      if (el === document.documentElement || el === document.body) continue;
      if (el === sidebar || el.contains(sidebar) || sidebar.contains(el)) continue;
      const r = el.getBoundingClientRect();
      if (r.left >= sr.right - 10 && r.width >= vw * 0.4 && r.height >= vh * 0.65) {
        if (!best || el.contains(best)) best = el;
      }
    }
    return best;
  };

  const SIDEBAR_MIN_W = 210;
  const SIDEBAR_MAX_W = 340;
  const clampSidebarWidth = (w) => {
    const maxW = Math.max(SIDEBAR_MIN_W, Math.min(SIDEBAR_MAX_W, Math.floor(window.innerWidth * 0.32)));
    return Math.round(Math.min(maxW, Math.max(SIDEBAR_MIN_W, w)));
  };
  if (savedSidebarWidth !== null) {
    savedSidebarWidth = Math.min(SIDEBAR_MAX_W, Math.max(SIDEBAR_MIN_W, savedSidebarWidth));
  }

  let resizerEl = null;
  const canResizeSidebar = () => !compactLayout.matches && Date.now() >= sidebarToggleUntil
    && activeSidebar?.isConnected && !isSidebarCollapsed(activeSidebar);
  const ensureResizer = () => {
    if (resizerEl && resizerEl.isConnected) return resizerEl;
    if (!document.body) return null;
    resizerEl = document.createElement('div');
    resizerEl.id = 'minigem-sidebar-resizer';

    resizerEl.addEventListener('pointerdown', (event) => {
      if (event.button !== 0 || finishSidebarResize || !canResizeSidebar()) return;
      event.preventDefault();
      event.stopPropagation();
      try { resizerEl.setPointerCapture(event.pointerId); } catch (_) {}

      const startW = clampSidebarWidth(activeSidebar.getBoundingClientRect().width);
      prepareCustomSidebarWidth(activeSidebar, startW);

      resizerEl.classList.add('dragging');
      document.documentElement.classList.add('minigem-resizing');

      let pendingW = startW;
      let dragRaf = 0;

      const flushDrag = () => {
        dragRaf = 0;
        const w = pendingW;
        // Pure CSS-variable update inside WebKit's own frame—zero AppKit IPC, zero forced reflow, zero tearing
        document.documentElement.style.setProperty('--minigem-sidebar-width', `${w}px`);
        document.documentElement.style.setProperty('--minigem-live-sidebar-w', `${w}px`);
        resizerEl.style.left = `${w}px`;
      };

      const onMove = (e) => {
        if (e.pointerId !== event.pointerId) return;
        pendingW = clampSidebarWidth(e.clientX);
        if (!dragRaf) dragRaf = requestAnimationFrame(flushDrag);
      };

      const finish = (save) => {
        if (dragRaf) {
          cancelAnimationFrame(dragRaf);
          dragRaf = 0;
        }
        finishSidebarResize = null;
        resizerEl?.classList.remove('dragging');
        document.documentElement.classList.remove('minigem-resizing');
        try { resizerEl.releasePointerCapture(event.pointerId); } catch (_) {}
        resizerEl?.removeEventListener('pointermove', onMove);
        resizerEl?.removeEventListener('pointerup', onUp);
        resizerEl?.removeEventListener('pointercancel', onUp);
        resizerEl.removeEventListener('lostpointercapture', onUp);
        if (save) {
          savedSidebarWidth = pendingW;
          try { localStorage.setItem('minigem:sidebarWidth', String(savedSidebarWidth)); } catch (_) {}
        } else {
          clearCustomSidebarWidth();
        }
        scheduleLayout();
      };
      const onUp = (e) => {
        if (e.pointerId === event.pointerId && finishSidebarResize) {
          finish(e.type === 'pointerup' && canResizeSidebar());
        }
      };
      finishSidebarResize = finish;

      resizerEl.addEventListener('pointermove', onMove);
      resizerEl.addEventListener('pointerup', onUp);
      resizerEl.addEventListener('pointercancel', onUp);
      resizerEl.addEventListener('lostpointercapture', onUp);
    });

    resizerEl.addEventListener('dblclick', (event) => {
      if (!canResizeSidebar()) return;
      event.preventDefault();
      event.stopPropagation();
      savedSidebarWidth = null;
      try { localStorage.removeItem('minigem:sidebarWidth'); } catch (_) {}
      clearCustomSidebarWidth();
      applyGlassSidebar();
    }, true);

    document.body.appendChild(resizerEl);
    return resizerEl;
  };

  const updateResizerPosition = (sidebarWidth) => {
    if (sidebarWidth >= 140 && Date.now() >= sidebarToggleUntil) {
      const el = ensureResizer();
      if (el) {
        el.style.left = `${sidebarWidth}px`;
        el.style.display = 'block';
      }
    } else if (resizerEl) {
      resizerEl.style.display = 'none';
    }
  };

  const clearCustomSidebarWidth = () => {
    document.documentElement.style.removeProperty('--minigem-sidebar-width');
    document.querySelectorAll('[data-minigem-custom-width="1"]').forEach(el => el.removeAttribute('data-minigem-custom-width'));
    document.querySelectorAll('[data-minigem-sidebar-fill="1"]').forEach(el => el.removeAttribute('data-minigem-sidebar-fill'));
    document.querySelectorAll('[data-minigem-sidebar-inset="1"]').forEach(el => el.removeAttribute('data-minigem-sidebar-inset'));
    document.querySelectorAll('[data-minigem-sidebar-row="1"]').forEach(el => el.removeAttribute('data-minigem-sidebar-row'));
    taggedFluidNodes = new WeakSet();
    if (activePaneOffset) {
      activePaneOffset.removeAttribute('data-minigem-pane-offset');
      activePaneOffset = null;
    }
    if (activeGridParent) {
      activeGridParent.removeAttribute('data-minigem-grid');
      activeGridParent = null;
    }
  };

  const tagSidebarFluidChildren = (sidebar) => {
    const prevRect = sidebar.getBoundingClientRect();
    const prevW = prevRect.width;
    if (prevW < 140) return;

    const isInsideOverlay = (el) => Boolean(el.closest('[popover], [role="menu"], [role="dialog"], .cdk-overlay-pane, gem-menu'));

    for (const child of sidebar.querySelectorAll('*')) {
      if (taggedFluidNodes.has(child)) continue;
      if (isInsideOverlay(child)) {
        taggedFluidNodes.add(child);
        continue;
      }
      if (child.hasAttribute('data-minigem-sidebar-fill')
        || child.hasAttribute('data-minigem-sidebar-inset')
        || child.hasAttribute('data-minigem-sidebar-row')) {
        taggedFluidNodes.add(child);
        continue;
      }
      const tag = child.tagName;
      if (tag === 'SVG' || tag === 'PATH' || tag === 'IMG' || tag === 'MAT-ICON') {
        taggedFluidNodes.add(child);
        continue;
      }
      const cr = child.getBoundingClientRect();
      if (cr.width === 0 && cr.height === 0) continue; // Not laid out yet; revisit once hydrated
      taggedFluidNodes.add(child);
      if (cr.width < 110) continue;

      const isInteractiveRow = child.matches('a, button, [role="listitem"], [role="button"], .conversation, .side-nav-action-button');
      if (isInteractiveRow && cr.height >= 24 && cr.height <= 64) {
        // ONLY for conversation/notebook pill rows that share a compact single-row parent with a sibling ⋮ overflow button:
        // constrain the PARENT row so ⋮ stays inside the hover pill.
        // Never constrain full-bleed headers ("All ▽") or footer rows ("Profile ⚙️", "Location ↻").
        const parent = child.parentElement;
        if (parent && parent !== sidebar && !isInsideOverlay(parent)) {
          const pr = parent.getBoundingClientRect();
          const siblingBtns = [...parent.querySelectorAll('button, gem-icon-button, [role="button"]')]
            .filter(b => b !== child && !child.contains(b));
          if (pr.height >= 24 && pr.height <= 64 && siblingBtns.length > 0) {
            const hasAvatar = Boolean(parent.querySelector('img'));
            const isHeaderOrFooterAction = hasAvatar || siblingBtns.some((b) => {
              const label = `${b.getAttribute('aria-label') || ''} ${b.getAttribute('mattooltip') || ''} ${b.textContent || ''}`.toLowerCase();
              return /\b(filter|settings|refresh|update|location|help|search|collapse)\b/.test(label);
            });
            const parentLeft = Math.round(pr.left - prevRect.left);
            if (!isHeaderOrFooterAction && parentLeft > 4) {
              parent.removeAttribute('data-minigem-sidebar-inset');
              parent.removeAttribute('data-minigem-sidebar-fill');
              parent.setAttribute('data-minigem-sidebar-row', '1');
            } else {
              parent.removeAttribute('data-minigem-sidebar-row');
              const pcs = getComputedStyle(parent);
              if (parseFloat(pcs.marginLeft || '0') <= 2 && parseFloat(pcs.marginRight || '0') <= 2) {
                parent.setAttribute('data-minigem-sidebar-fill', '1');
              }
            }
            continue;
          }
        }
        // Skip if an ancestor row container is already constrained
        if (child.parentElement?.closest?.('[data-minigem-sidebar-row="1"]')) continue;
        const childLeft = Math.round(cr.left - prevRect.left);
        if (childLeft > 4) {
          // If this button is wrapped in one or more tight single-control pill wrappers (e.g., "More" host wrapper),
          // constrain the OUTERMOST tight wrapper so outer and inner pills have identical width (no double pill edge).
          let target = child;
          let wrap = child.parentElement;
          while (wrap && wrap !== sidebar && !isInsideOverlay(wrap)) {
            const wr = wrap.getBoundingClientRect();
            if (wr.height < 24 || wr.height > 64 || Math.abs(wr.height - cr.height) > 12) break;
            const wrapLeft = Math.round(wr.left - prevRect.left);
            if (wrapLeft <= 4) break;
            const otherControls = [...wrap.querySelectorAll('a, button, [role="button"], [role="listitem"]')]
              .filter(el => !isInsideOverlay(el) && el !== child && !child.contains(el));
            if (otherControls.length > 0) break;
            target.removeAttribute('data-minigem-sidebar-inset');
            target.removeAttribute('data-minigem-sidebar-fill');
            target.removeAttribute('data-minigem-sidebar-row');
            target = wrap;
            wrap = wrap.parentElement;
          }
          target.removeAttribute('data-minigem-sidebar-inset');
          target.removeAttribute('data-minigem-sidebar-fill');
          target.setAttribute('data-minigem-sidebar-row', '1');
        }
        continue;
      }

      const leftInset = cr.left - prevRect.left;
      if (leftInset <= 2 && cr.width >= prevW - 4 && cr.width <= prevW + 4) {
        child.setAttribute('data-minigem-sidebar-fill', '1');
      } else if (leftInset <= 14 && cr.width >= prevW - 48 && cr.width <= prevW + 4) {
        const ccs = getComputedStyle(child);
        if (parseFloat(ccs.marginLeft || '0') <= 2 && parseFloat(ccs.marginRight || '0') <= 2) {
          child.setAttribute('data-minigem-sidebar-inset', '1');
        }
      }
    }

    // Compact profile name & tier subtitle next to the bottom-left sidebar avatar,
    // and ensure the profile+settings footer row spans the full sidebar width without extra right inset.
    const vh = window.innerHeight;
    for (const img of sidebar.querySelectorAll('img')) {
      const ir = img.getBoundingClientRect();
      if (ir.top < vh * 0.65 || ir.width < 18 || ir.width > 52) continue;
      let row = img.parentElement;
      while (row && row !== sidebar && row.getBoundingClientRect().height <= 76 && row.getBoundingClientRect().width < prevW * 0.6) {
        row = row.parentElement;
      }
      if (!row || row === sidebar) continue;
      // Walk up through compact footer wrappers: never constrain the profile+settings row with data-minigem-sidebar-row,
      // and ensure full-row wrappers (no horizontal sibling beside them) fill the sidebar width cleanly.
      let wrap = row;
      while (wrap && wrap !== sidebar && wrap.getBoundingClientRect().height <= 88) {
        wrap.removeAttribute('data-minigem-sidebar-row');
        const wr = wrap.getBoundingClientRect();
        const sibs = wrap.parentElement ? [...wrap.parentElement.children] : [];
        const hasHorizontalSibling = sibs.some((s) => {
          if (s === wrap) return false;
          const sr = s.getBoundingClientRect();
          return sr.width > 4 && sr.height > 4 && Math.abs(sr.top - wr.top) < Math.max(wr.height, sr.height) * 0.6;
        });
        if (!hasHorizontalSibling) {
          const wcs = getComputedStyle(wrap);
          if (parseFloat(wcs.marginLeft || '0') <= 2 && parseFloat(wcs.marginRight || '0') <= 2) {
            wrap.setAttribute('data-minigem-sidebar-fill', '1');
          }
        }
        wrap = wrap.parentElement;
      }
      if (!sidebar.querySelector('[data-minigem-profile-name="1"]')) {
        const textNodes = [...row.querySelectorAll('span, div, p')].filter((el) => {
          if (el.children.length > 0 || el.closest('button, mat-icon, svg')) return false;
          const t = (el.textContent || '').trim();
          return t.length >= 2 && el.getBoundingClientRect().height > 0;
        });
        if (textNodes.length >= 1) {
          textNodes[0].setAttribute('data-minigem-profile-name', '1');
          for (let i = 1; i < textNodes.length; i++) {
            textNodes[i].setAttribute('data-minigem-profile-sub', '1');
          }
        }
      }
      break;
    }
  };

  const prepareCustomSidebarWidth = (sidebar, width) => {
    const clamped = clampSidebarWidth(width);
    if (!sidebar.hasAttribute('data-minigem-custom-width')) {
      const prevRect = sidebar.getBoundingClientRect();
      const prevW = prevRect.width;
      tagSidebarFluidChildren(sidebar);
      if (prevW >= 140) {
        // If parent uses CSS Grid, resize the first column track directly
        const parent = sidebar.parentElement;
        if (parent && getComputedStyle(parent).display.includes('grid')) {
          activeGridParent = parent;
          parent.setAttribute('data-minigem-grid', '1');
        }
        // If a sibling content container offsets itself via margin-left (e.g., mat-drawer-content), keep it synced
        const sibling = sidebar.nextElementSibling;
        if (sibling) {
          const ml = parseFloat(getComputedStyle(sibling).marginLeft || '0');
          if (Math.abs(ml - prevW) < 16 && ml >= 140) {
            activePaneOffset = sibling;
            sibling.setAttribute('data-minigem-pane-offset', '1');
          }
        }
      }
      sidebar.setAttribute('data-minigem-custom-width', '1');
    } else {
      tagSidebarFluidChildren(sidebar);
    }
    document.documentElement.style.setProperty('--minigem-sidebar-width', `${clamped}px`);
  };

  const applyCustomSidebarWidth = (sidebar, width) => {
    prepareCustomSidebarWidth(sidebar, width);
  };

  const syncThemeSurfaceCSS = (forceTheme = false) => {
    const { surface, isDark } = readThemeSurfaceColor(forceTheme);
    const root = document.documentElement;
    root.style.setProperty('--minigem-main-surface', `rgb(${Math.round(surface.r)}, ${Math.round(surface.g)}, ${Math.round(surface.b)})`);
    root.style.setProperty('--minigem-divider-color', isDark ? 'rgba(255, 255, 255, 0.10)' : 'rgba(0, 0, 0, 0.09)');
    root.style.setProperty('--minigem-scrollbar-thumb', isDark ? 'rgba(255, 255, 255, 0.34)' : 'rgba(0, 0, 0, 0.42)');
    root.style.setProperty('--minigem-scrollbar-thumb-hover', isDark ? 'rgba(255, 255, 255, 0.54)' : 'rgba(0, 0, 0, 0.60)');
    root.style.setProperty(
      '--minigem-popover-bg',
      isDark ? 'rgba(30, 31, 34, 0.68)' : 'rgba(255, 255, 255, 0.66)'
    );
    root.style.setProperty(
      '--minigem-popover-shadow',
      isDark
        ? '0 14px 40px rgba(0, 0, 0, 0.45), inset 0 1px 0 rgba(255, 255, 255, 0.20), inset 0 0 0 1px rgba(255, 255, 255, 0.13)'
        : '0 12px 36px rgba(0, 0, 0, 0.14), inset 0 1px 0 rgba(255, 255, 255, 0.85), inset 0 0 0 1px rgba(255, 255, 255, 0.55)'
    );
  };

  const findTopLeftLogoElement = (sidebar) => {
    if (activeLogo && activeLogo.isConnected) return activeLogo;
    const points = [[36, 22], [72, 22], [96, 22], [44, 16]];
    const seen = new Set();
    let best = null;
    for (const [x, y] of points) {
      for (const el of document.elementsFromPoint(x, y)) {
        if (seen.has(el)) continue;
        seen.add(el);
        if (el === document.documentElement || el === document.body) continue;
        if (sidebar && (el === sidebar || el.contains(sidebar))) continue;
        const r = el.getBoundingClientRect();
        // Compact brand logo sitting above the shifted sidebar header (fixed/absolute top-left)
        if (r.left <= 48 && r.top >= -4 && r.top < 36 && r.width >= 40 && r.width <= 220 && r.height >= 16 && r.height <= 64) {
          const text = (el.textContent || '').trim();
          if (/^gemini\b/i.test(text) || el.querySelector('svg, img, a[href="/app"], a[href="/"]')) {
            if (!best || el.contains(best)) {
              best = el;
            }
          }
        }
      }
    }
    return best;
  };

  const pinSidebarNavButtons = (sidebar) => {
    if (!sidebar) return;
    const existingUnified = sidebar.querySelector('[data-minigem-unified-scroll="1"]');
    if (existingUnified) {
      // Only inspect newly added nodes inside the unified scroller (avoids O(N) getComputedStyle per frame)
      for (const el of existingUnified.querySelectorAll('*')) {
        if (unscrollCheckedNodes.has(el)) continue;
        unscrollCheckedNodes.add(el);
        const oy = getComputedStyle(el).overflowY;
        if (oy === 'auto' || oy === 'scroll' || oy === 'overlay') {
          el.setAttribute('data-minigem-unscroll', '1');
        }
      }
      return;
    }

    const cleanText = (el) => {
      let out = '';
      const walk = (node) => {
        if (node.nodeType === Node.TEXT_NODE) {
          out += node.nodeValue || '';
          return;
        }
        if (node.nodeType !== Node.ELEMENT_NODE) return;
        const tag = node.tagName;
        if (tag === 'MAT-ICON' || tag === 'SVG' || node.classList.contains('cdk-visually-hidden') || node.classList.contains('sr-only')) return;
        for (let c = node.firstChild; c; c = c.nextSibling) walk(c);
      };
      walk(el);
      return out.replace(/\s+/g, ' ').trim();
    };

    // 1. Find primary nav buttons (Library, Images, Scheduled, Customise, More)
    const navLabelRe = /^(library|images|scheduled|customise|customize|more)$/i;
    const navEls = [];
    for (const el of sidebar.querySelectorAll('a, button, [role="button"], [role="link"], [role="listitem"]')) {
      const r = el.getBoundingClientRect();
      if (r.height < 16 || r.height > 64 || r.width < 40) continue;
      if (navLabelRe.test(cleanText(el))) navEls.push(el);
    }
    if (!navEls.length) return;

    // 2. Find the Notebooks label and All/Chats label (wait until hydrated so we split cleanly)
    let notebooksEl = null;
    let allEl = null;
    for (const el of sidebar.querySelectorAll('h1, h2, h3, h4, span, div, p, button, a')) {
      if (el.children.length > 2) continue;
      const t = (el.textContent || '').replace(/\s+/g, ' ').trim();
      if (!notebooksEl && /^notebooks$/i.test(t)) notebooksEl = el;
      else if (!allEl && /^(all|recent|chats)$/i.test(t)) allEl = el;
      if (notebooksEl && allEl) break;
    }
    const firstScrollAnchor = notebooksEl || allEl;
    if (!firstScrollAnchor) return;

    // 3. Find the lowest common ancestor (splitParent) containing BOTH the nav buttons and Notebooks/All
    const anchors = [navEls[0], navEls[navEls.length - 1], firstScrollAnchor];
    if (allEl && allEl !== firstScrollAnchor) anchors.push(allEl);

    let splitParent = navEls[0].parentElement;
    while (splitParent && splitParent !== sidebar && !anchors.every(a => splitParent.contains(a))) {
      splitParent = splitParent.parentElement;
    }
    if (!splitParent || splitParent === sidebar || !anchors.every(a => splitParent.contains(a))) return;

    // Map each direct child of splitParent to whether it's static top nav, scrollable (Notebooks/All), or static footer
    const directChildren = [...splitParent.children];
    const firstScrollIdx = directChildren.findIndex(c => c.contains(firstScrollAnchor));
    if (firstScrollIdx <= 0) return; // Nothing static before Notebooks/All inside splitParent

    // Verify at least one nav button lives in the children BEFORE firstScrollIdx (so nav stays untouched in place!)
    const navBeforeScroll = directChildren.slice(0, firstScrollIdx).some(c => navEls.some(n => c.contains(n)));
    if (!navBeforeScroll) return;

    const isFooterChild = (el) => {
      const txt = (el.textContent || '');
      return /\bactivity\b/i.test(txt) && (/\bsettings\b/i.test(txt) || /\bfrom your ip\b/i.test(txt) || /\bbased on your places\b/i.test(txt));
    };

    const scrollableChildren = [];
    for (let i = firstScrollIdx; i < directChildren.length; i++) {
      const child = directChildren[i];
      if (isFooterChild(child)) break;
      scrollableChildren.push(child);
    }
    if (!scrollableChildren.length) return;

    // 4. Keep static top children (New chat, Library, Images, Scheduled, Customise, More) 100% UNMOVED in place!
    for (let i = 0; i < firstScrollIdx; i++) {
      directChildren[i].setAttribute('data-minigem-static-item', '1');
    }
    for (let i = firstScrollIdx + scrollableChildren.length; i < directChildren.length; i++) {
      directChildren[i].setAttribute('data-minigem-static-item', '1');
    }

    // Let Gemini size the outer sidebar; only its inner scroll hosts may grow.
    let host = splitParent;
    while (host && host !== sidebar) {
      const oy = getComputedStyle(host).overflowY;
      if (host === splitParent || oy === 'auto' || oy === 'scroll' || oy === 'overlay') {
        host.setAttribute('data-minigem-static-host', '1');
      }
      host = host.parentElement;
    }

    // 5. Wrap Notebooks + All together into ONE single scrollable container
    const unified = document.createElement('div');
    unified.setAttribute('data-minigem-unified-scroll', '1');

    // True macOS-style overlay scrollbar thumb that appears smoothly only while scrolling + 750ms delta
    let thumb = document.getElementById('minigem-sidebar-scrollbar');
    if (!thumb) {
      thumb = document.createElement('div');
      thumb.id = 'minigem-sidebar-scrollbar';
      document.body.appendChild(thumb);
    }

    let scrollHideTimer = null;
    const updateOverlayScrollbar = (reveal) => {
      if (!unified.isConnected || !thumb) return;
      const clientH = unified.clientHeight;
      const scrollH = unified.scrollHeight;
      if (scrollH <= clientH + 2) {
        thumb.classList.remove('visible');
        return;
      }
      const rect = unified.getBoundingClientRect();
      if (rect.width < 120 || rect.height < 40) {
        thumb.classList.remove('visible');
        return;
      }
      const insetV = 4;
      const trackH = Math.max(20, clientH - insetV * 2);
      const thumbH = Math.max(28, Math.round((clientH / scrollH) * trackH));
      const maxScroll = Math.max(1, scrollH - clientH);
      const ratio = Math.min(1, Math.max(0, unified.scrollTop / maxScroll));
      const top = rect.top + insetV + ratio * (trackH - thumbH);
      const left = Math.round(rect.right - 10);

      thumb.style.height = `${thumbH}px`;
      thumb.style.left = `${left}px`;
      thumb.style.top = '0px';
      thumb.style.transform = `translateY(${Math.round(top)}px)`;

      if (reveal) {
        thumb.classList.add('visible');
        if (scrollHideTimer) clearTimeout(scrollHideTimer);
        scrollHideTimer = setTimeout(() => {
          thumb.classList.remove('visible');
          scrollHideTimer = null;
        }, 750);
      }
    };

    unified.addEventListener('scroll', () => updateOverlayScrollbar(true), { passive: true });
    unified.addEventListener('wheel', () => updateOverlayScrollbar(true), { passive: true });
    splitParent.insertBefore(unified, scrollableChildren[0]);
    for (const child of scrollableChildren) {
      unified.appendChild(child);
    }

    // Flatten any nested scroll containers inside Notebooks or All so there is ONLY ONE scrollbar
    for (const el of unified.querySelectorAll('*')) {
      unscrollCheckedNodes.add(el);
      const oy = getComputedStyle(el).overflowY;
      if (oy === 'auto' || oy === 'scroll' || oy === 'overlay') {
        el.setAttribute('data-minigem-unscroll', '1');
      }
    }
  };

  // Locale-independent collapsed check (geometry + ARIA/class hints, works in all languages)
  const isSidebarCollapsed = (sidebar) => {
    if (!sidebar) return true;
    if (sidebar.matches('bard-sidenav')) return !sidebar.classList.contains('sidenav-open');
    let el = sidebar;
    for (let i = 0; i < 4 && el && el !== document.body; i++) {
      const cls = typeof el.className === 'string' ? el.className : '';
      if (/\b(collapsed|sidenav-collapsed|side-nav-collapsed|is-collapsed|rail|mini-rail|closed)\b/i.test(cls)) {
        return true;
      }
      if (el.getAttribute('aria-expanded') === 'false') return true;
      el = el.parentElement;
    }
    if (!sidebar.hasAttribute('data-minigem-custom-width')) {
      return sidebar.getBoundingClientRect().width < 130;
    }
    // While custom width is applied, detect whether any visible nav item still displays a text label (any language)
    const hasVisibleNavLabel = [...sidebar.querySelectorAll('a, button, [role="button"], [role="listitem"]')].some((ctrl) => {
      if (ctrl.closest('[popover], [role="menu"], [role="dialog"]')) return false;
      const cr = ctrl.getBoundingClientRect();
      if (cr.width < 90 || cr.height < 18 || cr.height > 64) return false;
      const walker = document.createTreeWalker(ctrl, NodeFilter.SHOW_TEXT);
      let textNode;
      while ((textNode = walker.nextNode())) {
        if (!textNode.nodeValue || !textNode.nodeValue.trim()) continue;
        const parent = textNode.parentElement;
        if (!parent || parent.closest('mat-icon, svg, .cdk-visually-hidden, .sr-only')) continue;
        const r = parent.getBoundingClientRect();
        if (r.width > 12 && r.height > 8 && getComputedStyle(parent).opacity !== '0') return true;
      }
      return false;
    });
    return !hasVisibleNavLabel;
  };

  const applyGlassSidebar = () => {
    if (finishSidebarResize) {
      if (canResizeSidebar()) return;
      finishSidebarResize(false);
    }
    try {
      const sidebar = compactLayout.matches ? null
        : document.querySelector('bard-sidenav-container > bard-sidenav')
          || (activeSidebar?.isConnected && activeSidebar.getBoundingClientRect().width > 20
            ? activeSidebar : findSidebarElement());

      if (activeSidebar && activeSidebar !== sidebar) {
        activeSidebar.removeAttribute('data-minigem-sidebar');
        clearCustomSidebarWidth();
        clearedCheckedNodes = new WeakSet();
        unscrollCheckedNodes = new WeakSet();
        document.querySelectorAll('[data-minigem-shell="1"]').forEach(el => el.removeAttribute('data-minigem-shell'));
        document.querySelectorAll('[data-minigem-glass-clear="1"]').forEach(el => el.removeAttribute('data-minigem-glass-clear'));
        document.querySelectorAll('[data-minigem-gradient-clear="1"]').forEach(el => el.removeAttribute('data-minigem-gradient-clear'));
        if (activeMainPane) {
          activeMainPane.removeAttribute('data-minigem-main-pane');
          activeMainPane = null;
        }
      }
      activeSidebar = sidebar;

      let sidebarWidth = 0;
      let glassReady = false;
      let collapsed = true;
      if (sidebar) {
        sidebar.setAttribute('data-minigem-sidebar', '1');
        collapsed = isSidebarCollapsed(sidebar);
        const transitioning = Date.now() < sidebarToggleUntil;
        let taggedFluid = false;

        if (collapsed) {
          clearCustomSidebarWidth();
        } else if (!transitioning && savedSidebarWidth) {
          const naturalRect = sidebar.getBoundingClientRect();
          if (naturalRect.width >= 160) {
            applyCustomSidebarWidth(sidebar, savedSidebarWidth);
            taggedFluid = true;
          }
        }

        const rect = sidebar.getBoundingClientRect();
        sidebarWidth = Math.round(Math.max(0, rect.right));
        if (!collapsed && sidebarWidth >= 140) {
          document.documentElement.style.setProperty('--minigem-live-sidebar-w', `${sidebarWidth}px`);
          if (!taggedFluid) tagSidebarFluidChildren(sidebar);
        }

        // Identify the right-hand main chat pane so it paints its own opaque surface in CSS
        const mainPane = (activeMainPane && activeMainPane.isConnected)
          ? activeMainPane
          : findMainPaneElement(sidebar);
        if (mainPane) {
          activeMainPane = mainPane;
          mainPane.setAttribute('data-minigem-main-pane', '1');
          glassReady = sidebarWidth > 8;
        }

        // Make every ancestor shell from sidebar up to <html> transparent
        let p = sidebar.parentElement;
        while (p && p !== document.documentElement) {
          p.setAttribute('data-minigem-shell', '1');
          p = p.parentElement;
        }

        // Clear opaque neutral surface backgrounds and scroll-fade gradient bars inside the sidebar (cached per node)
        const descendants = sidebar.querySelectorAll('*');
        for (const el of descendants) {
          if (clearedCheckedNodes.has(el)) continue;
          const tag = el.tagName;
          if (tag === 'SVG' || tag === 'PATH' || tag === 'IMG' || tag === 'INPUT' || tag === 'MAT-ICON') {
            clearedCheckedNodes.add(el);
            continue;
          }
          const hasGradClear = el.hasAttribute('data-minigem-gradient-clear');
          const hasGlassClear = el.hasAttribute('data-minigem-glass-clear');
          if (hasGradClear && hasGlassClear) {
            clearedCheckedNodes.add(el);
            continue;
          }
          const style = getComputedStyle(el);
          clearedCheckedNodes.add(el);

          if (!hasGradClear) {
            const bgImg = style.backgroundImage || '';
            const shadow = style.boxShadow || '';
            if (bgImg.includes('gradient(') || (shadow && shadow !== 'none' && !el.closest('button, a[href]'))) {
              el.setAttribute('data-minigem-gradient-clear', '1');
              continue;
            }
          }

          if (hasGlassClear) continue;
          const bg = parseRGBA(style.backgroundColor);
          if (!bg || bg.a < 0.65) continue;
          const chroma = Math.max(bg.r, bg.g, bg.b) - Math.min(bg.r, bg.g, bg.b);
          // Only clear neutral white/grey/charcoal surfaces (leave blue Sign-in buttons, colored badges, etc. alone)
          if (chroma <= 22) {
            el.setAttribute('data-minigem-glass-clear', '1');
          }
        }

        // Align Gemini's fixed top-left logo with the shifted sidebar search & collapse buttons
        const logo = findTopLeftLogoElement(sidebar);
        if (logo) {
          activeLogo = logo;
          logo.setAttribute('data-minigem-logo', '1');
        }

        // Suppress native macOS hover tooltip bubbles (`title` attributes) on sidebar elements
        for (const titled of sidebar.querySelectorAll('[title]')) {
          titled.removeAttribute('title');
        }
        for (const svgTitle of sidebar.querySelectorAll('svg title')) {
          svgTitle.remove();
        }

        // Pin primary sidebar navigation buttons (Library, Images, Scheduled, Customise, More) above the scrollable area
        if (!collapsed && sidebarWidth >= 140) {
          pinSidebarNavButtons(sidebar);
        }
      } else {
        if (activeLogo) {
          activeLogo.removeAttribute('data-minigem-logo');
          activeLogo = null;
        }
        if (activeMainPane) {
          activeMainPane.removeAttribute('data-minigem-main-pane');
          activeMainPane = null;
        }
      }

      syncThemeSurfaceCSS(false);
      document.documentElement.classList.toggle('minigem-glass-active', glassReady);
      document.documentElement.classList.toggle('minigem-sidebar-hidden', sidebarWidth < 20);
      updateResizerPosition(sidebar && !collapsed ? sidebarWidth : 0);
    } catch (_) {}
  };

  const glassMenusAllowed = () => {
    try {
      const master = localStorage.getItem('gemini-refined:glassEffects');
      const menus = localStorage.getItem('gemini-refined:liquidGlassMenus');
      if (master === 'false' || menus === 'false') return false;
    } catch (_) {}
    return true;
  };

  const applyGlassPopovers = () => {
    const hasOpenOverlay = Boolean(
      document.querySelector('.cdk-overlay-pane:not(.mat-mdc-tooltip-panel) > *, dialog[open]')
      || (() => { try { return document.querySelector('[popover]:popover-open'); } catch (_) { return null; } })()
    );
    if (resizerEl) {
      resizerEl.style.pointerEvents = hasOpenOverlay ? 'none' : 'auto';
    }

    // Offset any full-screen image/file preview lightbox header colliding with the top-left macOS traffic lights.
    // Detects any full-screen layer covering the sidebar at (20, midY), then shifts its top header row down by 36px.
    const offsetFullscreenLightbox = () => {
      const vw = window.innerWidth;
      const vh = window.innerHeight;
      if (vw < 300 || vh < 200) return;

      const topEl = document.elementsFromPoint(20, Math.round(vh * 0.5))[0];
      if (!topEl || topEl === document.documentElement || topEl === document.body) return;
      if (topEl.closest?.('[data-minigem-sidebar="1"], [data-minigem-main-pane="1"], #minigem-sidebar-resizer')) return;
      if (activeSidebar && (topEl === activeSidebar || activeSidebar.contains(topEl))) return;

      // Walk up to the outermost full-screen lightbox container (does not contain the sidebar)
      let lightbox = topEl;
      let cur = topEl.parentElement;
      while (cur && cur !== document.body && cur !== document.documentElement) {
        if (cur.matches('chat-app, chat-app-orchestrator, main.chat-app')) break;
        if (activeSidebar && cur.contains(activeSidebar)) break;
        const cr = cur.getBoundingClientRect();
        if (cr.width >= vw * 0.8 && cr.height >= vh * 0.8) {
          lightbox = cur;
        }
        cur = cur.parentElement;
      }

      const lr = lightbox.getBoundingClientRect();
      if (lr.width < vw * 0.8 || lr.height < vh * 0.8 || lr.top > 12) return;
      if (lightbox.matches('chat-app, chat-app-orchestrator, main.chat-app')) return;
      if (lightbox.hasAttribute('data-minigem-lightbox-shifted')) return;

      // Collect elements inside lightbox (both light DOM and open Shadow DOM)
      const collectAll = (root, out = []) => {
        if (!root?.querySelectorAll) return out;
        for (const el of root.querySelectorAll('*')) {
          out.push(el);
          if (el.shadowRoot) collectAll(el.shadowRoot, out);
        }
        return out;
      };

      const nodes = [lightbox, ...collectAll(lightbox)];

      // Prefer the outermost header/toolbar bar at the top of the lightbox (height 24..110px, top < 52px)
      let headerBar = null;
      for (const el of nodes) {
        if (el === lightbox) continue;
        const r = el.getBoundingClientRect();
        if (r.height >= 24 && r.height <= 110 && r.top >= -4 && r.top < 52 && r.width >= 100 && r.left < 140) {
          // Pick the outermost bar containing the top-left controls (← + filename)
          if (!headerBar || el.contains(headerBar) || (r.width > headerBar.getBoundingClientRect().width && !headerBar.contains(el))) {
            headerBar = el;
          }
        }
      }

      if (headerBar) {
        const cs = getComputedStyle(headerBar);
        const curRect = headerBar.getBoundingClientRect();
        const delta = Math.max(24, Math.round(44 - curRect.top));
        if (cs.position === 'fixed' || cs.position === 'absolute') {
          const curTop = parseFloat(cs.top);
          const nextTop = Number.isFinite(curTop) ? curTop + delta : curRect.top + delta;
          headerBar.style.setProperty('top', `${Math.round(nextTop)}px`, 'important');
        } else {
          const curMT = parseFloat(cs.marginTop || '0') || 0;
          headerBar.style.setProperty('margin-top', `${Math.round(curMT + delta)}px`, 'important');
        }
        headerBar.setAttribute('data-minigem-lightbox-header', '1');
        lightbox.setAttribute('data-minigem-lightbox-shifted', '1');
      } else if (lightbox.tagName === 'IFRAME' || lightbox.querySelector('iframe')) {
        const frame = lightbox.tagName === 'IFRAME' ? lightbox : lightbox.querySelector('iframe');
        if (frame) {
          frame.style.setProperty('padding-top', '36px', 'important');
          frame.style.setProperty('box-sizing', 'border-box', 'important');
          frame.style.setProperty('background', '#1e2022', 'important');
          lightbox.setAttribute('data-minigem-lightbox-shifted', '1');
        }
      }
    };
    offsetFullscreenLightbox();

    if (!glassMenusAllowed()) {
      document.querySelectorAll('[data-minigem-glass-popover="1"]').forEach(el => el.removeAttribute('data-minigem-glass-popover'));
      document.querySelectorAll('[data-minigem-popover-inner="1"]').forEach(el => el.removeAttribute('data-minigem-popover-inner'));
      return;
    }

    const candidates = new Set();
    const isManagedByRefined = (el) => Boolean(
      el.matches?.('gem-menu, .mat-mdc-menu-panel, .at-mentions-v2-panel, .luminous-hover-card')
      || el.querySelector?.('gem-menu, .mat-mdc-menu-panel, .at-mentions-v2-panel, .luminous-hover-card')
    );

    // Inspect only compact, explicitly rounded menu/popover cards (Settings, More -> Videos/Labs)
    // Never style outer sharp-cornered .cdk-overlay-pane containers or large portal wrappers.
    const findRoundedMenuCard = (root) => {
      if (!root || isManagedByRefined(root)) return null;
      const nodes = [root, ...root.querySelectorAll('*')];
      for (const el of nodes) {
        if (el.tagName === 'BUTTON' || el.tagName === 'A' || el.tagName === 'SVG') continue;
        const cs = getComputedStyle(el);
        const br = parseFloat(cs.borderTopLeftRadius || '0');
        if (br < 12) continue;
        const bg = parseRGBA(cs.backgroundColor);
        if (!bg || bg.a < 0.7) continue;
        const r = el.getBoundingClientRect();
        if (r.width >= 100 && r.width <= 380 && r.height >= 44 && r.height <= 560) {
          return el;
        }
      }
      return null;
    };

    document.querySelectorAll('.cdk-overlay-pane').forEach((pane) => {
      if (pane.classList.contains('mat-mdc-tooltip-panel') || pane.querySelector('mat-tooltip-component')) return;
      if (isManagedByRefined(pane)) return;
      const card = findRoundedMenuCard(pane);
      if (card) candidates.add(card);
    });

    try {
      document.querySelectorAll('[popover]:popover-open').forEach((pop) => {
        const card = findRoundedMenuCard(pop);
        if (card) candidates.add(card);
      });
    } catch (_) {}

    for (const surface of candidates) {
      surface.setAttribute('data-minigem-glass-popover', '1');
      for (const child of surface.querySelectorAll('*')) {
        if (child.hasAttribute('data-minigem-popover-inner')) continue;
        const tag = child.tagName;
        if (tag === 'SVG' || tag === 'PATH' || tag === 'IMG' || tag === 'INPUT' || tag === 'MAT-ICON' || tag === 'BUTTON' || tag === 'A') continue;
        const bg = parseRGBA(getComputedStyle(child).backgroundColor);
        if (!bg || bg.a < 0.75) continue;
        const chroma = Math.max(bg.r, bg.g, bg.b) - Math.min(bg.r, bg.g, bg.b);
        if (chroma <= 22) {
          child.setAttribute('data-minigem-popover-inner', '1');
        }
      }
    }
  };

  let layoutTimer = null;
  let popoverTimer = null;
  const schedulePopovers = () => {
    if (popoverTimer) return;
    popoverTimer = requestAnimationFrame(() => {
      popoverTimer = null;
      applyGlassPopovers();
    });
  };
  globalThis.__miniGemRefreshPopovers = schedulePopovers;

  const scheduleLayout = () => {
    if (layoutTimer) return;
    layoutTimer = requestAnimationFrame(() => {
      layoutTimer = null;
      applyGlassSidebar();
      applyGlassPopovers();
    });
  };

  const observeLayout = () => {
    applyGlassSidebar();
    const ro = new ResizeObserver(scheduleLayout);
    if (document.documentElement) ro.observe(document.documentElement);

    let observedSidebar = null;
    let activeSidebarMo = null;
    const attachSidebarObservers = () => {
      if (activeSidebar === observedSidebar) return;
      if (observedSidebar) {
        try { ro.unobserve(observedSidebar); } catch (_) {}
      }
      if (activeSidebarMo) {
        activeSidebarMo.disconnect();
        activeSidebarMo = null;
      }
      observedSidebar = activeSidebar;
      if (activeSidebar) {
        ro.observe(activeSidebar);
        // Only observe mutations inside the sidebar itself (not the scrolling chat thread)
        activeSidebarMo = new MutationObserver(scheduleLayout);
        activeSidebarMo.observe(activeSidebar, { childList: true, subtree: true });
      }
    };
    attachSidebarObservers();

    // Watch Angular CDK overlay container & popovers directly (zero chat-scroll overhead, no 350ms poller)
    let overlayObserved = false;
    const attachOverlayObserver = () => {
      if (overlayObserved) return;
      const overlayContainer = document.querySelector('.cdk-overlay-container');
      if (!overlayContainer) return;
      overlayObserved = true;
      const overlayMo = new MutationObserver(schedulePopovers);
      overlayMo.observe(overlayContainer, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-visible', 'class', 'style'] });
    };
    attachOverlayObserver();

    // Observe ONLY class and data-theme on <html> and <body> (never 'style', so 60fps sidebar CSS-variable drag never triggers hit-tests!)
    const themeMo = new MutationObserver(() => {
      cachedTheme = null;
      clearedCheckedNodes = new WeakSet();
      scheduleLayout();
    });
    const attrOpts = { attributes: true, attributeFilter: ['class', 'data-theme'] };
    themeMo.observe(document.documentElement, attrOpts);
    if (document.body) {
      themeMo.observe(document.body, attrOpts);
      // Direct child additions catch .cdk-overlay-container mount, full-screen lightboxes, or [popover] / <dialog> opening
      const bodyChildMo = new MutationObserver(() => {
        attachOverlayObserver();
        schedulePopovers();
      });
      bodyChildMo.observe(document.body, { childList: true });
    }

    // Native HTML Popover API toggle events
    document.addEventListener('toggle', schedulePopovers, true);

    // Strip any lazily re-bound `title` attribute on sidebar hover before macOS NSToolTip displays it
    document.addEventListener('mouseover', (event) => {
      if (!activeSidebar) return;
      let node = event.target;
      if (!node || !activeSidebar.contains(node)) return;
      while (node && node !== activeSidebar.parentElement) {
        if (node.nodeType === Node.ELEMENT_NODE && node.hasAttribute('title')) {
          node.removeAttribute('title');
        }
        node = node.parentElement;
      }
    }, true);

    window.addEventListener('resize', scheduleLayout, { passive: true });
    window.matchMedia?.('(prefers-color-scheme: dark)')?.addEventListener('change', () => {
      cachedTheme = null;
      clearedCheckedNodes = new WeakSet();
      scheduleLayout();
    });

    let clickSyncTimer = null;
    let toggleFinishTimer = null;
    const isSidebarToggleControl = (btn) => {
      if (!btn) return false;
      if (btn.closest('.close-sidenav-button, button.side-nav-sparkle-button')) return true;
      const label = `${btn.getAttribute('aria-label') || ''} ${btn.getAttribute('mattooltip') || ''} ${btn.getAttribute('data-test-id') || ''}`.toLowerCase();
      if (/\bclose (?:the )?(?:sidebar|side navigation)\b/.test(label)) return true;
      if (/\b(search|new chat|settings|filter|more|close|delete|share|pin|rename)\b/.test(label)) return false;
      if (/\b(collapse|expand|main menu|navigation drawer|side.?nav|sidebar|hide menu|show menu|toggle.*menu|toggle.*sidebar)\b/.test(label)) {
        return true;
      }
      const icon = btn.querySelector('mat-icon');
      const iconName = `${icon?.textContent || ''} ${icon?.getAttribute('fonticon') || ''}`.trim().toLowerCase();
      return /\b(menu|dock_to_left|dock_to_right|side_navigation|left_panel_close|left_panel_open)\b/.test(iconName);
    };

    // Catch sidebar toggle clicks cleanly: release custom width ONLY during actual collapse/expand transitions
    document.addEventListener('click', (event) => {
      const btn = event.target?.closest?.('button, [role="button"]');
      if (!compactLayout.matches && isSidebarToggleControl(btn)) {
        sidebarToggleUntil = Date.now() + 420;
        clearCustomSidebarWidth();
        if (toggleFinishTimer) clearTimeout(toggleFinishTimer);
        requestAnimationFrame(() => {
          applyGlassSidebar();
          attachSidebarObservers();
        });
        toggleFinishTimer = setTimeout(() => {
          toggleFinishTimer = null;
          applyGlassSidebar();
          attachSidebarObservers();
          applyGlassPopovers();
        }, 460);
        return;
      }
      if (clickSyncTimer) clearTimeout(clickSyncTimer);
      clickSyncTimer = setTimeout(() => {
        clickSyncTimer = null;
        attachSidebarObservers();
        attachOverlayObserver();
        scheduleLayout();
      }, 90);
    }, true);

    setTimeout(() => { applyGlassSidebar(); attachSidebarObservers(); attachOverlayObserver(); applyGlassPopovers(); }, 300);
    setTimeout(() => { applyGlassSidebar(); attachSidebarObservers(); attachOverlayObserver(); applyGlassPopovers(); }, 1200);
    setTimeout(() => { applyGlassSidebar(); attachSidebarObservers(); attachOverlayObserver(); applyGlassPopovers(); }, 2800);
  };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', observeLayout, { once: true });
  else observeLayout();

  // --- Authenticated Image Fallback (fixes WebKit ITP blocking cross-site Google image cookies) ---
  const pendingProxyImages = new Map();
  const activeBlobUrls = new Set();
  let proxyImageSeq = 0;

  const isGoogleImageURL = (raw) => {
    try {
      const u = new URL(raw, location.href);
      if (u.protocol !== 'https:') return false;
      const h = u.hostname.toLowerCase();
      return h.endsWith('.googleusercontent.com') || h.endsWith('.usercontent.google.com')
        || h.endsWith('.google.com') || h.endsWith('.gstatic.com');
    } catch (_) {
      return false;
    }
  };

  const requestImageProxy = (img) => {
    if (!img || img.tagName !== 'IMG') return;
    const src = img.currentSrc || img.getAttribute('src') || '';
    if (!src || src.startsWith('blob:') || src.startsWith('data:')) return;
    if (!isGoogleImageURL(src)) return;
    if (img.dataset.minigemProxiedSrc === src) return;
    const handler = window.webkit?.messageHandlers?.miniGemProxyImage;
    if (!handler) return;
    img.dataset.minigemProxiedSrc = src;
    const id = `mgimg-${++proxyImageSeq}`;
    pendingProxyImages.set(id, img);
    handler.postMessage({ id, url: src });
  };

  globalThis.miniGemResolveImage = (id, mime, base64) => {
    const img = pendingProxyImages.get(id);
    pendingProxyImages.delete(id);
    if (!img || !base64) return;
    try {
      const raw = atob(base64);
      const bytes = new Uint8Array(raw.length);
      for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
      const blobUrl = URL.createObjectURL(new Blob([bytes], { type: mime || 'image/png' }));
      const prevBlob = img.dataset.minigemBlobUrl;
      if (prevBlob) {
        URL.revokeObjectURL(prevBlob);
        activeBlobUrls.delete(prevBlob);
      }
      img.dataset.minigemBlobUrl = blobUrl;
      activeBlobUrls.add(blobUrl);
      img.removeAttribute('srcset');
      img.src = blobUrl;
    } catch (_) {}
  };

  window.addEventListener('pagehide', () => {
    for (const url of activeBlobUrls) {
      try { URL.revokeObjectURL(url); } catch (_) {}
    }
    activeBlobUrls.clear();
  });

  document.addEventListener('error', (event) => {
    const target = event.target;
    if (target && target.tagName === 'IMG') {
      requestImageProxy(target);
    }
  }, true);

  const checkImageNode = (img) => {
    if (img.complete && img.naturalWidth === 0) {
      requestImageProxy(img);
    }
  };
  const scanBrokenImages = () => {
    document.querySelectorAll('img').forEach(checkImageNode);
  };
  const startBrokenImageWatcher = () => {
    scanBrokenImages();
    setTimeout(scanBrokenImages, 1200);
    if (!document.body) return;
    const imgMo = new MutationObserver((records) => {
      for (const r of records) {
        for (const node of r.addedNodes) {
          if (node.nodeType !== Node.ELEMENT_NODE) continue;
          if (node.tagName === 'IMG') {
            checkImageNode(node);
          } else if (node.querySelectorAll) {
            node.querySelectorAll('img').forEach(checkImageNode);
          }
        }
      }
    });
    imgMo.observe(document.body, { childList: true, subtree: true });
  };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', startBrokenImageWatcher, { once: true });
  else startBrokenImageWatcher();

  // Allow dragging the native macOS window from empty top-bar whitespace (never steal from #minigem-sidebar-resizer)
  document.addEventListener('mousedown', (event) => {
    if (event.button !== 0 || event.clientY > 44) return;
    const interactive = event.target?.closest?.('#minigem-sidebar-resizer, button, a, input, textarea, [contenteditable="true"], [role="button"], [role="menuitem"], mat-icon, select');
    if (interactive) return;
    window.webkit?.messageHandlers?.miniGemWindowDrag?.postMessage({});
  }, true);

  const applyThemeClasses = (payload) => {
    const mode = typeof payload === 'string' ? payload : payload?.mode;
    const followSystem = typeof payload === 'object' && payload !== null ? Boolean(payload.followSystem) : false;
    if (mode !== 'dark' && mode !== 'light') return;
    const dark = mode === 'dark';
    try {
      localStorage.setItem('Bard-Color-Theme', dark ? 'Bard-Dark-Theme' : 'Bard-Light-Theme');
      if (followSystem) {
        localStorage.removeItem('minigem:theme');
      } else {
        localStorage.setItem('minigem:theme', mode);
      }
    } catch (_) {}
    document.documentElement.style.colorScheme = mode;
    document.documentElement.classList.toggle('dark-theme', dark);
    document.documentElement.classList.toggle('light-theme', !dark);
    if (document.body) {
      document.body.classList.toggle('dark-theme', dark);
      document.body.classList.toggle('light-theme', !dark);
      document.body.setAttribute('data-theme', mode);
    }
    // Reset cached sidebar surface colors so light/dark swap re-evaluates cleanly
    document.querySelectorAll('[data-minigem-glass-clear="1"]').forEach(el => el.removeAttribute('data-minigem-glass-clear'));
    document.querySelectorAll('[data-minigem-gradient-clear="1"]').forEach(el => el.removeAttribute('data-minigem-gradient-clear'));
    cachedTheme = null;
    clearedCheckedNodes = new WeakSet();
    syncThemeSurfaceCSS(true);
    requestAnimationFrame(() => {
      applyGlassSidebar();
      setTimeout(applyGlassSidebar, 150);
    });
  };

  // Re-apply saved explicit miniGem theme preference immediately if user chose fixed Dark/Light mode
  try {
    const savedTheme = localStorage.getItem('minigem:theme');
    if (savedTheme === 'dark' || savedTheme === 'light') {
      applyThemeClasses({ mode: savedTheme, followSystem: false });
    }
  } catch (_) {}

  let openSettings;
  const chrome = { runtime: { onMessage: { addListener(fn) { openSettings = fn; } } } };
  globalThis.miniGem = async (action, value) => {
    if (action === 'set-theme') {
      applyThemeClasses(value);
      return '';
    }
    if (action === 'get-settings') {
      const bridge = globalThis.__miniGemSettingsBridge;
      if (!bridge) return '';
      const state = await bridge.getState(Boolean(value));
      return JSON.stringify(state);
    }
    if (action === 'update-settings') {
      const bridge = globalThis.__miniGemSettingsBridge;
      if (!bridge) return '';
      bridge.updatePrefs(value);
      return '';
    }
    if (!isChat()) return 'Open a Gemini chat first.';
    if (action === 'sign-in') {
      const link = signIn();
      if (!link) return 'Use Gemini’s Sign in button to continue.';
      link.click();
      return '';
    }
    if (action === 'settings') {
      if (!openSettings) return 'Reload Gemini to start Refined.';
      openSettings({ type: 'gemini-refined:open-settings' });
      return '';
    }
    if (action !== 'paste-image') return 'Unknown Gemini action.';
    if (!editor()?.contains(document.activeElement)) return 'native-paste';
    if (signIn()) return 'sign-in-required';
    if (attaching) return 'Wait for the current image upload to finish.';
    const path = location.pathname;
    attaching = true;
    try {
      const input = imageInput();
      if (location.pathname !== path) return '';
      const box = editor();
      if (!input || !box) return 'Gemini’s image uploader is unavailable. Try again in a Gemini chat.';
      const existing = new Set(previews());

      // Use the same file input as Gemini’s Upload files command.
      const raw = atob(value.base64);
      const bytes = new Uint8Array(raw.length);
      for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
      const data = new DataTransfer();
      data.items.add(new File([bytes], value.name, { type: value.mimeType }));
      input.files = data.files;
      input.dispatchEvent(new Event('change', { bubbles: true }));

      // A preview thumbnail can exist before Gemini has processed the upload.
      const status = await wait(() => {
        if (location.pathname !== path) return 'done';
        const preview = [...previews()].find(node => !existing.has(node));
        const content = preview?.querySelector('.gem-attachment-content');
        return content && !content.classList.contains('loading') ? 'done' : null;
      }, 30000);
      if (status === 'done') return '';
      if (signIn()) return 'sign-in-required';
      return 'Gemini didn’t finish processing the image. Remove the stalled attachment and try again.';
    } finally {
      attaching = false;
    }
  };
  // GEMINI_REFINED
  // MINIGEM_COMPACT
})();

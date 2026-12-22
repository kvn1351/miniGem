(() => {
  'use strict';

  const storagePrefix = 'gemini-refined:';
  function GM_getValue(key, fallback) {
    try {
      const value = localStorage.getItem(`${storagePrefix}${key}`);
      return value === null ? fallback : JSON.parse(value);
    } catch {
      return fallback;
    }
  }
  function GM_setValue(key, value) {
    localStorage.setItem(`${storagePrefix}${key}`, JSON.stringify(value));
  }

  const themeMenuItem = '[data-test-id="desktop-theme-menu-button"]';
  // Shared spacing applies to both Gemini's native and themed code blocks.
  const pageStyle = document.createElement('style');
  pageStyle.textContent = `
    .cdk-overlay-pane gem-menu[role="menu"] gem-menu-item:focus-visible {
      outline: none !important;
    }
    ${themeMenuItem},
    .nested-menu-item-wrapper:has(> ${themeMenuItem}) {
      display: none !important;
    }
    message-content .markdown-main-panel ul {
      list-style: none !important;
      padding-left: 0 !important;
    }
    message-content .markdown-main-panel ul ul { padding-left: 12px !important; }
    message-content .markdown-main-panel ul li {
      list-style: none !important;
      padding-left: 14px !important;
    }
    message-content .markdown-main-panel ul li::before {
      content: '' !important;
      position: absolute !important;
      left: 0 !important;
      top: .6em !important;
      width: 5px !important;
      height: 5px !important;
      border-radius: 50% !important;
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 55%, var(--gem-sys-color--surface, #fff)) !important;
      border: 0 !important;
      mask: none !important;
      -webkit-mask: none !important;
    }
    message-content .markdown-main-panel ul li::marker { content: '' !important; }
    .source-inline-chip-container button {
      opacity: .5 !important;
      transition: opacity .15s ease !important;
    }
    .source-inline-chip-container:hover button,
    .source-inline-chip-container:focus-within button,
    .source-inline-chip-container button:hover,
    .source-inline-chip-container button:focus-visible {
      opacity: 1 !important;
    }
    hallucination-disclaimer:has([data-test-id="footer-privacy-notice-link"]) {
      display: block !important;
      height: 16px !important;
    }
    hallucination-disclaimer .capabilities-disclaimer:has([data-test-id="footer-privacy-notice-link"]) {
      display: none;
    }
    message-content code-block {
      display: block;
      width: 96%;
      max-width: 96%;
      margin: 16px auto !important;
    }
    user-query .user-query-bubble-with-background {
      padding: 10px 16px !important;
      border-radius: 18px !important;
      border: 0 !important;
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 7%, var(--bard-color-remy-surface, #faf9f9)) !important;
    }
    user-query .user-query-bubble-with-background:has(.luminous-toggle-container) {
      padding-bottom: 34px !important;
    }
    user-query .luminous-toggle-container {
      right: 7px !important; bottom: -8px !important; width: 28px !important; height: 24px !important;
    }
    user-query .luminous-expand-fade { display: none !important; }
    user-query .luminous-toggle-container button.luminous-toggle-button {
      position: static !important; width: 28px !important; height: 24px !important;
      min-width: 0 !important; padding: 0 !important; border-radius: 6px !important;
      background: transparent !important; color: var(--gem-sys-color--on-surface-variant, #444746) !important;
    }
    user-query .luminous-toggle-container .luminous-toggle-pill {
      width: 28px !important; height: 24px !important; background: transparent !important; box-shadow: none !important;
    }
    user-query .luminous-toggle-container button.luminous-toggle-button:hover {
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 9%, transparent) !important;
    }
    user-query .luminous-toggle-container button.luminous-toggle-button mat-icon {
      font-size: 17px !important; width: 17px !important; height: 17px !important;
    }
    message-content .table-footer .overflow-menu-button,
    message-content .table-footer .overflow-menu-button button,
    message-content .table-footer .overflow-menu-button .mat-mdc-button-persistent-ripple::before {
      background: transparent !important;
      box-shadow: none !important;
    }
    .minigem-reply-listen { display: none; }
    @media (width > ${compactWidth}px) {
      .minigem-reply-listen {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        vertical-align: middle;
        width: 32px;
        height: 32px;
        padding: 0;
        border: 0;
        border-radius: 50%;
        background: transparent;
        color: var(--gem-sys-color--on-surface-variant, currentColor);
        cursor: pointer;
      }
      .minigem-reply-listen:hover { background: color-mix(in srgb, currentColor 8%, transparent); }
      [data-minigem-listen-item] { display: none !important; }
    }
    [data-minigem-listen-opening] { opacity: 0 !important; }
    .minigem-reply-listen,
    model-response message-actions .buttons-container-v2 gem-icon-button,
    message-content code-block .code-block-decoration .buttons gem-icon-button {
      opacity: .58;
      transition: opacity .15s ease;
    }
    .minigem-reply-listen:hover, .minigem-reply-listen:focus-visible,
    model-response message-actions .buttons-container-v2 gem-icon-button:hover,
    model-response message-actions .buttons-container-v2 gem-icon-button:focus-within,
    message-content code-block .code-block-decoration .buttons gem-icon-button:hover,
    message-content code-block .code-block-decoration .buttons gem-icon-button:focus-within {
      opacity: 1;
    }
    model-response message-actions .buttons-container-v2 gem-icon-button mat-icon {
      font-size: 18px !important;
      width: 18px !important;
      height: 18px !important;
    }
    input-container back-to-bottom-fab.back-to-bottom-fab {
      bottom: calc(100% - 10px) !important;
      width: 30px !important;
      height: 20px !important;
    }
    input-container back-to-bottom-fab button.back-to-bottom-fab {
      width: 30px !important;
      height: 20px !important;
      min-width: 0 !important;
      border-radius: 999px !important;
      background: var(--gem-sys-color--surface-container, #f0f4f9) !important;
      box-shadow: 0 1px 5px rgba(0,0,0,.12) !important;
    }
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible { opacity: .88 !important; }
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible:hover,
    input-container back-to-bottom-fab button.back-to-bottom-fab.visible:focus-visible { opacity: 1 !important; }
    input-container back-to-bottom-fab button mat-icon { font-size: 15px !important; width: 15px !important; height: 15px !important; }
    .desktop-settings-menu [data-gemini-refined-settings-item] .mat-mdc-menu-item-text {
      display: flex;
      align-items: center;
      width: 100%;
    }
    .desktop-settings-menu [data-gemini-refined-settings-item] .gr-settings-icon,
    [data-gemini-refined-settings-item].gr-gem-menu-item .gr-settings-icon {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 20px;
      height: 20px;
      margin-right: 8px;
      flex-shrink: 0;
      color: var(--gem-sys-color--on-surface, currentColor);
    }
    .desktop-settings-menu [data-gemini-refined-settings-item] .menu-entry-with-badge {
      display: flex;
      align-items: center;
      gap: 8px;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item {
      box-sizing: border-box;
      display: flex;
      align-items: center;
      width: 100%;
      min-height: 36px;
      margin: 0;
      padding: 8px;
      border: 0;
      border-radius: 12px;
      background: transparent;
      color: var(--gem-sys-color--on-surface, inherit);
      font: 400 14px/20px "Google Sans Flex", "Google Sans Text", "Google Sans", "Helvetica Neue", sans-serif;
      text-align: left;
      cursor: pointer;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item .gr-settings-icon {
      margin-right: 12px;
    }
    [data-gemini-refined-settings-item].gr-gem-menu-item:hover,
    [data-gemini-refined-settings-item].gr-gem-menu-item:focus-visible {
      background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 8%, transparent);
      outline: none;
    }
    #gemini-refined-higher-limits {
      position: fixed;
      right: 16px;
      bottom: 16px;
      z-index: 900;
      font: 400 12px/1.45 "Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif;
    }
    #gemini-refined-higher-limits .hl-badge {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 28px;
      height: 28px;
      padding: 0;
      border: 1px solid color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 10%, transparent);
      border-radius: 999px;
      background: var(--gem-sys-color--surface-container-high, #f0f4f9);
      box-shadow: 0 2px 8px rgba(0,0,0,.14);
      font-size: 14px;
      line-height: 1;
      opacity: .8;
      cursor: default;
      transition: opacity .15s ease, transform .15s ease;
    }
    #gemini-refined-higher-limits:hover .hl-badge,
    #gemini-refined-higher-limits:focus-within .hl-badge {
      opacity: 1;
      transform: scale(1.06);
    }
    #gemini-refined-higher-limits .hl-badge:focus-visible {
      outline: 2px solid var(--gem-sys-color--primary, #0b57d0);
      outline-offset: 2px;
    }
    #gemini-refined-higher-limits .hl-card {
      position: absolute;
      right: 0;
      bottom: calc(100% + 10px);
      width: max-content;
      max-width: min(260px, calc(100vw - 32px));
      padding: 10px 12px;
      border: 1px solid color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 10%, transparent);
      border-radius: 14px;
      background: var(--gem-sys-color--surface-container-high, #f0f4f9);
      color: var(--gem-sys-color--on-surface, #1f1f1f);
      box-shadow: 0 6px 20px rgba(0,0,0,.18);
      opacity: 0;
      visibility: hidden;
      pointer-events: none;
      transform: translateY(4px);
      transition: opacity .15s ease, transform .15s ease, visibility .15s ease;
    }
    #gemini-refined-higher-limits:hover .hl-card,
    #gemini-refined-higher-limits:focus-within .hl-card {
      opacity: 1;
      visibility: visible;
      transform: translateY(0);
    }
    #gemini-refined-higher-limits .hl-title {
      margin: 0 0 3px;
      font-size: 13px;
      font-weight: 500;
      color: var(--gem-sys-color--on-surface, #1f1f1f);
    }
    #gemini-refined-higher-limits .hl-body {
      margin: 0;
      color: var(--gem-sys-color--on-surface-variant, #444746);
    }
  `;
  document.head.append(pageStyle);

  const readPref = GM_getValue;

  const glassStyle = document.createElement('style');
  document.head.append(glassStyle);
  const menuGlassSelector = '.cdk-overlay-pane gem-menu[role="menu"][data-visible="true"], .cdk-overlay-pane .mat-mdc-menu-panel, .cdk-overlay-pane .at-mentions-v2-panel, .cdk-overlay-pane .luminous-hover-card';
  const glassEffectsEnabled = () => readPref('glassEffects', true);
  const liquidGlassEnabled = () => glassEffectsEnabled() && readPref('liquidGlassInput', true);
  const glassMenusEnabled = () => glassEffectsEnabled() && readPref('liquidGlassMenus', true);
  const applyLiquidGlass = () => {
    const inputs = liquidGlassEnabled();
    const menus = glassMenusEnabled();
    glassStyle.textContent = (inputs ? `
      input-area-v2 {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 76%, transparent) !important;
        backdrop-filter: blur(12px) saturate(1.4);
        -webkit-backdrop-filter: blur(12px) saturate(1.4);
        box-shadow: 0 2px 12px rgba(0,0,0,.16), inset 0 0 0 1px rgba(255,255,255,.55) !important;
      }
      back-to-bottom-fab button.back-to-bottom-fab {
        backdrop-filter: blur(16px) saturate(1.6);
        -webkit-backdrop-filter: blur(16px) saturate(1.6);
      }
      @media (prefers-reduced-transparency: reduce) {
        input-area-v2, back-to-bottom-fab button.back-to-bottom-fab {
          background: var(--gem-sys-color--surface, #fff) !important;
          backdrop-filter: none !important;
          -webkit-backdrop-filter: none !important;
        }
      }
    ` : '') + (menus ? `
      ${menuGlassSelector} {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 82%, transparent) !important;
        backdrop-filter: blur(16px) saturate(1.6);
        -webkit-backdrop-filter: blur(16px) saturate(1.6);
      }
      .cdk-overlay-pane .luminous-hover-card {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 94%, transparent) !important;
      }
      .cdk-overlay-pane .at-mentions-v2-panel {
        --top-gradient-color: transparent;
        --bottom-gradient-color: transparent;
      }
      .cdk-overlay-pane.at-mentions-menu-redesign-panel {
        translate: 0 -16px !important;
      }
      .cdk-overlay-pane .at-mentions-v2-panel .top-gradient,
      .cdk-overlay-pane .at-mentions-v2-panel .bottom-gradient {
        display: none !important;
      }
      .cdk-overlay-pane gem-menu[role="menu"][data-visible="true"]:not(:has([aria-expanded="true"])) {
        overflow: clip !important;
      }
      #gemini-refined-higher-limits .hl-badge,
      #gemini-refined-higher-limits .hl-card {
        background: color-mix(in srgb, var(--gem-sys-color--surface, #fff) 84%, transparent) !important;
        backdrop-filter: blur(16px) saturate(1.6);
        -webkit-backdrop-filter: blur(16px) saturate(1.6);
      }
      @media (prefers-reduced-transparency: reduce) {
        ${menuGlassSelector},
        #gemini-refined-higher-limits .hl-badge,
        #gemini-refined-higher-limits .hl-card {
          background: var(--gem-sys-color--surface, #fff) !important;
          backdrop-filter: none !important;
          -webkit-backdrop-filter: none !important;
        }
      }
    ` : '');
  };
  applyLiquidGlass();

  const expandStyle = document.createElement('style');
  document.head.append(expandStyle);
  const alwaysExpandMessages = () => readPref('alwaysExpandMessages', false);
  const applyExpandMessages = enabled => {
    expandStyle.textContent = enabled ? `
      user-query .query-text.collapsed { max-height: none !important; overflow: visible !important; }
      user-query .luminous-toggle-container { display: none !important; }
      user-query .user-query-bubble-with-background:has(.luminous-toggle-container) { padding-bottom: 10px !important; }
    ` : '';
  };
  applyExpandMessages(alwaysExpandMessages());

  const feedbackStyle = document.createElement('style');
  document.head.append(feedbackStyle);
  const hideFeedback = () => readPref('hideFeedback', false);
  const applyFeedbackVisibility = hidden => {
    feedbackStyle.textContent = hidden
      ? 'model-response [data-test-id="thumb-up-button"], model-response [data-test-id="thumb-down-button"] { display: none !important; }'
      : '';
  };
  applyFeedbackVisibility(hideFeedback());

  const tooltipStyle = document.createElement('style');
  document.head.append(tooltipStyle);
  const hideTooltips = () => readPref('hideTooltips', false);
  const applyTooltipVisibility = hidden => {
    tooltipStyle.textContent = hidden
      ? '.cdk-overlay-pane.mat-mdc-tooltip-panel, mat-tooltip-component { visibility: hidden !important; }'
      : '';
  };
  applyTooltipVisibility(hideTooltips());

  const getAppStyle = document.createElement('style');
  document.head.append(getAppStyle);
  const hideGetApp = () => readPref('hideGetApp', false);
  const applyGetAppVisibility = hidden => {
    getAppStyle.textContent = hidden
      ? 'top-bar-actions desktop-get-app-button { display: none !important; }'
      : '';
  };
  applyGetAppVisibility(hideGetApp());

  const sidebarFooterStyle = document.createElement('style');
  document.head.append(sidebarFooterStyle);
  const hideActivity = () => readPref('hideActivity', false);
  const hideLocation = () => readPref('hideLocation', false);
  const cleanLabelText = el => {
    let out = '';
    const walk = node => {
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
  const findPrimarySidebar = () =>
    document.querySelector('[data-minigem-sidebar="1"]')
    || document.querySelector('bard-sidenav, side-navigation-content, side-navigation-v2, nav, aside');

  const tagSidebarFooterItems = () => {
    const root = findPrimarySidebar();
    if (!root) return;
    const vh = window.innerHeight;
    for (const el of root.querySelectorAll('a, button, [role="button"], [role="listitem"]')) {
      if (el.hasAttribute('data-gr-sidebar-activity')) continue;
      const r = el.getBoundingClientRect();
      if (r.height < 16 || r.height > 64 || r.top < vh * 0.45) continue;
      const label = cleanLabelText(el);
      const aria = (el.getAttribute('aria-label') || '').trim();
      const href = el.getAttribute('href') || '';
      const icon = (el.querySelector('mat-icon')?.textContent || '').trim().toLowerCase();
      if (/^activity$/i.test(label) || /^activity$/i.test(aria) || href.includes('myactivity.google.com') || (icon === 'history' && r.top > vh * 0.6)) {
        const wrapper = el.parentElement && el.parentElement.children.length === 1 && el.parentElement.getBoundingClientRect().height <= 68
          ? el.parentElement
          : el;
        wrapper.setAttribute('data-gr-sidebar-activity', '1');
      }
    }
    for (const el of root.querySelectorAll('location-footer, bard-location-footer, .location-footer, div, section, p, span')) {
      if (el.hasAttribute('data-gr-sidebar-location')) continue;
      const txt = (el.textContent || '');
      const isLocTag = el.matches('location-footer, bard-location-footer, .location-footer');
      if (!isLocTag && !/\b(based on your places|from your ip address|update location)\b/i.test(txt)) continue;
      if (/\bactivity\b/i.test(txt) || /\bnew chat\b/i.test(txt)) continue;
      const r = el.getBoundingClientRect();
      if (!isLocTag && (r.height < 14 || r.height > 96 || r.top < vh * 0.5)) continue;
      let row = el;
      let cur = el.parentElement;
      while (cur && cur !== root && cur !== document.body) {
        const cr = cur.getBoundingClientRect();
        const ctxt = cur.textContent || '';
        const hasProfile = Boolean(cur.querySelector('img')) || /\bsettings\b/i.test(ctxt);
        if (cr.height <= 96 && !/\bactivity\b/i.test(ctxt) && !hasProfile) {
          row = cur;
          cur = cur.parentElement;
        } else {
          break;
        }
      }
      row.setAttribute('data-gr-sidebar-location', '1');
      if (cur && cur !== root && cur !== document.body && cur.getBoundingClientRect().height <= 260) {
        cur.setAttribute('data-gr-sidebar-footer-box', '1');
      }
    }
  };
  const collapseEmptyFooterWrappers = () => {
    const emptyTargets = new Set();
    for (const hidden of document.querySelectorAll('[data-gr-sidebar-activity="1"], [data-gr-sidebar-location="1"], location-footer, bard-location-footer')) {
      if (getComputedStyle(hidden).display !== 'none') continue;
      let p = hidden.parentElement;
      while (p && p !== document.body && !p.hasAttribute('data-minigem-sidebar')) {
        const visibleKids = [...p.children].filter(k =>
          !emptyTargets.has(k) && getComputedStyle(k).display !== 'none' && getComputedStyle(k).visibility !== 'hidden'
        );
        if (visibleKids.length === 0) {
          emptyTargets.add(p);
          p = p.parentElement;
        } else {
          if (p.getBoundingClientRect().height <= 260) {
            p.setAttribute('data-gr-sidebar-footer-box', '1');
          }
          break;
        }
      }
    }
    for (const prev of document.querySelectorAll('[data-gr-sidebar-empty="1"]')) {
      if (!emptyTargets.has(prev)) prev.removeAttribute('data-gr-sidebar-empty');
    }
    for (const next of emptyTargets) {
      if (!next.hasAttribute('data-gr-sidebar-empty')) next.setAttribute('data-gr-sidebar-empty', '1');
    }
  };
  let sidebarFooterFrame = 0;
  let observedSidebarRoot = null;
  const runSidebarFooterSync = () => {
    sidebarFooterFrame = 0;
    if (!hideActivity() && !hideLocation()) return;
    tagSidebarFooterItems();
    collapseEmptyFooterWrappers();
  };
  const scheduleSidebarFooterSync = () => {
    if (!sidebarFooterFrame) sidebarFooterFrame = requestAnimationFrame(runSidebarFooterSync);
  };
  const sidebarFooterObserver = new MutationObserver(() => {
    if (hideActivity() || hideLocation()) scheduleSidebarFooterSync();
  });
  const attachSidebarFooterObserver = () => {
    const root = findPrimarySidebar();
    if (!root || root === observedSidebarRoot) return;
    sidebarFooterObserver.disconnect();
    observedSidebarRoot = root;
    sidebarFooterObserver.observe(root, { childList: true, subtree: true });
  };
  const applySidebarFooterVisibility = () => {
    const act = hideActivity();
    const loc = hideLocation();
    if (act || loc) {
      attachSidebarFooterObserver();
      tagSidebarFooterItems();
    } else {
      sidebarFooterObserver.disconnect();
      observedSidebarRoot = null;
    }
    sidebarFooterStyle.textContent = (act ? `
      [data-gr-sidebar-activity="1"],
      [data-test-id="activity-button"],
      a[href*="myactivity.google.com"] { display: none !important; }
    ` : '') + (loc ? `
      [data-gr-sidebar-location="1"],
      location-footer,
      bard-location-footer,
      .location-footer { display: none !important; }
    ` : '') + ((act || loc) ? `
      [data-gr-sidebar-empty="1"] { display: none !important; }
      [data-gr-sidebar-footer-box="1"] {
        height: auto !important;
        min-height: 0 !important;
        padding-top: 4px !important;
      }
    ` : '');
    if (act || loc) requestAnimationFrame(collapseEmptyFooterWrappers);
    else document.querySelectorAll('[data-gr-sidebar-empty="1"]').forEach(el => el.removeAttribute('data-gr-sidebar-empty'));
  };
  applySidebarFooterVisibility();
  setTimeout(applySidebarFooterVisibility, 500);
  setTimeout(applySidebarFooterVisibility, 1800);

  const ptTimeFormatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'America/Los_Angeles',
    hour: 'numeric',
    minute: 'numeric',
    hourCycle: 'h23',
  });
  const localTimeFormatter = new Intl.DateTimeFormat(undefined, {
    hour: 'numeric',
    minute: '2-digit',
  });
  const ptClockMinutes = (now = new Date()) => {
    const parts = ptTimeFormatter.formatToParts(now);
    const hour = Number(parts.find(p => p.type === 'hour')?.value);
    const minute = Number(parts.find(p => p.type === 'minute')?.value);
    return Number.isFinite(hour) && Number.isFinite(minute) ? hour * 60 + minute : -1;
  };
  const isHigherLimitsWindow = (now = new Date()) => {
    const mins = ptClockMinutes(now);
    return mins >= 12 * 60 && mins < 22 * 60;
  };
  const higherLimitsExplainerText = (now = new Date()) => {
    const base = 'Ask, create, and do more with higher Gemini usage limits from 12:00 pm to 10:00 pm PT';
    const localTz = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const mins = ptClockMinutes(now);
    if (mins < 0 || localTz === 'America/Los_Angeles') return `${base}.`;
    const start = new Date(now.getTime() + (12 * 60 - mins) * 60000);
    const end = new Date(now.getTime() + (22 * 60 - mins) * 60000);
    return `${base} (${localTimeFormatter.format(start)}–${localTimeFormatter.format(end)} local).`;
  };
  const showHigherLimits = () => readPref('showHigherLimits', true);
  let higherLimitsEl = null;
  let higherLimitsBodyEl = null;
  let higherLimitsTimer = null;
  const applyHigherLimitsIndicator = (enabled = showHigherLimits()) => {
    const isEnabled = Boolean(enabled);
    if (isEnabled && !higherLimitsTimer) {
      higherLimitsTimer = setInterval(() => applyHigherLimitsIndicator(), 60000);
    } else if (!isEnabled && higherLimitsTimer) {
      clearInterval(higherLimitsTimer);
      higherLimitsTimer = null;
    }
    const now = new Date();
    const active = isEnabled && isHigherLimitsWindow(now);
    if (!active) {
      higherLimitsEl?.remove();
      higherLimitsEl = null;
      higherLimitsBodyEl = null;
      return;
    }
    if (!higherLimitsEl || !higherLimitsEl.isConnected) {
      higherLimitsEl = document.createElement('div');
      higherLimitsEl.id = 'gemini-refined-higher-limits';
      const badge = document.createElement('button');
      badge.type = 'button';
      badge.className = 'hl-badge';
      badge.textContent = '🔥';
      badge.setAttribute('aria-label', 'Higher Gemini usage limits active');
      badge.setAttribute('aria-describedby', 'gemini-refined-higher-limits-card');
      const card = document.createElement('div');
      card.id = 'gemini-refined-higher-limits-card';
      card.className = 'hl-card';
      card.setAttribute('role', 'tooltip');
      const title = document.createElement('p');
      title.className = 'hl-title';
      title.textContent = 'Higher limits active';
      higherLimitsBodyEl = document.createElement('p');
      higherLimitsBodyEl.className = 'hl-body';
      card.append(title, higherLimitsBodyEl);
      higherLimitsEl.append(card, badge);
      document.body.append(higherLimitsEl);
    }
    higherLimitsBodyEl.textContent = higherLimitsExplainerText(now);
  };
  applyHigherLimitsIndicator();

  const responseWidthStyle = document.createElement('style');
  document.head.append(responseWidthStyle);
  const widerResponses = () => readPref('widerResponses', true);
  const responseWidth = () => {
    const value = Number(readPref('responseWidth', 80));
    return Number.isInteger(value) && value >= 40 && value <= 100 ? value : 80;
  };
  const applyResponseWidth = (enabled, value) => {
    responseWidthStyle.textContent = enabled ? `
      .conversation-container .markdown-main-panel > * {
        max-width: ${value}% !important;
        margin-left: auto !important;
        margin-right: auto !important;
      }
      .conversation-container user-query,
      pending-request.conversation-container > thinking-dots-animation,
      .conversation-container .response-container-header,
      .conversation-container thinking-overlay,
      .conversation-container .model-response-label-announcer,
      .conversation-container .response-footer,
      .conversation-container .response-container-footer,
      .conversation-container model-response-disclaimers {
        max-width: ${value}% !important;
      }
      .conversation-container .markdown-main-panel .table-content {
        width: 100% !important;
        padding-left: 0 !important;
        padding-right: 0 !important;
        box-sizing: border-box !important;
      }
      .conversation-container .markdown-main-panel .table-content table {
        max-width: none !important;
      }
      .conversation-container .markdown-main-panel .table-footer {
        padding-left: 0 !important;
        padding-right: 0 !important;
        min-height: 32px;
      }
      .conversation-container .markdown-main-panel .table-footer .overflow-menu-button,
      .conversation-container .markdown-main-panel .table-footer .overflow-menu-button > button {
        width: 32px !important;
        height: 32px !important;
        flex: none;
      }
    ` : '';
  };
  applyResponseWidth(widerResponses(), responseWidth());

  const tableStyleElement = document.createElement('style');
  document.head.append(tableStyleElement);
  const tableStyle = () => readPref('tableStyle', 'beaver');
  const applyTableStyle = style => {
    tableStyleElement.textContent = style === 'beaver' ? `
      .conversation-container .markdown-main-panel .horizontal-scroll-wrapper:has(table) {
        max-width: ${widerResponses() ? `${responseWidth()}%` : '708px'} !important;
        margin-left: auto !important; margin-right: auto !important;
      }
      .conversation-container .markdown-main-panel .table-content:has(table) {
        box-sizing: border-box !important; width: 100% !important; margin: 0 auto !important;
        padding: 0 !important; overflow-x: auto !important;
        border: 0 !important; box-shadow: none !important;
        border-radius: 16px !important;
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 1%, transparent) !important;
      }
      body message-content .markdown-main-panel .table-content table {
        display: table !important; width: 100% !important; max-width: none !important; margin: 0 !important; padding: 0 !important;
        border: 0 !important; border-collapse: collapse !important; border-spacing: 0 !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .94) !important; line-height: 1.5 !important;
      }
      body message-content .markdown-main-panel .table-content table th {
        padding: 8px 14px !important; border: 0 !important;
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 2.5%, transparent) !important;
        color: var(--gem-sys-color--on-surface-variant, #444746) !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .82) !important;
        font-weight: 500 !important; letter-spacing: .02em !important; text-align: left !important; white-space: nowrap !important;
      }
      /* Gemini adds inset per-cell separators; Improved style has none. */
      body message-content .markdown-main-panel .table-content table :is(th, td)::after {
        content: none !important;
      }
      body message-content .markdown-main-panel .table-content table tbody tr { background: transparent !important; }
      body message-content .markdown-main-panel .table-content table tbody tr:nth-child(even) {
        background: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 1.8%, transparent) !important;
      }
      body message-content .markdown-main-panel .table-content table td {
        padding: 9px 14px !important; border: 0 !important;
        vertical-align: top !important; background: transparent !important;
        color: var(--gem-sys-color--on-surface, #1f1f1f) !important;
        font-size: calc(var(--gm-chat-font-size, 16px) * .94) !important; line-height: 1.5 !important;
      }
    ` : '';
  };
  applyTableStyle(tableStyle());

  const fadeStyle = document.createElement('style');
  document.head.append(fadeStyle);
  const hideComposerFade = () => readPref('hideComposerFade', false);
  const applyComposerFade = hide => {
    fadeStyle.textContent = hide
      ? 'input-container.input-gradient, input-container.input-gradient::before { background-image: none !important; }'
      : '';
  };
  applyComposerFade(hideComposerFade());

  // Color palettes copied from Beaver’s codeThemes.ts.
  const CODE_THEMES = {
    "catppuccin-mocha": {"id":"catppuccin-mocha","label":"Catppuccin Mocha","type":"dark","bg":"#1e1e2e","headerBg":"#181825","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#cdd6f4","headerText":"#bac2de","comment":"#6c7086","keyword":"#cba6f7","string":"#a6e3a1","function":"#89b4fa","number":"#fab387","variable":"#f9e2af","operator":"#89dceb","tag":"#f38ba8","punctuation":"#9399b2"},
    "catppuccin-macchiato": {"id":"catppuccin-macchiato","label":"Catppuccin Macchiato","type":"dark","bg":"#24273a","headerBg":"#1e2030","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#cad3f5","headerText":"#b8c0e0","comment":"#6e738d","keyword":"#c6a0f6","string":"#a6da95","function":"#8aadf4","number":"#f5a97f","variable":"#eed49f","operator":"#8bd5ca","tag":"#ed8796","punctuation":"#939ab7"},
    "catppuccin-frappe": {"id":"catppuccin-frappe","label":"Catppuccin Frappé","type":"dark","bg":"#303446","headerBg":"#292c3c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#c6d0f5","headerText":"#b5bfe2","comment":"#737994","keyword":"#ca9ee6","string":"#a6d189","function":"#8caaee","number":"#ef9f76","variable":"#e5c890","operator":"#81c8be","tag":"#e78284","punctuation":"#949cbb"},
    "catppuccin-latte": {"id":"catppuccin-latte","label":"Catppuccin Latte","type":"light","bg":"#eff1f5","headerBg":"#e6e9ef","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#4c4f69","headerText":"#5c5f77","comment":"#9ca0b0","keyword":"#8839ef","string":"#40a02b","function":"#1e66f5","number":"#fe640b","variable":"#df8e1d","operator":"#04a5e5","tag":"#d20f39","punctuation":"#7c7f93"},
    "one-dark": {"id":"one-dark","label":"One Dark","type":"dark","bg":"#282c34","headerBg":"#21252b","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#abb2bf","headerText":"#9da5b4","comment":"#5c6370","keyword":"#c678dd","string":"#98c379","function":"#61afef","number":"#d19a66","variable":"#e5c07b","operator":"#56b6c2","tag":"#e06c75","punctuation":"#abb2bf"},
    "one-light": {"id":"one-light","label":"One Light","type":"light","bg":"#fafafa","headerBg":"#f0f0f0","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#383a42","headerText":"#4f525d","comment":"#a0a1a7","keyword":"#a626a4","string":"#50a14f","function":"#4078f2","number":"#986801","variable":"#c18401","operator":"#0184bc","tag":"#e45649","punctuation":"#383a42"},
    "github-dark": {"id":"github-dark","label":"GitHub Dark","type":"dark","bg":"#0d1117","headerBg":"#161b22","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#c9d1d9","headerText":"#8b949e","comment":"#8b949e","keyword":"#ff7b72","string":"#a5d6ff","function":"#d2a8ff","number":"#79c0ff","variable":"#ffa657","operator":"#ff7b72","tag":"#7ee787","punctuation":"#c9d1d9"},
    "github-light": {"id":"github-light","label":"GitHub Light","type":"light","bg":"#ffffff","headerBg":"#f6f8fa","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#24292f","headerText":"#57606a","comment":"#6e7781","keyword":"#cf222e","string":"#0a3069","function":"#8250df","number":"#0550ae","variable":"#953800","operator":"#cf222e","tag":"#116329","punctuation":"#24292f"},
    "dracula": {"id":"dracula","label":"Dracula","type":"dark","bg":"#282a36","headerBg":"#21222c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f8f8f2","headerText":"#bd93f9","comment":"#6272a4","keyword":"#ff79c6","string":"#f1fa8c","function":"#50fa7b","number":"#bd93f9","variable":"#8be9fd","operator":"#ff79c6","tag":"#ff5555","punctuation":"#f8f8f2"},
    "nord": {"id":"nord","label":"Nord","type":"dark","bg":"#2e3440","headerBg":"#242933","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#d8dee9","headerText":"#88c0d0","comment":"#4c566a","keyword":"#81a1c1","string":"#a3be8c","function":"#88c0d0","number":"#b48ead","variable":"#ebcb8b","operator":"#81a1c1","tag":"#bf616a","punctuation":"#eceff4"},
    "tokyo-night": {"id":"tokyo-night","label":"Tokyo Night","type":"dark","bg":"#1a1b26","headerBg":"#16161e","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#a9b1d6","headerText":"#7aa2f7","comment":"#565f89","keyword":"#bb9af7","string":"#9ece6a","function":"#7aa2f7","number":"#ff9e64","variable":"#e0af68","operator":"#89ddff","tag":"#f7768e","punctuation":"#c0caf5"},
    "solarized-dark": {"id":"solarized-dark","label":"Solarized Dark","type":"dark","bg":"#002b36","headerBg":"#073642","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#839496","headerText":"#93a1a1","comment":"#586e75","keyword":"#859900","string":"#2aa198","function":"#268bd2","number":"#d33682","variable":"#b58900","operator":"#859900","tag":"#cb4b16","punctuation":"#93a1a1"},
    "solarized-light": {"id":"solarized-light","label":"Solarized Light","type":"light","bg":"#fdf6e3","headerBg":"#eee8d5","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#657b83","headerText":"#586e75","comment":"#93a1a1","keyword":"#859900","string":"#2aa198","function":"#268bd2","number":"#d33682","variable":"#b58900","operator":"#859900","tag":"#cb4b16","punctuation":"#657b83"},
    "monokai": {"id":"monokai","label":"Monokai","type":"dark","bg":"#272822","headerBg":"#1e1f1c","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f8f8f2","headerText":"#a6e22e","comment":"#75715e","keyword":"#f92672","string":"#e6db74","function":"#a6e22e","number":"#ae81ff","variable":"#fd971f","operator":"#f92672","tag":"#f92672","punctuation":"#f8f8f2"},
    "material-theme-darker": {"id":"material-theme-darker","label":"Material Darker","type":"dark","bg":"#212121","headerBg":"#181818","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#eeffff","headerText":"#82aaff","comment":"#545454","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "material-theme-ocean": {"id":"material-theme-ocean","label":"Material Ocean","type":"dark","bg":"#0f111a","headerBg":"#090b10","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#8f93a2","headerText":"#82aaff","comment":"#464b5d","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "material-theme-palenight": {"id":"material-theme-palenight","label":"Material Palenight","type":"dark","bg":"#292d3e","headerBg":"#202330","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#a6accd","headerText":"#82aaff","comment":"#676e95","keyword":"#c792ea","string":"#c3e88d","function":"#82aaff","number":"#f78c6c","variable":"#ffcb6b","operator":"#89ddff","tag":"#f07178","punctuation":"#89ddff"},
    "night-owl": {"id":"night-owl","label":"Night Owl","type":"dark","bg":"#011627","headerBg":"#010f1a","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#d6deeb","headerText":"#82aaff","comment":"#637777","keyword":"#c792ea","string":"#ecc48d","function":"#82aaff","number":"#f78c6c","variable":"#addb67","operator":"#7fdbca","tag":"#ff5874","punctuation":"#c792ea"},
    "synthwave-84": {"id":"synthwave-84","label":"Synthwave '84","type":"dark","bg":"#262335","headerBg":"#1e1b2b","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#f92aad","headerText":"#36f9f6","comment":"#614d85","keyword":"#fed857","string":"#ff7edb","function":"#36f9f6","number":"#f97e72","variable":"#fe4450","operator":"#fede5d","tag":"#72f1b8","punctuation":"#fede5d"},
    "gruvbox-dark": {"id":"gruvbox-dark","label":"Gruvbox Dark","type":"dark","bg":"#282828","headerBg":"#1d2021","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ebdbb2","headerText":"#fabd2f","comment":"#928374","keyword":"#fb4934","string":"#b8bb26","function":"#b8bb26","number":"#d3869b","variable":"#fabd2f","operator":"#8ec07c","tag":"#fe8019","punctuation":"#ebdbb2"},
    "gruvbox-light": {"id":"gruvbox-light","label":"Gruvbox Light","type":"light","bg":"#fbf1c7","headerBg":"#f2e5bc","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#3c3836","headerText":"#7c6f64","comment":"#928374","keyword":"#9d0006","string":"#79740e","function":"#b57614","number":"#8f3f71","variable":"#b57614","operator":"#427b58","tag":"#af3a03","punctuation":"#3c3836"},
    "shades-of-purple": {"id":"shades-of-purple","label":"Shades of Purple","type":"dark","bg":"#2d2b55","headerBg":"#222040","border":"rgba(255, 255, 255, 0.12)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ffffff","headerText":"#fad000","comment":"#b362ff","keyword":"#ff9d00","string":"#a5ff90","function":"#fad000","number":"#ff628c","variable":"#9effff","operator":"#ff9d00","tag":"#ff628c","punctuation":"#ffffff"},
    "laserwave": {"id":"laserwave","label":"LaserWave","type":"dark","bg":"#27212e","headerBg":"#1d1823","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#ffffff","headerText":"#74dfc4","comment":"#91889b","keyword":"#74dfc4","string":"#ffe261","function":"#40b4c4","number":"#b381c5","variable":"#eb64b9","operator":"#74dfc4","tag":"#eb64b9","punctuation":"#ffffff"},
    "vitesse-dark": {"id":"vitesse-dark","label":"Vitesse Dark","type":"dark","bg":"#121212","headerBg":"#090909","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#dbd7ca","headerText":"#80a665","comment":"#758575","keyword":"#4d9375","string":"#c98a7d","function":"#80a665","number":"#4d9375","variable":"#bd976a","operator":"#66cccc","tag":"#cb7676","punctuation":"#dbd7ca"},
    "vitesse-light": {"id":"vitesse-light","label":"Vitesse Light","type":"light","bg":"#ffffff","headerBg":"#f4f4f4","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#393a34","headerText":"#59873a","comment":"#a0ada0","keyword":"#2f6348","string":"#a65e2b","function":"#59873a","number":"#2f6348","variable":"#8b6c37","operator":"#3a8b8b","tag":"#994040","punctuation":"#393a34"},
    "min-dark": {"id":"min-dark","label":"Min Dark","type":"dark","bg":"#1f1f1f","headerBg":"#161616","border":"rgba(255, 255, 255, 0.1)","headerBorder":"rgba(255, 255, 255, 0.08)","text":"#b3b3b3","headerText":"#e5c07b","comment":"#606060","keyword":"#ffffff","string":"#98c379","function":"#e5c07b","number":"#d19a66","variable":"#ffffff","operator":"#b3b3b3","tag":"#e06c75","punctuation":"#b3b3b3"},
    "min-light": {"id":"min-light","label":"Min Light","type":"light","bg":"#ffffff","headerBg":"#f5f5f5","border":"rgba(0, 0, 0, 0.12)","headerBorder":"rgba(0, 0, 0, 0.08)","text":"#333333","headerText":"#666666","comment":"#999999","keyword":"#111111","string":"#50a14f","function":"#c18401","number":"#986801","variable":"#111111","operator":"#333333","tag":"#e45649","punctuation":"#333333"},
  };

  const codeStyle = document.createElement('style');
  document.head.append(codeStyle);
  const codeTheme = () => readPref('codeTheme', 'auto');
  let lastAppliedCodeThemeKey = '';
  const isPageCurrentlyDark = () => {
    const html = document.documentElement;
    const body = document.body;
    if (body?.classList.contains('dark-theme') || html.classList.contains('dark-theme')) return true;
    if (body?.classList.contains('light-theme') || html.classList.contains('light-theme')) return false;
    const dataTheme = (body?.getAttribute('data-theme') || html.getAttribute('data-theme') || '').toLowerCase();
    if (dataTheme === 'dark') return true;
    if (dataTheme === 'light') return false;
    const surf = html.style.getPropertyValue('--minigem-main-surface');
    if (surf) {
      const m = surf.match(/(\d+)\s*,\s*(\d+)\s*,\s*(\d+)/);
      if (m) return (Number(m[1]) * 299 + Number(m[2]) * 587 + Number(m[3]) * 114) / 1000 < 128;
    }
    if (body) {
      const bg = getComputedStyle(body).backgroundColor.match(/rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)(?:\s*,\s*([\d.]+))?\s*\)/);
      if (bg && (bg[4] === undefined || Number(bg[4]) >= 0.5)) {
        return (Number(bg[1]) * 299 + Number(bg[2]) * 587 + Number(bg[3]) * 114) / 1000 < 128;
      }
    }
    return matchMedia('(prefers-color-scheme: dark)').matches;
  };
  const applyCodeTheme = id => {
    if (!id) {
      if (lastAppliedCodeThemeKey !== '') {
        lastAppliedCodeThemeKey = '';
        codeStyle.textContent = '';
      }
      return;
    }
    const dark = isPageCurrentlyDark();
    const resolvedId = id === 'auto' ? (dark ? 'catppuccin-mocha' : 'one-light') : id;
    if (lastAppliedCodeThemeKey === resolvedId) return;
    lastAppliedCodeThemeKey = resolvedId;
    const theme = CODE_THEMES[resolvedId] || CODE_THEMES['catppuccin-mocha'];
    codeStyle.textContent = `
      message-content code-block .formatted-code-block-internal-container {
        --cb-bg: color-mix(in srgb, ${theme.bg} 50%, ${theme.headerBg}); --cb-header-bg: ${theme.headerBg};
        --cb-border: ${theme.border}; --cb-header-border: ${theme.headerBorder};
        --cb-text: ${theme.text}; --cb-header-text: ${theme.headerText};
        --cb-comment: ${theme.comment}; --cb-keyword: ${theme.keyword};
        --cb-string: ${theme.string}; --cb-function: ${theme.function};
        --cb-number: ${theme.number}; --cb-variable: ${theme.variable};
        --cb-operator: ${theme.operator}; --cb-tag: ${theme.tag};
        --cb-punctuation: ${theme.punctuation};
        padding: 0 !important; border: 0 !important;
        border-radius: 16px !important; background: var(--cb-bg) !important;
        overflow: hidden !important; box-shadow: none !important;
      }
      message-content code-block .code-block-decoration {
        box-sizing: border-box !important; height: 30px !important; min-height: 30px !important;
        padding: 0 8px 0 14px !important; border-bottom: 0 !important;
        background: var(--cb-header-bg) !important; color: var(--cb-header-text) !important;
        font: 500 10px/1 ui-monospace, "SF Mono", Menlo, Consolas, monospace !important;
        text-transform: uppercase; letter-spacing: .03em;
      }
      message-content code-block .code-block-decoration .buttons { display: flex !important; align-items: center !important; height: 100% !important; }
      message-content code-block .code-block-decoration button {
        width: 28px !important; height: 28px !important; color: var(--cb-header-text) !important;
      }
      message-content code-block .code-block-decoration mat-icon { color: var(--cb-header-text) !important; font-size: 16px !important; width: 16px !important; height: 16px !important; }
      message-content code-block pre { margin: 0 !important; padding: 0 !important; background: var(--cb-bg) !important; }
      message-content code-block pre code {
        box-sizing: border-box !important; padding: 10px 14px !important; background: var(--cb-bg) !important;
        color: var(--cb-text) !important; font: 12px/1.55 ui-monospace, "SF Mono", "JetBrains Mono", Menlo, Consolas, monospace !important;
        white-space: pre !important; overflow-x: auto !important; tab-size: 4 !important;
      }
      message-content code-block .hljs-comment, message-content code-block .hljs-quote { color: var(--cb-comment) !important; font-style: italic; }
      message-content code-block .hljs-keyword, message-content code-block .hljs-selector-tag, message-content code-block .hljs-doctag { color: var(--cb-keyword) !important; }
      message-content code-block .hljs-string, message-content code-block .hljs-regexp, message-content code-block .hljs-attr { color: var(--cb-string) !important; }
      message-content code-block .hljs-title, message-content code-block .hljs-title.function_, message-content code-block .hljs-built_in { color: var(--cb-function) !important; }
      message-content code-block .hljs-number, message-content code-block .hljs-literal { color: var(--cb-number) !important; }
      message-content code-block .hljs-variable, message-content code-block .hljs-params, message-content code-block .hljs-template-variable { color: var(--cb-variable) !important; }
      message-content code-block .hljs-operator { color: var(--cb-operator) !important; }
      message-content code-block .hljs-tag, message-content code-block .hljs-name, message-content code-block .hljs-attribute { color: var(--cb-tag) !important; }
      message-content code-block .hljs-punctuation { color: var(--cb-punctuation) !important; }
    `;
  };
  applyCodeTheme(codeTheme());
  const updateAutoCodeTheme = () => {
    if (codeTheme() === 'auto') applyCodeTheme('auto');
  };
  // Observe ONLY class and data-theme (never style, so 60fps sidebar CSS-variable drag never rewrites stylesheets!)
  const themeObserver = new MutationObserver(updateAutoCodeTheme);
  const themeAttributes = { attributes: true, attributeFilter: ['class', 'data-theme'] };
  themeObserver.observe(document.documentElement, themeAttributes);
  if (document.body) themeObserver.observe(document.body, themeAttributes);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', updateAutoCodeTheme);

  const monoFallback = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, Consolas, "Liberation Mono", monospace';
  const codeFonts = {
    default: monoFallback,
    'jetbrains-mono': `"JetBrains Mono", ${monoFallback}`,
    'sf-mono': `"SF Mono", Menlo, Monaco, Consolas, ${monoFallback}`,
    'fira-code': `"Fira Code", ${monoFallback}`,
    'cascadia-code': `"Cascadia Code", "Cascadia Mono", ${monoFallback}`,
    menlo: `Menlo, Monaco, "Courier New", ${monoFallback}`,
    consolas: `Consolas, "Liberation Mono", "Courier New", ${monoFallback}`,
    'source-code-pro': `"Source Code Pro", ${monoFallback}`,
    hack: `Hack, "DejaVu Sans Mono", ${monoFallback}`,
    inconsolata: `Inconsolata, ${monoFallback}`,
    monaco: `Monaco, Menlo, ${monoFallback}`,
    'courier-new': `"Courier New", Courier, ${monoFallback}`,
  };
  const chatFonts = {
    system: 'system-ui, sans-serif',
    google: '"Google Sans Flex", "Google Sans Text", "Google Sans", sans-serif',
    inter: 'Inter, sans-serif',
    arial: 'Arial, sans-serif',
    helvetica: '"Helvetica Neue", Helvetica, sans-serif',
    georgia: 'Georgia, serif',
  };
  const fontStyle = document.createElement('style');
  document.head.append(fontStyle);
  const fontSize = (key, fallback) => {
    const n = Number(readPref(key, fallback));
    return Number.isInteger(n) && n >= 10 && n <= 30 ? n : fallback;
  };
  const fontFamily = (id, custom, choices, fallback) => {
    if (id === 'custom' && custom.trim() && CSS.supports('font-family', custom)) return `${custom}, ${fallback}`;
    return choices[id] || fallback;
  };
  const applyFonts = () => {
    const chatChoice = readPref('chatFont', '');
    const chatFamily = fontFamily(chatChoice, readPref('chatCustomFont', ''), chatFonts, 'system-ui, sans-serif');
    const codeChoice = readPref('codeFont', 'default');
    const codeFamily = codeChoice === ''
      ? '"Google Sans Code", monospace'
      : fontFamily(codeChoice, readPref('codeCustomFont', ''), codeFonts, monoFallback);
    const chatSize = fontSize('chatFontSize', 16);
    const codeSize = fontSize('codeFontSize', 12);
    fontStyle.textContent = `
      body message-content .markdown-main-panel { --gm-chat-font-size: ${chatSize}px; }
      body message-content .markdown-main-panel, body user-query .query-text, body input-area-v2 .ql-editor,
      body message-content .markdown-main-panel :is(p, li, h1, h2, h3, h4, h5, h6, td, th, blockquote):not(code-block *) {
        ${chatChoice ? `font-family: ${chatFamily} !important;` : ''}
      }
      body message-content .markdown-main-panel :is(p, li, td, th):not(code-block *),
      body user-query .query-text, body input-area-v2 .ql-editor { font-size: ${chatSize}px !important; line-height: 1.5 !important; }
      body message-content .markdown-main-panel h1 { font-size: ${chatSize * 1.6}px !important; }
      body message-content .markdown-main-panel h2 { font-size: ${chatSize * 1.4}px !important; }
      body message-content .markdown-main-panel h3 { font-size: ${chatSize * 1.2}px !important; }
      body message-content .markdown-main-panel h4 { font-size: ${chatSize * 1.1}px !important; }
      body message-content .markdown-main-panel :is(h5, h6) { font-size: ${chatSize}px !important; }
      body message-content .markdown-main-panel code:not(code-block code),
      body user-query .query-text code {
        font-family: ${codeFamily} !important; font-size: .82em !important; line-height: 1.2 !important;
        vertical-align: baseline !important; padding: .06em .28em !important; border: 0 !important; border-radius: 6px !important;
        background: rgba(127, 127, 127, .10) !important; color: inherit !important;
      }
      body message-content code-block pre code {
        font-family: ${codeFamily} !important;
        font-size: ${codeSize}px !important;
      }
    `;
  };
  applyFonts();

  const model = () => GM_getValue('model', '').trim();
  const thinking = () => GM_getValue('thinking', '').trim();

  const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
  const newChat = (path = location.pathname) => /^\/(?:u\/\d+\/)?(?:app\/?)?$/.test(path);
  const routeKey = (path = location.pathname) => (newChat(path) ? '__new_chat__' : path);
  const visible = el => el && el.getClientRects().length > 0;
  const picker = () => [...document.querySelectorAll('button[aria-label]')]
    .find(el => visible(el) && /^Open mode picker\b/i.test(el.getAttribute('aria-label')));
  const setPickerOpen = (button, open) => {
    if (button && (button.getAttribute('aria-expanded') === 'true') !== open) {
      const key = open ? 'ArrowDown' : 'Escape';
      const keyCode = open ? 40 : 27;
      button.dispatchEvent(new KeyboardEvent('keydown', {
        key, code: key, keyCode, which: keyCode, bubbles: true,
      }));
    }
  };
  const label = el => (el.querySelector('.label')?.textContent || el.textContent || '').trim().replace(/\s+/g, ' ');
  const options = () => [...document.querySelectorAll('[role="menuitemradio"]')].filter(visible);
  const showModelOptions = () => {
    // Gemini's fifth menu opening switches to a periodic picker without thinking controls.
    const listView = document.querySelector('bard-mode-switcher .periodic-compact-container .list-view-btn');
    if (visible(listView)) listView.click();
    return options().filter(el => el.hasAttribute('data-mode-id'));
  };
  const matching = (items, name) => items.find(el => label(el).toLowerCase() === name.toLowerCase());
  const matchesModel = (el, name) => {
    const wanted = name.toLowerCase();
    return label(el).toLowerCase() === wanted ||
      (el.innerText || '').split('\n').some(line => {
        const text = line.trim().toLowerCase();
        return text === wanted || text.replace(/^\d+(?:\.\d+)?\s+/, '') === wanted;
      });
  };

  const readCurrentPrefs = () => ({
    model: model(),
    thinking: thinking(),
    overlayCustomDefaults: Boolean(GM_getValue('overlayCustomDefaults', false)),
    overlayModel: String(GM_getValue('overlayModel', '') || '').trim(),
    overlayThinking: String(GM_getValue('overlayThinking', '') || '').trim(),
    codeTheme: codeTheme(),
    tableStyle: tableStyle(),
    chatFont: GM_getValue('chatFont', ''),
    chatFontSize: fontSize('chatFontSize', 16),
    chatCustomFont: GM_getValue('chatCustomFont', ''),
    codeFont: GM_getValue('codeFont', 'default'),
    codeFontSize: fontSize('codeFontSize', 12),
    codeCustomFont: GM_getValue('codeCustomFont', ''),
    widerResponses: widerResponses(),
    responseWidth: responseWidth(),
    hideComposerFade: hideComposerFade(),
    glassEffects: glassEffectsEnabled(),
    liquidGlassInput: readPref('liquidGlassInput', true),
    liquidGlassMenus: readPref('liquidGlassMenus', true),
    alwaysExpandMessages: alwaysExpandMessages(),
    hideFeedback: hideFeedback(),
    hideTooltips: hideTooltips(),
    hideGetApp: hideGetApp(),
    hideActivity: hideActivity(),
    hideLocation: hideLocation(),
    showHigherLimits: showHigherLimits(),
  });

  const readPickerChoices = async () => {
    await defaultsApplied;
    const deadline = Date.now() + 6000;
    const waitHere = async find => {
      while (Date.now() < deadline) {
        const value = find();
        if (value) return value;
        await sleep(80);
      }
      return null;
    };
    const button = await waitHere(picker);
    if (!button) return { models: [], thinkingLevels: [], pickerError: 'Model picker not found yet. Open a Gemini chat and click refresh.' };

    const conceal = document.createElement('style');
    conceal.textContent = 'bard-mode-switcher .cdk-overlay-popover, .cdk-overlay-pane:has([data-mode-id]) { opacity: 0 !important; pointer-events: none !important; }';
    document.head.append(conceal);
    const opened = button.getAttribute('aria-expanded') !== 'true';
    try {
      if (opened) setPickerOpen(button, true);
      const models = await waitHere(() => {
        const items = showModelOptions();
        return items.length ? items.map(el => ({
          name: label(el),
          description: (el.innerText || '').split('\n').map(s => s.trim()).filter(Boolean).join(' — '),
          disabled: el.getAttribute('aria-disabled') === 'true' || el.dataset.modeId?.startsWith('upsell_'),
        })) : null;
      });
      if (!models) {
        return { models: [], thinkingLevels: [], pickerError: 'Could not read models from Gemini picker.' };
      }
      let thinkingLevels = [];
      const submenu = [...document.querySelectorAll('[role="menuitem"]')]
        .find(el => visible(el) && el.getAttribute('value') === 'thinking_level');
      if (submenu) {
        let lastClick = 0;
        thinkingLevels = await waitHere(() => {
          if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastClick >= 260) {
            lastClick = Date.now();
            submenu.click();
          }
          const items = options().filter(el => !el.hasAttribute('data-mode-id'));
          return items.length ? items.map(el => ({
            name: label(el),
            disabled: el.getAttribute('aria-disabled') === 'true',
          })) : null;
        }) || [];
      }
      return { models, thinkingLevels, pickerError: '' };
    } finally {
      if (opened) setPickerOpen(button, false);
      const closeDeadline = Date.now() + 800;
      while (options().length && Date.now() < closeDeadline) {
        await sleep(25);
      }
      conceal.remove();
    }
  };

  globalThis.__miniGemSettingsBridge = {
    async getState(includePickerOptions) {
      const prefs = readCurrentPrefs();
      if (!includePickerOptions) return { prefs };
      const extra = await readPickerChoices();
      return { prefs, ...extra };
    },
    updatePrefs(patch) {
      if (!patch || typeof patch !== 'object') return;
      for (const [k, v] of Object.entries(patch)) {
        GM_setValue(k, v);
      }
      if ('widerResponses' in patch || 'responseWidth' in patch) {
        applyResponseWidth(widerResponses(), responseWidth());
        applyTableStyle(tableStyle());
      }
      if ('tableStyle' in patch) applyTableStyle(tableStyle());
      if ('hideComposerFade' in patch) applyComposerFade(hideComposerFade());
      if ('glassEffects' in patch || 'liquidGlassInput' in patch || 'liquidGlassMenus' in patch) {
        applyLiquidGlass();
        globalThis.__miniGemRefreshPopovers?.();
      }
      if ('alwaysExpandMessages' in patch) applyExpandMessages(alwaysExpandMessages());
      if ('hideFeedback' in patch) applyFeedbackVisibility(hideFeedback());
      if ('hideTooltips' in patch) applyTooltipVisibility(hideTooltips());
      if ('hideGetApp' in patch) applyGetAppVisibility(hideGetApp());
      if ('hideActivity' in patch || 'hideLocation' in patch) applySidebarFooterVisibility();
      if ('showHigherLimits' in patch) applyHigherLimitsIndicator(showHigherLimits());
      if ('codeTheme' in patch) applyCodeTheme(codeTheme());
      if ('chatFont' in patch || 'chatFontSize' in patch || 'chatCustomFont' in patch
        || 'codeFont' in patch || 'codeFontSize' in patch || 'codeCustomFont' in patch) {
        applyFonts();
      }
      if ('model' in patch || 'thinking' in patch) queueDefaults();
    },
  };

  // Delegate Settings to miniGem's native macOS Settings window.
  async function showSettings() {
    window.webkit?.messageHandlers?.miniGemOpenSettings?.postMessage({});
  }
  chrome.runtime.onMessage.addListener(message => {
    if (message?.type === 'gemini-refined:open-settings') void showSettings();
  });

  const buildSettingsMenuIcon = () => {
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('width', '20');
    svg.setAttribute('height', '20');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('stroke-width', '1.7');
    svg.setAttribute('stroke-linecap', 'round');
    svg.setAttribute('stroke-linejoin', 'round');
    for (const [x1, y1, x2, y2] of [[4, 7, 20, 7], [4, 12, 20, 12], [4, 17, 20, 17]]) {
      const line = document.createElementNS(ns, 'line');
      line.setAttribute('x1', String(x1));
      line.setAttribute('y1', String(y1));
      line.setAttribute('x2', String(x2));
      line.setAttribute('y2', String(y2));
      svg.append(line);
    }
    for (const [cx, cy] of [[9, 7], [15, 12], [11, 17]]) {
      const circle = document.createElementNS(ns, 'circle');
      circle.setAttribute('cx', String(cx));
      circle.setAttribute('cy', String(cy));
      circle.setAttribute('r', '2');
      circle.setAttribute('fill', 'var(--gem-sys-color--surface, #fff)');
      svg.append(circle);
    }
    return svg;
  };
  const settingsMenuSignature = /\b(?:usage limits|manage subscription|personal context|media watermark|developer mode|keyboard shortcuts|data (?:and|&) privacy|send feedback)\b/i;
  const isSettingsMenu = menu => {
    if (!menu || menu.querySelector('[data-mode-id]')) return false;
    if (menu.matches('.desktop-settings-menu')) return true;
    const text = menu.innerText || menu.textContent || '';
    if (!settingsMenuSignature.test(text)) return false;
    const hasPrefsOrPrivacy = /\b(?:preferences|data (?:and|&) privacy|account)\b/i.test(text);
    const itemCount = menu.querySelectorAll('[role="menuitem"], gem-menu-item').length;
    return hasPrefsOrPrivacy && itemCount >= 3;
  };
  const closeSettingsMenu = menu => {
    const esc = () => new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true });
    menu.dispatchEvent(esc());
    document.dispatchEvent(esc());
    document.querySelector('.cdk-overlay-backdrop')?.click();
    const trigger = document.querySelector('[aria-expanded="true"][aria-controls="' + CSS.escape(menu.id || '') + '"]')
      || document.querySelector('.mavatar-settings-button [aria-expanded="true"], [data-test-id="settings-and-help-button"][aria-expanded="true"]');
    if (trigger) trigger.dispatchEvent(esc());
  };
  const settingsUpsellStyle = document.createElement('style');
  settingsUpsellStyle.textContent = '[data-minigem-hide-upsell="1"] { display: none !important; }';
  document.head.append(settingsUpsellStyle);

  const hideSettingsUpgradeUpsell = menu => {
    if (!menu || !isSettingsMenu(menu)) return;
    const scope = menu.closest('.cdk-overlay-pane, [popover]') || menu;
    const candidates = scope.querySelectorAll('a, button, [role="menuitem"], gem-menu-item, [class*="upsell"], [data-test-id*="upsell"]');
    for (const el of candidates) {
      if (el.hasAttribute('data-minigem-hide-upsell')) continue;
      const text = (el.textContent || '').replace(/\s+/g, ' ').trim();
      if (!/\bupgrade\s+to\s+google\s+ai\b/i.test(text) && !/^upgrade\s+to\s+(?:gemini\s+advanced|google\s+ai)\b/i.test(text)) continue;
      // Walk up through tight single-child wrappers inside the settings overlay so no empty footer padding remains
      let target = el;
      let cur = el.parentElement;
      while (cur && cur !== scope && cur !== menu && !cur.matches('.mat-mdc-menu-content, gem-menu, [role="menu"]')) {
        const otherItems = [...cur.querySelectorAll('a, button, [role="menuitem"], gem-menu-item')]
          .filter(n => n !== el && !el.contains(n) && !n.hasAttribute('data-minigem-hide-upsell'));
        if (otherItems.length > 0) break;
        target = cur;
        cur = cur.parentElement;
      }
      target.setAttribute('data-minigem-hide-upsell', '1');
      // Also hide a trailing/leading divider immediately adjacent to an otherwise-empty upsell footer
      const prev = target.previousElementSibling;
      if (prev && prev.matches('hr, mat-divider, .mat-divider, [role="separator"]') && !target.nextElementSibling) {
        prev.setAttribute('data-minigem-hide-upsell', '1');
      }
    }
  };

  const injectSettingsMenuItem = menu => {
    if (!visible(menu) || !isSettingsMenu(menu)) return;
    hideSettingsUpgradeUpsell(menu);
    if (menu.querySelector('[data-gemini-refined-settings-item]')) return;
    const isMatMenu = menu.matches('.mat-mdc-menu-panel');
    if (isMatMenu && menu.querySelector(themeMenuItem)) {
      // Material's arrow navigation still steps through CSS-hidden items.
      menu.addEventListener('keydown', event => {
        if (!event.isTrusted || (event.key !== 'ArrowUp' && event.key !== 'ArrowDown')) return;
        const focused = event.target.closest('[role="menuitem"]');
        if (!focused || focused.closest('[role="menu"]') !== menu) return;
        const rows = [...menu.querySelectorAll('[role="menuitem"]')];
        if (!rows[rows.indexOf(focused) + (event.key === 'ArrowDown' ? 1 : -1)]?.matches(themeMenuItem)) return;
        queueMicrotask(() => {
          if (document.activeElement !== focused) return;
          focused.dispatchEvent(new KeyboardEvent('keydown', {
            key: event.key, code: event.code, keyCode: event.keyCode, bubbles: true, cancelable: true,
          }));
        });
      });
    }
    const container = (isMatMenu && menu.querySelector('.mat-mdc-menu-content')) || menu;
    const item = document.createElement('button');
    item.type = 'button';
    item.setAttribute('role', 'menuitem');
    item.setAttribute('tabindex', '0');
    item.setAttribute('data-gemini-refined-settings-item', 'true');
    const iconWrap = document.createElement('span');
    iconWrap.className = 'gr-settings-icon';
    iconWrap.setAttribute('aria-hidden', 'true');
    iconWrap.append(buildSettingsMenuIcon());
    if (isMatMenu) {
      item.className = 'mat-mdc-menu-item mat-focus-indicator lm-enabled lm-menu-item-theme';
      const textSpan = document.createElement('span');
      textSpan.className = 'mat-mdc-menu-item-text';
      const badgeWrap = document.createElement('div');
      badgeWrap.className = 'menu-entry-with-badge';
      const labelSpan = document.createElement('span');
      labelSpan.className = 'gds-body-s gem-menu-item-label';
      labelSpan.textContent = 'Settings';
      badgeWrap.append(labelSpan);
      textSpan.append(iconWrap, badgeWrap);
      item.append(textSpan);
    } else {
      item.className = 'gr-gem-menu-item';
      const labelSpan = document.createElement('span');
      labelSpan.className = 'gr-settings-label';
      labelSpan.textContent = 'Settings';
      // Match sibling gem-menu-item spacing and typography dynamically.
      const sibling = container.querySelector('gem-menu-item, [role="menuitem"]');
      const siblingBox = sibling?.querySelector('gem-menu-item-content') || sibling;
      const siblingLabel = sibling?.querySelector('.label, .gem-menu-item-label') || siblingBox;
      if (siblingBox && siblingBox.getBoundingClientRect().height > 0) {
        const cs = getComputedStyle(siblingBox);
        item.style.padding = cs.padding;
        item.style.borderRadius = cs.borderRadius;
        item.style.minHeight = cs.minHeight !== 'auto' && cs.minHeight !== '0px' ? cs.minHeight : `${Math.round(siblingBox.getBoundingClientRect().height)}px`;
        if (cs.gap && cs.gap !== 'normal') {
          item.style.gap = cs.gap;
          iconWrap.style.marginRight = '0';
        }
      }
      if (siblingLabel) {
        const lcs = getComputedStyle(siblingLabel);
        labelSpan.style.fontFamily = lcs.fontFamily;
        labelSpan.style.fontSize = lcs.fontSize;
        labelSpan.style.fontWeight = lcs.fontWeight;
        labelSpan.style.lineHeight = lcs.lineHeight;
        labelSpan.style.color = lcs.color;
      }
      item.append(iconWrap, labelSpan);
    }
    item.addEventListener('click', event => {
      event.preventDefault();
      event.stopPropagation();
      closeSettingsMenu(menu);
      setTimeout(() => void showSettings(), 60);
    });
    const menuItems = [...container.querySelectorAll('gem-menu-item, [role="menuitem"]')];
    const afterAnchor = menuItems.find(el => /\bkeyboard shortcuts\b/i.test(el.textContent || ''))
      || menuItems.find(el => /\bdeveloper mode\b/i.test(el.textContent || ''));
    const afterTarget = afterAnchor?.closest('.nested-menu-item-wrapper') || afterAnchor;
    if (afterTarget && container.contains(afterTarget)) {
      afterTarget.insertAdjacentElement('afterend', item);
      return;
    }
    const headers = [...container.querySelectorAll('.settings-menu-section-header, .gem-menu-header, [role="presentation"]')];
    const dataHeader = headers.find(h => /^\s*data\s*(?:&|and)\s*privacy\s*$/i.test(h.textContent || ''));
    if (dataHeader) dataHeader.insertAdjacentElement('beforebegin', item);
    else container.append(item);
  };
  const hideOpenInMacAppItem = menu => {
    if (!menu) return;
    for (const el of menu.querySelectorAll('gem-menu-item, [role="menuitem"], button, a')) {
      if (el.hasAttribute('data-minigem-hide-upsell')) continue;
      const clone = el.cloneNode(true);
      clone.querySelectorAll('mat-icon, svg, .cdk-visually-hidden, .sr-only').forEach(n => n.remove());
      const text = (clone.textContent || '').replace(/\s+/g, ' ').trim();
      if (!/^open\s+in\s+(?:mac|desktop)\s+app$/i.test(text)) continue;
      let target = el;
      let cur = el.parentElement;
      while (cur && cur !== menu && !cur.matches('.mat-mdc-menu-content, gem-menu, [role="menu"]')) {
        const otherItems = [...cur.querySelectorAll('gem-menu-item, [role="menuitem"], button, a')]
          .filter(n => n !== el && !el.contains(n) && !n.hasAttribute('data-minigem-hide-upsell'));
        if (otherItems.length > 0) break;
        target = cur;
        cur = cur.parentElement;
      }
      target.setAttribute('data-minigem-hide-upsell', '1');
    }
  };

  // Keep Gemini's playback handler and per-reply menu ownership. The actual
  // menu item only exists after Angular opens the corresponding More menu.
  const replyActions = 'model-response message-actions';
  const moreSelector = '[data-test-id="more-menu-button"] button, button[aria-label="Show more options" i], button[aria-label="More options" i]';
  const listenItem = menu => [...menu.querySelectorAll('gem-menu-item, [role="menuitem"]')].find(item => {
    const label = item.getAttribute('aria-label') || item.querySelector('.label')?.textContent || item.textContent;
    return /^(listen|read aloud)$/i.test(label.trim());
  });
  const ownedMenu = more => document.getElementById(more.getAttribute('aria-controls') || more.getAttribute('aria-owns') || '');

  const playReply = (button, more) => {
    if (!more || button.disabled || more.disabled) return;
    button.disabled = true;
    let menu;
    const finish = () => {
      observer.disconnect();
      clearTimeout(timeout);
      button.disabled = false;
      menu?.removeAttribute('data-minigem-listen-opening');
    };
    const select = () => {
      if (!more.isConnected || compactLayout.matches) return finish();
      const owned = ownedMenu(more);
      if (!owned) return;
      menu = owned;
      menu.setAttribute('data-minigem-listen-opening', '');
      const item = listenItem(menu);
      if (!item || item.matches(':disabled, [aria-disabled="true"]')) return;
      finish();
      item.click();
      button.focus({ preventScroll: true });
    };
    const observer = new MutationObserver(select);
    const timeout = setTimeout(finish, 1500);
    observer.observe(document.body, { childList: true, subtree: true, attributes: true,
      attributeFilter: ['aria-controls', 'aria-owns', 'disabled', 'aria-disabled'] });
    if (more.getAttribute('aria-expanded') !== 'true') more.click();
    select();
  };

  const syncReplyListen = actions => {
    const more = actions.querySelector(moreSelector);
    const existing = actions.querySelector('.minigem-reply-listen');
    if (!more || actions.querySelector('button[aria-label="Listen" i]:not(.minigem-reply-listen), tts-control button')) {
      existing?.remove();
      return;
    }
    // More may be nested in a menu component. Insert at the same level as Copy.
    let anchor = more.closest('gem-icon-button') || more;
    const copy = actions.querySelector('button[aria-label="Copy" i]');
    while (copy && anchor.parentElement !== actions && !anchor.parentElement.contains(copy)) {
      anchor = anchor.parentElement;
    }
    if (existing && existing.nextElementSibling === anchor) return;
    existing?.remove();
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'minigem-reply-listen';
    button.title = 'Listen';
    button.setAttribute('aria-label', 'Listen');
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('width', '18');
    svg.setAttribute('height', '18');
    svg.setAttribute('aria-hidden', 'true');
    const path = document.createElementNS(svg.namespaceURI, 'path');
    path.setAttribute('d', 'M3 9h4l5-4v14l-5-4H3Z M16 8a6 6 0 0 1 0 8 M19 5a10 10 0 0 1 0 14');
    path.setAttribute('fill', 'none');
    path.setAttribute('stroke', 'currentColor');
    path.setAttribute('stroke-width', '1.8');
    path.setAttribute('stroke-linejoin', 'round');
    path.setAttribute('stroke-linecap', 'round');
    svg.append(path);
    button.append(svg);
    button.addEventListener('click', () => playReply(button, actions.querySelector(moreSelector)));
    anchor.before(button);
  };
  const replyObserver = new MutationObserver(records => {
    const changed = new Set();
    for (const record of records) {
      const actions = record.target.closest(replyActions);
      if (actions) changed.add(actions);
      else for (const node of record.addedNodes) {
        if (node.nodeType !== Node.ELEMENT_NODE) continue;
        if (node.matches(replyActions)) changed.add(node);
        node.querySelectorAll(replyActions).forEach(el => changed.add(el));
      }
    }
    changed.forEach(syncReplyListen);
  });
  const updateReplyActions = () => {
    replyObserver.disconnect();
    if (compactLayout.matches) return;
    document.querySelectorAll(replyActions).forEach(syncReplyListen);
    replyObserver.observe(document.body, { childList: true, subtree: true });
  };
  compactLayout.addEventListener('change', updateReplyActions);
  updateReplyActions();

  let settingsMenuFrame = 0;
  const syncSettingsMenus = () => {
    settingsMenuFrame = 0;
    const menus = new Set(document.querySelectorAll('.cdk-overlay-pane [role="menu"], .mat-mdc-menu-panel, gem-menu[role="menu"]'));
    try {
      document.querySelectorAll('[popover]:popover-open').forEach(p => menus.add(p));
    } catch (_) {}
    if (!compactLayout.matches && menus.size) {
      for (const more of document.querySelectorAll('message-actions button:is([aria-controls], [aria-owns])')) {
        if (!more.matches(moreSelector) || !more.closest('message-actions').querySelector('.minigem-reply-listen')) continue;
        const menu = ownedMenu(more);
        if (menu) listenItem(menu)?.setAttribute('data-minigem-listen-item', '');
      }
    }
    for (const menu of menus) {
      hideOpenInMacAppItem(menu);
      injectSettingsMenuItem(menu);
    }
  };
  const scheduleSettingsMenuSync = () => {
    if (!settingsMenuFrame) settingsMenuFrame = requestAnimationFrame(syncSettingsMenus);
  };
  const settingsMenuObserver = new MutationObserver(records => {
    const relevant = records.some(record => {
      if (record.type === 'attributes') return record.target.matches('[role="menu"]');
      if (record.target.nodeType === Node.ELEMENT_NODE && record.target.closest('[role="menu"]')) return true;
      return [...record.addedNodes].some(node =>
        node.nodeType === Node.ELEMENT_NODE &&
        (node.matches('[role="menu"], .cdk-overlay-pane, gem-menu-item') || node.querySelector('[role="menu"], gem-menu-item')));
    });
    if (relevant) scheduleSettingsMenuSync();
  });
  let observedOverlayRoot = null;
  const attachSettingsMenuObserver = () => {
    const container = document.querySelector('.cdk-overlay-container');
    if (container && container !== observedOverlayRoot) {
      settingsMenuObserver.disconnect();
      observedOverlayRoot = container;
      settingsMenuObserver.observe(container, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-visible'] });
    } else if (!observedOverlayRoot && document.body) {
      observedOverlayRoot = document.body;
      settingsMenuObserver.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-visible'] });
    }
  };
  attachSettingsMenuObserver();
  setTimeout(attachSettingsMenuObserver, 800);
  document.addEventListener('toggle', scheduleSettingsMenuSync, true);
  syncSettingsMenus();

  async function apply(key) {
    if (routeKey() !== key) return;
    const desiredModel = newChat() ? model() : '';
    const desiredThinking = thinking();
    if (!desiredModel && !desiredThinking) return;
    const waitFor = async (find, deadline) => {
      while (Date.now() < deadline && routeKey() === key) {
        const result = find();
        if (result) return result;
        await sleep(100);
      }
      return null;
    };
    const deadline = Date.now() + 15000;
    let button = await waitFor(picker, deadline);
    if (!button) return;
    // Do not interfere with a menu the user already opened.
    if (button.getAttribute('aria-expanded') === 'true') return;
    // Keep Gemini's menus laid out and clickable, but invisible while applying defaults.
    const conceal = document.createElement('style');
    conceal.textContent = 'bard-mode-switcher .cdk-overlay-popover { opacity: 0 !important; }';
    document.head.append(conceal);
    try {
      let lastOpenAttempt = 0;
      if (!await waitFor(() => {
        const current = picker();
        if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
          lastOpenAttempt = Date.now();
          setPickerOpen(current, true);
        }
        return showModelOptions().length;
      }, deadline)) return;

      if (desiredModel) {
        const choice = options().find(el => el.hasAttribute('data-mode-id') && matchesModel(el, desiredModel));
        if (!choice || choice.getAttribute('aria-disabled') === 'true' || choice.dataset.modeId?.startsWith('upsell_')) {
          console.warn('[Gemini defaults] Model unavailable:', desiredModel);
          return;
        }
        if (choice.getAttribute('aria-checked') !== 'true') {
          choice.click();
          button = await waitFor(picker, deadline);
          if (!button) return;
          await waitFor(() => button.getAttribute('aria-expanded') !== 'true', deadline);
          lastOpenAttempt = 0;
          if (!await waitFor(() => {
            const current = picker();
            if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
              lastOpenAttempt = Date.now();
              setPickerOpen(current, true);
            }
            return showModelOptions().some(el => el.getAttribute('aria-checked') === 'true' && matchesModel(el, desiredModel));
          }, deadline)) {
            console.warn('[Gemini defaults] Could not confirm model:', desiredModel);
            return;
          }
        }
      }
      if (desiredThinking) {
        const submenu = await waitFor(() => [...document.querySelectorAll('[role="menuitem"]')].find(el => visible(el) && el.getAttribute('value') === 'thinking_level'), deadline);
        if (!submenu) {
          console.warn('[Gemini defaults] Thinking level unavailable for this model.');
          return;
        }
        let lastSubClick = 0;
        const levelOptions = await waitFor(() => {
          if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastSubClick >= 300) {
            lastSubClick = Date.now();
            submenu.click();
          }
          const items = options().filter(el => !el.hasAttribute('data-mode-id'));
          return items.length ? items : null;
        }, deadline);
        const choice = levelOptions && matching(levelOptions, desiredThinking);
        if (!choice || choice.getAttribute('aria-disabled') === 'true') {
          console.warn('[Gemini defaults] Thinking level unavailable:', desiredThinking);
          return;
        }
        if (choice.getAttribute('aria-checked') !== 'true') {
          choice.click();
          // Let Gemini commit the selection before dismissing its menu.
          await waitFor(() => picker()?.getAttribute('aria-expanded') !== 'true', deadline);
        }
      }
    } finally {
      if (routeKey() === key) setPickerOpen(picker(), false);
      const closeDeadline = Date.now() + 1000;
      while (options().length && Date.now() < closeDeadline) {
        await sleep(25);
      }
      conceal.remove();
    }
  }

  let defaultsApplied = Promise.resolve();
  function queueDefaults() {
    const key = routeKey();
    defaultsApplied = defaultsApplied.then(() => apply(key));
  }

  const sendUrlQuery = () => {
    let url;
    try { url = new URL(location.href); } catch { return; }
    const query = url.searchParams.get('q');
    if (query === null || !query.trim()) return;
    const prompt = query.trim();
    const stripQuery = () => {
      const current = new URL(location.href);
      if (current.searchParams.has('q')) {
        current.searchParams.delete('q');
        history.replaceState(history.state, '', current);
      }
    };
    stripQuery();
    const deadline = Date.now() + 15000;
    const trySend = async () => {
      const box = document.querySelector('[aria-label="Enter a prompt for Gemini"]');
      if (!box) {
        if (Date.now() < deadline) setTimeout(trySend, 100);
        return;
      }
      await defaultsApplied.catch(() => {});
      await sleep(200);
      box.focus();
      box.textContent = '';
      box.textContent = prompt;
      box.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: prompt }));
      const pressSend = () => {
        const button = document.querySelector('button[aria-label="Send message"]');
        if (button && !button.disabled) {
          button.click();
          const cleanup = setInterval(stripQuery, 200);
          setTimeout(() => clearInterval(cleanup), 10000);
        }
        else if (Date.now() < deadline) setTimeout(pressSend, 100);
      };
      pressSend();
    };
    setTimeout(trySend, 250);
  };
  sendUrlQuery();

  let previousRoute = null;
  function checkRoute() {
    const key = routeKey();
    if (key !== previousRoute) {
      previousRoute = key;
      if (newChat()) queueDefaults();
    }
  }
  const origPushState = history.pushState;
  history.pushState = function (...args) {
    const r = origPushState.apply(this, args);
    checkRoute();
    return r;
  };
  const origReplaceState = history.replaceState;
  history.replaceState = function (...args) {
    const r = origReplaceState.apply(this, args);
    checkRoute();
    return r;
  };
  window.addEventListener('popstate', checkRoute);
  checkRoute();
})();

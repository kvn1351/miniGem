// Runs in a private WKContentWorld for the main miniGem window.
// No native functions are exposed to the page.
(() => {
  if (location.origin !== 'https://gemini.google.com') return;
  const isChat = () => /^\/(?:u\/\d+\/)?(?:$|app(?:\/|$))/.test(location.pathname);
  const isNew = () => /^\/(?:u\/\d+\/)?(?:app\/?)?$/.test(location.pathname);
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

  // --- Native macOS Translucent Glass Sidebar ---
  const sidebarStyle = document.createElement('style');
  sidebarStyle.id = 'minigem-macos-glass-sidebar';
  sidebarStyle.textContent = `
    /* Transparent shell & sidebar so AppKit NSVisualEffectView / NSGlassEffectView shines through */
    html,
    body,
    chat-app,
    #app-root,
    bard-sidenav-container,
    mat-sidenav-container,
    .mat-drawer-container,
    bard-sidenav,
    mat-sidenav,
    .mat-drawer,
    .mat-drawer-inner-container,
    side-navigation-content,
    side-navigation-v2,
    .sidenav-with-history-container,
    .side-nav-container,
    .overflow-container,
    bard-sidenav .desktop-controls,
    bard-sidenav .top-bar,
    bard-sidenav .bottom-container,
    bard-sidenav .side-nav-footer,
    bard-sidenav .side-nav-action-button-container,
    bard-sidenav .conversations-container,
    bard-sidenav .gems-list-container,
    side-navigation-content > div,
    side-navigation-content .conversations-container,
    side-navigation-content .gems-list-container,
    side-navigation-content .bottom-container,
    side-navigation-content .top-bar {
      background: transparent !important;
      background-color: transparent !important;
    }

    /* Subtle native macOS sidebar hairline divider & translucent tint */
    bard-sidenav,
    mat-sidenav,
    .mat-drawer {
      border-right: 1px solid color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 11%, transparent) !important;
      box-shadow: none !important;
    }

    /* Soft macOS-style hover & active pills inside the glass sidebar */
    bard-sidenav .conversation:hover,
    bard-sidenav .conversation.selected,
    bard-sidenav [role="listitem"]:hover,
    side-navigation-content .conversation:hover,
    side-navigation-content .conversation.selected,
    side-navigation-content .side-nav-action-button:hover {
      background-color: color-mix(in srgb, var(--gem-sys-color--on-surface, #1f1f1f) 9%, transparent) !important;
      backdrop-filter: none !important;
    }

    /* Clear the macOS window traffic-light buttons in the top-left */
    bard-sidenav side-navigation-content,
    bard-sidenav .sidenav-with-history-container,
    side-navigation-v2 {
      padding-top: 34px !important;
      box-sizing: border-box !important;
    }

    /* Keep the main chat canvas cleanly opaque so only the sidebar shows desktop translucency */
    mat-sidenav-content,
    .mat-drawer-content,
    chat-window,
    main {
      background-color: var(--gem-sys-color--surface, #ffffff) !important;
    }

    /* When sidebar is hidden/overlaid on narrow viewports, offset the top-left menu icon past traffic lights */
    html.minigem-sidebar-hidden top-bar-actions .left-section,
    html.minigem-sidebar-hidden .top-bar-actions .left-section,
    html.minigem-sidebar-hidden bard-mode-switcher,
    html.minigem-sidebar-hidden .mobile-controls {
      padding-left: 68px !important;
    }
  `;
  (document.head || document.documentElement).appendChild(sidebarStyle);

  // Sync sidebar geometry & light/dark theme to Swift for native NSGlassEffectView / NSAppearance
  const postLayout = () => {
    try {
      const handler = window.webkit?.messageHandlers?.miniGemLayout;
      if (!handler) return;
      const sidenav = document.querySelector('bard-sidenav, mat-sidenav, side-navigation-content');
      const rect = sidenav ? sidenav.getBoundingClientRect() : null;
      const sidebarWidth = rect && rect.width > 4 && rect.right > 4 ? Math.round(Math.max(0, rect.right)) : 0;
      document.documentElement.classList.toggle('minigem-sidebar-hidden', sidebarWidth < 20);

      // Detect Gemini's current theme from class or surface luminance
      let isDark = document.body?.classList.contains('dark-theme')
        || document.documentElement.classList.contains('dark-theme')
        || document.body?.getAttribute('data-theme') === 'dark';
      if (!isDark) {
        const surfaceEl = document.querySelector('chat-window, mat-sidenav-content, main') || document.body;
        const bg = surfaceEl ? getComputedStyle(surfaceEl).backgroundColor : '';
        const match = bg.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
        if (match) {
          const lum = 0.299 * Number(match[1]) + 0.587 * Number(match[2]) + 0.114 * Number(match[3]);
          isDark = lum < 128;
        }
      }
      handler.postMessage({ sidebarWidth, isDark });
    } catch (_) {}
  };

  let layoutTimer = null;
  const scheduleLayout = () => {
    if (layoutTimer) return;
    layoutTimer = requestAnimationFrame(() => {
      layoutTimer = null;
      postLayout();
    });
  };

  const observeLayout = () => {
    postLayout();
    const ro = new ResizeObserver(scheduleLayout);
    const mo = new MutationObserver(() => {
      const sidenav = document.querySelector('bard-sidenav, mat-sidenav, side-navigation-content');
      if (sidenav && !sidenav.dataset.minigemObserved) {
        sidenav.dataset.minigemObserved = '1';
        ro.observe(sidenav);
      }
      scheduleLayout();
    });
    if (document.body) {
      mo.observe(document.body, { attributes: true, attributeFilter: ['class', 'style', 'data-theme'], childList: true, subtree: true });
    }
    window.addEventListener('resize', scheduleLayout, { passive: true });
    // Periodic fallback during initial Angular hydration
    setTimeout(postLayout, 300);
    setTimeout(postLayout, 1000);
    setTimeout(postLayout, 2500);
  };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', observeLayout, { once: true });
  else observeLayout();

  // Allow dragging the native macOS window from empty top-bar whitespace
  document.addEventListener('mousedown', (event) => {
    if (event.button !== 0 || event.clientY > 44) return;
    const interactive = event.target?.closest?.('button, a, input, textarea, [contenteditable="true"], [role="button"], [role="menuitem"], mat-icon, select');
    if (interactive) return;
    window.webkit?.messageHandlers?.miniGemWindowDrag?.postMessage({});
  }, true);

  let openSettings;
  const chrome = { runtime: { onMessage: { addListener(fn) { openSettings = fn; } } } };
  globalThis.miniGem = async (action, value) => {
    if (!isChat()) return 'Open a Gemini chat first.';
    if (action === 'upload-access') return signIn() ? 'sign-in-required' : '';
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
    if (action === 'voice-start' || action === 'voice-stop') {
      const mic = document.querySelector('.speech_dictation_mic_button button, button[aria-label^="Dictate"], button[aria-label="Use microphone"]');
      if (!mic || mic.disabled || mic.getAttribute('aria-disabled') === 'true' || !mic.getClientRects().length) return 'waiting';
      const listening = mic.getAttribute('aria-pressed') === 'true';
      if (listening === (action === 'voice-stop')) mic.click();
      return '';
    }
    const screenshot = action === 'screenshot';
    if (!screenshot && action !== 'paste-image') return 'Unknown Gemini action.';
    if (!screenshot && !editor()?.contains(document.activeElement)) return 'native-paste';
    if (signIn()) return 'sign-in-required';
    if (attaching) return 'Wait for the current image upload to finish.';
    const path = location.pathname;
    attaching = true;
    try {
      const input = screenshot ? await wait(() => editor() && imageInput()) : imageInput();
      if (location.pathname !== path) return '';
      const box = editor();
      if (!input || !box) return 'Gemini’s image uploader is unavailable. Try again in a Gemini chat.';
      if (screenshot && signIn()) return 'sign-in-required';
      const existing = new Set(previews());
      if (screenshot && (!isNew() || box.textContent.trim() || existing.size)) {
        return 'Screenshot cancelled: open a new, empty Gemini chat.';
      }

      // Both native sources use the same file input as Gemini’s Upload files command.
      const raw = atob(value.base64);
      const bytes = new Uint8Array(raw.length);
      for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
      const data = new DataTransfer();
      data.items.add(new File([bytes], value.name, { type: value.mimeType }));
      input.files = data.files;
      input.dispatchEvent(new Event('change', { bubbles: true }));
      if (screenshot) box.focus();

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
})();

(() => {
  const root = document.documentElement;
  const style = document.createElement('style');
  style.textContent = `
    html.minigem-compact {
      --compact-surface: light-dark(#fafafa, #111111);
      --compact-input: light-dark(#fff, #090a0e);
      --compact-control: light-dark(#eaeaec, #272727);
      --compact-outline: light-dark(#0002, #fff2);
      --compact-glow: light-dark(#dce6ff, #172653);
      background: var(--compact-surface) !important;
    }
    .minigem-compact chat-app { background: var(--compact-surface) !important; }
    .minigem-compact chat-app:has(.input-area-container.is-zero-state) {
      background: radial-gradient(ellipse 90% 38% at 55% 66%, var(--compact-glow), transparent 100%),
        var(--compact-surface) !important;
    }
    .minigem-compact .side-nav-menu-button.hide-on-print:has(side-nav-menu-button) {
      top: 0 !important;
      left: 74px !important;
    }
    .minigem-compact :is(side-nav-menu-button button, .minigem-compact-expand,
      top-bar-actions .right-section :is(gem-icon-button button, button[aria-label*="temporary chat" i],
        button[data-test-id*="temp-chat"], button[data-test-id*="temporary-chat"])) {
      box-sizing: border-box;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 32px !important;
      height: 32px !important;
      min-width: 32px !important;
      min-height: 32px !important;
      padding: 0 !important;
      border: 1px solid var(--compact-outline) !important;
      border-radius: 999px !important;
      background: var(--compact-control) !important;
      color: inherit;
      cursor: pointer;
    }
    .minigem-compact side-nav-menu-button button::after {
      content: '';
      position: absolute;
      inset: 0;
      margin: auto;
      box-sizing: border-box;
      width: 12px;
      height: 12px;
      border: 1.4px solid currentColor;
      border-radius: 3px;
      background: linear-gradient(currentColor, currentColor) 3px center / 1px 7px no-repeat;
      pointer-events: none;
    }
    .minigem-compact side-nav-menu-button button :is(mat-icon, gem-icon, svg) { visibility: hidden; }
    .minigem-compact top-bar-actions { top: 0 !important; right: 6px !important; }
    /* Google's titlebar avatar is separate from the account link in Gemini's drawer. */
    .minigem-compact body:not(.viewer-signed-out) .gb_1d:has(.gb_C) { display: none !important; }
    .minigem-compact top-bar-actions .right-section { align-items: center; gap: 6px; }
    .minigem-compact top-bar-actions desktop-get-app-button { display: none !important; }
    .minigem-compact :is(top-bar-actions .right-section, .text-input-field) :is(gem-icon-button mat-icon, gem-icon-button svg, .minigem-compact-expand svg) {
      width: 17px !important;
      height: 17px !important;
      font-size: 17px !important;
      line-height: 17px !important;
    }

    /* Preserve Gemini's mobile drawer behavior but use desktop-sized rows and icons. */
    .minigem-compact mat-sidenav.mat-drawer-over { width: min(272px, 70vw) !important; }
    .minigem-compact mat-sidenav.mat-drawer-over side-navigation-content { width: 100% !important; }
    .minigem-compact mat-sidenav.mat-drawer-over .sidenav-with-history-container.mobile {
      box-sizing: border-box;
      width: 100% !important;
      height: 100% !important;
      padding-top: 26px;
      zoom: .82;
    }

    /* Compose in place: keep Gemini's own Quill editor, attachment previews and action handlers. */
    .minigem-compact input-area-v2:has(.trailing-actions-wrapper) {
      box-sizing: border-box !important;
      background: var(--compact-input) !important;
      border: 1px solid var(--compact-outline) !important;
      border-radius: 18px !important;
      box-shadow: none !important;
    }
    .minigem-compact .text-input-field:has(> .leading-actions-wrapper):has(> .trailing-actions-wrapper) {
      box-sizing: border-box !important;
      grid-template-columns: max-content minmax(0, 1fr) auto !important;
      grid-template-areas: 'file-preview file-preview file-preview' 'text-input text-input text-input'
        'leading-actions . trailing-actions' !important;
      align-items: center !important;
      gap: 0 !important;
      padding: 4px 8px !important;
      min-height: 76px !important;
    }
    .minigem-compact .text-input-field > .single-line-format {
      min-height: 32px !important;
      align-items: center;
      padding: 0 4px !important;
    }
    .minigem-compact .text-input-field > .trailing-actions-wrapper {
      align-items: center;
      gap: 2px;
    }
    html.minigem-compact body input-area-v2 .ql-editor {
      font-size: 14px !important;
      line-height: 20px !important;
    }
    html.minigem-compact body input-area-v2 .ql-editor.ql-blank::before {
      font: inherit !important;
      font-optical-sizing: inherit !important;
      font-variation-settings: inherit !important;
      color: var(--gem-sys-color--on-surface-variant) !important;
      inset-block: 0 auto !important;
      transform: none !important;
    }
    .minigem-compact .text-input-field :is(.leading-actions-wrapper, .trailing-actions-wrapper) gem-icon-button > button {
      width: 34px !important;
      height: 34px !important;
    }
    .minigem-compact .minigem-composer-model { display: flex !important; color: inherit; }
    .minigem-compact .minigem-composer-model :is(bard-logo, .logo-pill-dropdown-icon) { display: none !important; }
    .minigem-compact .trailing-actions-wrapper :is(.gds-mode-switch-button > button, button.input-area-switch) {
      height: 34px !important;
      min-height: 34px !important;
      padding-inline: 6px !important;
    }
    .minigem-compact .trailing-actions-wrapper .input-buttons-wrapper-bottom:has(.speech_dictation_mic_button) {
      min-inline-size: 0 !important;
    }
    .minigem-compact .trailing-actions-wrapper .mic-button-container:has(.speech_dictation_mic_button) {
      width: auto !important;
      padding-inline-start: 0 !important;
    }
    .minigem-compact .text-input-field :is(.logo-pill-text, .logo-pill-text > *, .input-area-switch .mdc-button__label) {
      font-size: 13px !important;
      line-height: 18px !important;
    }
    .minigem-compact .input-buttons-wrapper-bottom button[aria-label*="Gemini Live" i] {
      border-radius: 50%;
      background: light-dark(#dce6ff, #2946a0);
    }

    /* Match Gemini's menu breakpoint, which also covers widths above miniGem's compact layout. */
    @media (max-width: 959.98px) {
      .cdk-overlay-pane {
        --gem-menu-item-font-size: var(--gem-sys-typography-type-scale--body-s-font-size, 13px);
        --gem-menu-item-line-height: var(--gem-sys-typography-type-scale--body-s-line-height, 17px);
        --gem-menu-item-leading-size-mobile: var(--gem-sys-spacing--xl, 20px);
      }
      .cdk-overlay-pane gem-menu-item-content .lm-icon-l {
        width: 1.25rem;
        height: 1.25rem;
        font-size: 1.25rem;
        line-height: 1.25rem;
      }
    }

    /* Only the empty chat is centered. Conversations keep their scrolling pane and bottom composer. */
    .minigem-compact .chat-container:has(> input-container .input-area-container.is-zero-state):has(.zero-state-container) {
      display: grid !important;
      grid-template-columns: minmax(0, 1fr);
      grid-template-rows: minmax(0, .78fr) auto auto minmax(0, 1.22fr);
      align-content: center;
      overflow-y: auto;
    }
    .minigem-compact .chat-container:has(.input-area-container.is-zero-state):has(.zero-state-container) chat-window-content {
      display: contents;
    }
    .minigem-compact .chat-container:has(.input-area-container.is-zero-state):has(.zero-state-container) #chat-history {
      grid-row: 2;
      /* This centered scroller starts at the greeting, so its scroll fade masks the logo. */
      mask-image: none !important;
    }
    .minigem-compact .chat-container:has(.input-area-container.is-zero-state):has(.zero-state-container)
      :is(#chat-history, #chat-history > infinite-scroller, .zero-state-container, modular-zero-state,
          modular-zero-state > .modular-zero-state-container, .top-section-container) {
      position: relative !important;
      inset: auto !important;
      height: auto !important;
      min-height: 0 !important;
      width: 100% !important;
      max-width: none !important;
      margin: 0 !important;
      padding: 0 !important;
      transform: none !important;
      overflow: visible !important;
      background: none !important;
    }
    .minigem-compact .zero-state-container .greeting-container {
      box-sizing: border-box;
      padding: 0 12px 24px !important;
    }
    .minigem-compact .zero-state-container :is(.greeting-headline, .top-section-container :is(h1, h2, [role="heading"])) {
      text-align: center;
      font-size: clamp(20px, 4.4vw, 24px) !important;
      font-weight: 400 !important;
      line-height: 1.2 !important;
    }
    .minigem-compact .zero-state-container :is(.blur-bg, .greeting-cta-wrapper),
    html.minigem-compact:has(.input-area-container.is-zero-state) #gemini-refined-higher-limits {
      display: none !important;
    }
    .minigem-compact input-container:has(.input-area-container.is-zero-state) {
      grid-row: 3;
      padding: 0 7px !important;
      background: none !important;
    }
    .minigem-compact input-container:has(.input-area-container.is-zero-state)::before { display: none !important; }
    .minigem-compact input-container .input-area-container.is-zero-state {
      box-sizing: border-box;
      position: relative !important;
      inset: auto !important;
      transform: none !important;
      width: 100% !important;
      height: auto !important;
      padding: 0 !important;
    }
    .minigem-compact .input-area-container.is-zero-state > input-area-v2 {
      width: 100% !important;
      max-width: none !important;
      margin: 0 !important;
    }
  `;
  document.head.append(style);

  const native = action => window.webkit?.messageHandlers?.miniGemCompactAction?.postMessage(action);
  const makeExpandButton = () => {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'minigem-compact-expand';
    button.setAttribute('aria-label', 'Expand window');
    button.title = 'Expand window';
    const ns = 'http://www.w3.org/2000/svg';
    const icon = document.createElementNS(ns, 'svg');
    icon.setAttribute('aria-hidden', 'true');
    icon.setAttribute('viewBox', '0 0 24 24');
    const path = document.createElementNS(ns, 'path');
    path.setAttribute('d', 'M14 4h6v6m0-6-6 6M10 20H4v-6m0 6 6-6');
    path.setAttribute('fill', 'none');
    path.setAttribute('stroke', 'currentColor');
    path.setAttribute('stroke-width', '1.7');
    icon.append(path);
    button.append(icon);
    button.addEventListener('click', event => { if (event.isTrusted) native('expand'); });
    return button;
  };

  let expand, movedModel, modelOrigin, modelNext;
  let frame = 0, wasActive;
  const mounts = 'top-bar-actions, .right-section, .text-input-field, .trailing-actions-wrapper, bard-mode-switcher';
  const restoreModel = () => {
    if (!movedModel) return;
    movedModel.classList.remove('minigem-composer-model');
    if (modelOrigin.isConnected) {
      modelOrigin.insertBefore(movedModel, modelNext?.parentNode === modelOrigin ? modelNext : null);
    } else {
      movedModel.remove();
    }
    movedModel = modelOrigin = modelNext = null;
  };

  const refresh = () => {
    frame = 0;
    const active = compactLayout.matches && isChat();
    if (active !== wasActive) {
      wasActive = active;
      root.classList.toggle('minigem-compact', active);
      native(active ? 'enter' : 'leave');
    }
    if (!active) {
      expand?.remove();
      restoreModel();
      return;
    }
    const right = document.querySelector('top-bar-actions .right-section');
    if (right && expand?.parentElement !== right) right.append(expand ||= makeExpandButton());

    const field = editor()?.closest('.text-input-field');
    const trailing = field?.querySelector(':scope > .trailing-actions-wrapper');
    if (movedModel && (!modelOrigin.isConnected || movedModel.parentElement !== trailing)) restoreModel();
    if (trailing && !movedModel && !field.querySelector('bard-mode-switcher, [data-test-id="bard-mode-menu-button"]')) {
      const model = document.querySelector('chat-app-side-nav-menu-button bard-mode-switcher, top-bar-actions bard-mode-switcher');
      if (model) {
        movedModel = model;
        modelOrigin = model.parentElement;
        modelNext = model.nextSibling;
        model.classList.add('minigem-composer-model');
        trailing.prepend(model);
      }
    }
  };
  const schedule = () => { if (!frame) frame = requestAnimationFrame(refresh); };
  const observer = new MutationObserver(records => {
    for (const { addedNodes, removedNodes } of records) {
      for (const nodes of [addedNodes, removedNodes]) {
        for (const node of nodes) {
          if (node.nodeType === Node.ELEMENT_NODE && (node.matches(mounts) || node.querySelector(mounts))) {
            schedule();
            return;
          }
        }
      }
    }
  });
  const update = () => {
    if (compactLayout.matches) observer.observe(document.body, { subtree: true, childList: true });
    else observer.disconnect();
    schedule();
  };
  compactLayout.addEventListener('change', update);
  update();
})();

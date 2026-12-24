// Runs in a private WKContentWorld inside miniGem's hidden overlay backing WKWebView.
// Drives real Gemini chats at https://gemini.google.com/app so threads are authentic Gemini chats
// that can be opened seamlessly in the main Gemini Refined window.
(() => {
  if (location.origin !== 'https://gemini.google.com') return;
  if (globalThis.__miniGemOverlayInstalled) return;
  globalThis.__miniGemOverlayInstalled = true;

  const isNewChat = () => /^\/(?:u\/\d+\/)?(?:app\/?)?$/.test(location.pathname);
  const editor = (root = document) => root.querySelector(
    'rich-textarea [contenteditable="true"], .ql-editor[contenteditable="true"], [aria-label="Enter a prompt for Gemini"], [aria-label*="Ask Gemini" i][contenteditable="true"], div[role="textbox"][contenteditable="true"]'
  );
  const editPromptSelector = '[data-test-id="prompt-edit-button"], button[aria-label="Edit prompt" i]';
  const previews = () => [...document.querySelectorAll('uploader-file-preview')]
    .filter(el => !el.closest('user-query, model-response'));
  const fileInput = type => type.startsWith('image/') ? (
    document.querySelector('input[type="file"][accept*="image/"]:not([capture]):enabled')
    || document.querySelector('input[type="file"][accept*=".png"]:enabled')
    || document.querySelector('input[type="file"]:enabled')
  ) : document.querySelector('input[type="file"]:not([accept]):enabled, input[type="file"][accept="*/*"]:enabled')
    || [...document.querySelectorAll('input[type="file"]:enabled')].find(el => el.accept.includes(type));

  const signInControl = () => [...document.querySelectorAll('a[href], button')]
    .find(control => !control.closest('message-content') && control.getClientRects().length && (
      (control.hostname === 'accounts.google.com' && /^\/(?:ServiceLogin|InteractiveLogin|v\d\/signin)(?:\/|$)/.test(control.pathname))
      || /^sign in(?: to google| with google)?$/i.test((control.getAttribute('aria-label') || control.textContent || '').trim())
    ));

  const stopButton = () => {
    const candidates = [
      document.querySelector('button[aria-label="Stop response"]'),
      document.querySelector('button[aria-label*="Stop generating" i]'),
      document.querySelector('button.send-button.stop'),
      document.querySelector('button.stop-button'),
      document.querySelector('button[data-test-id="stop-button"]'),
    ];
    return candidates.find(el => el && el.getClientRects().length > 0 && !el.disabled) || null;
  };

  const sendButton = () => {
    const candidates = [
      document.querySelector('button[aria-label="Send message"]'),
      document.querySelector('button.send-button:not(.stop)'),
      document.querySelector('button[data-test-id="send-button"]'),
    ];
    return candidates.find(el => el && el.getClientRects().length > 0) || null;
  };

  let cachedThinkingKey = '';
  let cachedThinkingModel = '';
  let cachedThinkingLevel = '';
  let probingThinking = false;
  let busyWithAction = false;
  let attaching = false;
  let defaultsAppliedForRoute = '';
  let defaultsInFlight = Promise.resolve();

  const readRefinedPref = (key, fallback) => {
    try {
      const raw = localStorage.getItem(`gemini-refined:${key}`);
      return raw === null ? fallback : JSON.parse(raw);
    } catch (_) {
      return fallback;
    }
  };

  const pickerButton = () => [...document.querySelectorAll('button[aria-label], bard-mode-switcher button')]
    .find(el => el.getClientRects().length > 0 && (
      /^Open mode picker\b/i.test(el.getAttribute('aria-label') || '')
      || Boolean(el.closest('bard-mode-switcher'))
    )) || null;

  const setPickerExpanded = (btn, open) => {
    if (!btn) return;
    if ((btn.getAttribute('aria-expanded') === 'true') !== open) {
      const key = open ? 'ArrowDown' : 'Escape';
      const code = open ? 40 : 27;
      btn.dispatchEvent(new KeyboardEvent('keydown', { key, code: key, keyCode: code, which: code, bubbles: true }));
    }
  };

  const optionLabel = (el) => (el.querySelector('.label')?.textContent || el.textContent || '').trim().replace(/\s+/g, ' ');
  const visibleRadioOptions = () => [...document.querySelectorAll('[role="menuitemradio"]')]
    .filter(el => el.getClientRects().length > 0);
  const visibleModelOptions = () => {
    const listView = document.querySelector('bard-mode-switcher .periodic-compact-container .list-view-btn');
    if (listView && listView.getClientRects().length > 0) listView.click();
    return visibleRadioOptions().filter(el => el.hasAttribute('data-mode-id'));
  };
  const matchesModelName = (el, name) => {
    const wanted = name.toLowerCase();
    return optionLabel(el).toLowerCase() === wanted ||
      (el.innerText || '').split('\n').some(line => {
        const text = line.trim().toLowerCase();
        return text === wanted || text.replace(/^\d+(?:\.\d+)?\s+/, '') === wanted;
      });
  };

  const desiredOverlayPrefs = () => {
    const useCustom = Boolean(readRefinedPref('overlayCustomDefaults', false));
    const mainModel = String(readRefinedPref('model', '') || '').trim();
    const mainThinking = String(readRefinedPref('thinking', '') || '').trim();
    const customModel = useCustom ? String(readRefinedPref('overlayModel', '') || '').trim() : '';
    const customThinking = useCustom ? String(readRefinedPref('overlayThinking', '') || '').trim() : '';
    return {
      model: isNewChat() ? (customModel || mainModel) : '',
      thinking: customThinking || mainThinking,
    };
  };

  const applySavedModelDefaults = async (force = false) => {
    const route = isNewChat() ? '__new_chat__' : location.pathname;
    if (!force && (!isNewChat() || defaultsAppliedForRoute === route)) return;

    const { model: desiredModel, thinking: desiredThinking } = desiredOverlayPrefs();
    if (!desiredModel && !desiredThinking) {
      defaultsAppliedForRoute = route;
      if (force) {
        cachedThinkingKey = '';
        pushState(true);
      }
      return;
    }

    const deadline = Date.now() + 12000;
    const waitHere = async (find) => {
      while (Date.now() < deadline) {
        const res = find();
        if (res) return res;
        await sleep(80);
      }
      return null;
    };

    let btn = await waitHere(pickerButton);
    if (!btn) {
      defaultsAppliedForRoute = route;
      return;
    }
    if (stopButton()) return;

    probingThinking = true;
    try {
      let lastOpenAttempt = 0;
      const openedModels = await waitHere(() => {
        const current = pickerButton();
        if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
          lastOpenAttempt = Date.now();
          setPickerExpanded(current, true);
        }
        const items = visibleModelOptions();
        return items.length ? items : null;
      });
      if (!openedModels) {
        defaultsAppliedForRoute = route;
        return;
      }

      if (desiredModel) {
        const choice = visibleRadioOptions().find(el => el.hasAttribute('data-mode-id') && matchesModelName(el, desiredModel));
        if (choice && choice.getAttribute('aria-disabled') !== 'true' && !choice.dataset.modeId?.startsWith('upsell_')) {
          if (choice.getAttribute('aria-checked') !== 'true') {
            choice.click();
            btn = await waitHere(pickerButton);
            if (!btn) return;
            await waitHere(() => btn.getAttribute('aria-expanded') !== 'true');
            lastOpenAttempt = 0;
            await waitHere(() => {
              const current = pickerButton();
              if (current && current.getAttribute('aria-expanded') !== 'true' && Date.now() - lastOpenAttempt >= 300) {
                lastOpenAttempt = Date.now();
                setPickerExpanded(current, true);
              }
              return visibleModelOptions().some(el => el.getAttribute('aria-checked') === 'true' && matchesModelName(el, desiredModel));
            });
          }
        }
      }

      let detectedLevel = '';
      const submenuDeadline = Math.min(deadline, Date.now() + 700);
      let submenu = null;
      while (Date.now() < submenuDeadline) {
        submenu = [...document.querySelectorAll('[role="menuitem"]')]
          .find(el => el.getClientRects().length > 0 && el.getAttribute('value') === 'thinking_level') || null;
        if (submenu) break;
        await sleep(70);
      }

      if (submenu) {
        let lastSubClick = 0;
        const levelDeadline = Math.min(deadline, Date.now() + 2500);
        let levelOptions = null;
        while (Date.now() < levelDeadline) {
          if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastSubClick >= 260) {
            lastSubClick = Date.now();
            submenu.click();
          }
          const items = visibleRadioOptions().filter(el => !el.hasAttribute('data-mode-id'));
          if (items.length) {
            levelOptions = items;
            break;
          }
          await sleep(80);
        }

        if (levelOptions) {
          if (desiredThinking) {
            const target = levelOptions.find(el => optionLabel(el).toLowerCase() === desiredThinking.toLowerCase());
            if (target && target.getAttribute('aria-disabled') !== 'true') {
              if (target.getAttribute('aria-checked') !== 'true') {
                target.click();
                await waitHere(() => pickerButton()?.getAttribute('aria-expanded') !== 'true');
              }
              detectedLevel = optionLabel(target).toLowerCase();
            }
          }
          if (!detectedLevel) {
            const checked = levelOptions.find(el => el.getAttribute('aria-checked') === 'true');
            if (checked) detectedLevel = optionLabel(checked).toLowerCase();
          }
        }
      }

      setPickerExpanded(pickerButton(), false);
      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true }));
      const closeDeadline = Date.now() + 800;
      while (visibleRadioOptions().length && Date.now() < closeDeadline) {
        await sleep(25);
      }

      defaultsAppliedForRoute = route;
      const baseNow = (pickerButton()?.innerText || pickerButton()?.textContent || '').replace(/\s+/g, ' ').trim().slice(0, 40);
      if (baseNow) {
        cachedThinkingKey = `${location.pathname}::${baseNow}`;
        cachedThinkingModel = baseNow;
        cachedThinkingLevel = detectedLevel;
      }
      pushState(true);
    } catch (_) {
      defaultsAppliedForRoute = route;
    } finally {
      probingThinking = false;
    }
  };

  const queueSavedModelDefaults = (force = false) => {
    defaultsInFlight = defaultsInFlight
      .catch(() => {})
      .then(() => applySavedModelDefaults(force));
    return defaultsInFlight;
  };

  const readInlineThinkingLevel = (btn) => {
    const switcher = btn?.closest?.('bard-mode-switcher');
    if (switcher) {
      for (const el of switcher.querySelectorAll('button, [role="button"], span, div')) {
        if (el === btn || el.contains(btn) || btn.contains(el)) continue;
        if (el.children.length > 0) continue;
        const t = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
        const m = t.match(/^(minimal|low|medium|high|max|auto|off)$/i);
        if (m) return m[1].toLowerCase();
      }
    }
    const aria = (btn?.getAttribute?.('aria-label') || '').trim();
    const am = aria.match(/thinking(?:\s+level)?[:\s-]+(minimal|low|medium|high|max|auto|off)/i);
    if (am) return am[1].toLowerCase();
    return '';
  };

  const probeThinkingLevel = async (baseModel) => {
    if (probingThinking || busyWithAction || !baseModel || attaching || stopButton()) return;
    const key = `${location.pathname}::${baseModel}`;
    if (cachedThinkingKey === key) return;
    const btn = [...document.querySelectorAll('bard-mode-switcher button, button[aria-label^="Open mode picker"]')]
      .find(el => el.getClientRects().length > 0);
    if (!btn || btn.getAttribute('aria-expanded') === 'true') return;

    probingThinking = true;
    try {
      const inline = readInlineThinkingLevel(btn);
      if (inline) {
        cachedThinkingKey = key;
        cachedThinkingModel = baseModel;
        cachedThinkingLevel = inline;
        pushState(true);
        return;
      }

      const sendKey = (k, code) => btn.dispatchEvent(new KeyboardEvent('keydown', {
        key: k, code: k, keyCode: code, which: code, bubbles: true,
      }));
      sendKey('ArrowDown', 40);

      const visible = (el) => el && el.getClientRects().length > 0;
      const deadline = Date.now() + 2400;
      let submenu = null;
      while (Date.now() < deadline && !busyWithAction) {
        const listView = document.querySelector('bard-mode-switcher .periodic-compact-container .list-view-btn');
        if (visible(listView)) listView.click();
        submenu = [...document.querySelectorAll('[role="menuitem"]')]
          .find(el => visible(el) && el.getAttribute('value') === 'thinking_level');
        const anyOptions = [...document.querySelectorAll('[role="menuitemradio"]')].some(visible);
        if (submenu || (anyOptions && Date.now() > deadline - 1600)) break;
        await sleep(80);
      }

      let detected = '';
      if (submenu && !busyWithAction) {
        // Some Gemini builds display the active level directly inside the thinking_level menuitem
        const lines = (submenu.innerText || submenu.textContent || '')
          .split('\n')
          .map(s => s.trim())
          .filter(Boolean);
        const directLine = lines.find(l => /^(minimal|low|medium|high|max|auto|off)$/i.test(l));
        if (directLine) {
          detected = directLine.toLowerCase();
        } else {
          let lastClick = 0;
          const subDeadline = Date.now() + 1800;
          while (Date.now() < subDeadline && !busyWithAction) {
            if (submenu.getAttribute('aria-expanded') !== 'true' && Date.now() - lastClick >= 260) {
              lastClick = Date.now();
              submenu.click();
            }
            const checked = [...document.querySelectorAll('[role="menuitemradio"]')]
              .find(el => visible(el) && !el.hasAttribute('data-mode-id') && el.getAttribute('aria-checked') === 'true');
            if (checked) {
              const raw = (checked.querySelector('.label')?.textContent || checked.innerText || checked.textContent || '')
                .split('\n')[0].replace(/\s+/g, ' ').trim();
              if (raw) {
                detected = raw.toLowerCase();
                break;
              }
            }
            await sleep(80);
          }
        }
      }

      sendKey('Escape', 27);
      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true }));
      await sleep(60);

      cachedThinkingKey = key;
      cachedThinkingModel = baseModel;
      cachedThinkingLevel = detected;
      pushState(true);
    } catch (_) {
      cachedThinkingKey = key;
    } finally {
      probingThinking = false;
    }
  };

  const formatModelWithThinking = (base, level) => {
    if (!base || !level) return base;
    if (base.includes('(')) return base;
    const escaped = level.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    if (new RegExp(`\\b${escaped}\\b`, 'i').test(base)) return base;
    return `${base} (${level})`;
  };

  const currentModelName = () => {
    const btn = [...document.querySelectorAll('bard-mode-switcher button, button[aria-label^="Open mode picker"]')]
      .find(el => el.getClientRects().length > 0);
    if (!btn) return '';
    const base = (btn.innerText || btn.textContent || '').replace(/\s+/g, ' ').trim().slice(0, 40);
    if (!base) return '';
    if (base.includes('(')) return base;

    const key = `${location.pathname}::${base}`;
    const inline = readInlineThinkingLevel(btn);
    if (inline) {
      cachedThinkingKey = key;
      cachedThinkingModel = base;
      cachedThinkingLevel = inline;
      return formatModelWithThinking(base, inline);
    }
    if (cachedThinkingKey !== key && !probingThinking && !busyWithAction && !attaching && !stopButton()) {
      const desired = desiredOverlayPrefs();
      const hasSavedDefaults = Boolean(desired.model || desired.thinking);
      const route = isNewChat() ? '__new_chat__' : location.pathname;
      if (isNewChat() && hasSavedDefaults && defaultsAppliedForRoute !== route) {
        setTimeout(() => void queueSavedModelDefaults(false), 120);
      } else {
        setTimeout(() => void probeThinkingLevel(base), 250);
      }
    }
    if (cachedThinkingModel === base && cachedThinkingLevel) {
      return formatModelWithThinking(base, cachedThinkingLevel);
    }
    return base;
  };

  const sleep = (ms) => new Promise(resolve => setTimeout(resolve, ms));
  const wait = async (find, timeout = 15000) => {
    const end = Date.now() + timeout;
    do {
      const result = find();
      if (result) return result;
      await sleep(90);
    } while (Date.now() < end);
    return null;
  };

  // --- Clean DOM -> Markdown Serializer for Gemini model-response ---
  const escapeInline = (s) => s.replace(/\u00a0/g, ' ');

  const longestBacktickRun = (str) => {
    let max = 0;
    const matches = str.match(/`+/g);
    if (matches) {
      for (const m of matches) if (m.length > max) max = m.length;
    }
    return max;
  };

  const formatInlineCode = (text) => {
    const ticks = '`'.repeat(longestBacktickRun(text) + 1);
    const needsPad = text.startsWith('`') || text.endsWith('`') || (/^\s+$/.test(text) && text.length > 0);
    return needsPad ? `${ticks} ${text} ${ticks}` : `${ticks}${text}${ticks}`;
  };

  const wrapStyled = (raw, marker) => {
    if (!raw || !raw.trim()) return raw || '';
    const leading = raw.match(/^\s*/)[0];
    const trailing = raw.match(/\s*$/)[0];
    const core = raw.trim();
    return `${leading}${marker}${core}${marker}${trailing}`;
  };

  const extractLatex = (el) => {
    const ann = el.querySelector?.('annotation[encoding="application/x-tex"], annotation[encoding*="tex" i]');
    if (ann?.textContent) return ann.textContent.trim();
    const attr = el.getAttribute?.('data-math') || el.getAttribute?.('data-tex');
    if (attr) return attr.trim();
    return '';
  };

  const serializeTable = (table) => {
    const rows = [...table.querySelectorAll('tr')].map(tr =>
      [...tr.querySelectorAll('th, td')].map(cell =>
        serializeInline(cell).replace(/\s*\n\s*/g, ' ').replace(/\|/g, '\\|').trim()
      )
    ).filter(r => r.length > 0);
    if (!rows.length) return '';
    const colCount = Math.max(...rows.map(r => r.length));
    const padRow = (r) => {
      const copy = r.slice();
      while (copy.length < colCount) copy.push('');
      return `| ${copy.join(' | ')} |`;
    };
    const header = padRow(rows[0]);
    const sep = `| ${Array(colCount).fill('---').join(' | ')} |`;
    const body = rows.slice(1).map(padRow);
    return [header, sep, ...body].join('\n');
  };

  const serializeInline = (node) => {
    if (!node) return '';
    if (node.nodeType === Node.TEXT_NODE) return escapeInline(node.nodeValue || '');
    if (node.nodeType !== Node.ELEMENT_NODE) return '';

    const tag = node.tagName.toLowerCase();
    // Skip Gemini citation buttons, copy buttons, tooltips, hidden screen-reader announcers
    if (
      tag === 'button' || tag === 'mat-icon' || tag === 'svg' || tag === 'style' || tag === 'script'
      || node.classList.contains('cdk-visually-hidden')
      || node.classList.contains('source-inline-chip-container')
      || node.getAttribute('aria-hidden') === 'true'
    ) {
      return '';
    }
    if (tag === 'math-inline' || tag === 'math' || node.classList.contains('katex') || node.classList.contains('math-inline')) {
      const tex = extractLatex(node);
      if (tex) return formatInlineCode(tex);
      const fallback = (node.querySelector?.('.katex-html')?.textContent || node.textContent || '').trim();
      return fallback;
    }
    if (tag === 'img') {
      const src = node.getAttribute('src') || '';
      if (src && /^https?:\/\//i.test(src)) {
        const alt = (node.getAttribute('alt') || 'Image').replace(/\[/g, '\\[').replace(/\]/g, '\\]').trim() || 'Image';
        return `[${alt}](${src})`;
      }
      return '';
    }
    if (tag === 'br') return '\n';
    if (tag === 'code') {
      const innerLink = node.querySelector('a[href]');
      if (innerLink) {
        const href = innerLink.getAttribute('href') || '';
        const linkText = (innerLink.textContent || '').trim();
        if (href && /^https?:\/\//i.test(href) && linkText) {
          return `[${linkText}](${href})`;
        }
      }
      const raw = (node.textContent || '').trim();
      // Gemini occasionally wraps markdown links or bare URLs in inline <code> tags
      const mdLinkMatch = raw.match(/^\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)$/);
      if (mdLinkMatch) return `[${mdLinkMatch[1]}](${mdLinkMatch[2]})`;
      if (/^https?:\/\/\S+$/.test(raw)) return `[${raw}](${raw})`;
      return formatInlineCode(node.textContent || '');
    }
    if (tag === 'strong' || tag === 'b') {
      const inner = [...node.childNodes].map(serializeInline).join('');
      return wrapStyled(inner, '**');
    }
    if (tag === 'em' || tag === 'i') {
      const inner = [...node.childNodes].map(serializeInline).join('');
      return wrapStyled(inner, '*');
    }
    if (tag === 'del' || tag === 's') {
      const inner = [...node.childNodes].map(serializeInline).join('');
      return wrapStyled(inner, '~~');
    }
    if (tag === 'a') {
      const href = node.getAttribute('href') || '';
      const rawLabel = (node.textContent || '').replace(/\s+/g, ' ').trim();
      const inner = [...node.childNodes].map(serializeInline).join('').trim();
      const label = (rawLabel && /^https?:\/\//i.test(rawLabel)) ? rawLabel : (inner || rawLabel);
      if (!label) return '';
      if (href && /^https?:\/\//i.test(href)) {
        const safeLabel = label.replace(/\[/g, '\\[').replace(/\]/g, '\\]');
        return `[${safeLabel}](${href})`;
      }
      return label;
    }
    return [...node.childNodes].map(serializeInline).join('');
  };

  const serializeCodeBlock = (el) => {
    const langNode = el.querySelector('.code-block-decoration span, .code-block-decoration .language, .language-label');
    let lang = (langNode?.textContent || '').trim().toLowerCase();
    if (lang === 'code snippet' || lang === 'plain text') lang = '';
    const codeEl = el.querySelector('pre code') || el.querySelector('code') || el.querySelector('pre');
    const code = (codeEl?.textContent || '').replace(/\n+$/, '');
    const fence = '`'.repeat(Math.max(3, longestBacktickRun(code) + 1));
    return `${fence}${lang}\n${code}\n${fence}`;
  };

  const serializeList = (listEl, depth = 0) => {
    const ordered = listEl.tagName.toLowerCase() === 'ol';
    const indent = '  '.repeat(depth);
    let idx = Number(listEl.getAttribute('start') || 1);
    const lines = [];
    for (const child of listEl.children) {
      if (child.tagName.toLowerCase() !== 'li') continue;
      const prefix = ordered ? `${idx++}. ` : '- ';
      const textParts = [];
      const nested = [];
      for (const n of child.childNodes) {
        if (n.nodeType === Node.ELEMENT_NODE) {
          const t = n.tagName.toLowerCase();
          if (t === 'ul' || t === 'ol') {
            nested.push(serializeList(n, depth + 1));
            continue;
          }
          if (t === 'code-block') {
            nested.push(serializeCodeBlock(n));
            continue;
          }
          if (t === 'p') {
            const pText = [...n.childNodes].map(serializeInline).join('').trim();
            if (pText) {
              if (textParts.length > 0) textParts.push(' ');
              textParts.push(pText);
            }
            continue;
          }
        }
        const chunk = serializeInline(n);
        if (chunk) textParts.push(chunk);
      }
      const line = textParts.join('').replace(/\s*\n\s*/g, ' ').trim();
      if (line) lines.push(`${indent}${prefix}${line}`);
      for (const sub of nested) {
        if (sub) lines.push(sub);
      }
    }
    return lines.join('\n');
  };

  const serializeBlocks = (root) => {
    const out = [];
    for (const node of root.childNodes) {
      if (node.nodeType === Node.TEXT_NODE) {
        const t = (node.nodeValue || '').trim();
        if (t) out.push(t);
        continue;
      }
      if (node.nodeType !== Node.ELEMENT_NODE) continue;
      const tag = node.tagName.toLowerCase();
      if (
        tag === 'style' || tag === 'script' || tag === 'button' || tag === 'mat-icon'
        || node.classList.contains('table-footer')
        || node.classList.contains('cdk-visually-hidden')
        || node.getAttribute('aria-hidden') === 'true'
      ) continue;

      if (tag === 'math-block' || node.classList.contains('katex-display') || node.classList.contains('math-block')) {
        const tex = extractLatex(node);
        if (tex) {
          const fence = '`'.repeat(Math.max(3, longestBacktickRun(tex) + 1));
          out.push(`${fence}latex\n${tex}\n${fence}`);
        } else {
          const fallback = (node.querySelector?.('.katex-html')?.textContent || node.textContent || '').trim();
          if (fallback) out.push(fallback);
        }
      } else if (tag === 'code-block') {
        out.push(serializeCodeBlock(node));
      } else if (tag === 'pre') {
        const code = (node.textContent || '').replace(/\n+$/, '');
        const fence = '`'.repeat(Math.max(3, longestBacktickRun(code) + 1));
        out.push(`${fence}\n${code}\n${fence}`);
      } else if (/^h[1-6]$/.test(tag)) {
        const level = Number(tag[1]);
        const text = [...node.childNodes].map(serializeInline).join('').trim();
        if (text) out.push(`${'#'.repeat(level)} ${text}`);
      } else if (tag === 'p') {
        const text = [...node.childNodes].map(serializeInline).join('').trim();
        if (text) out.push(text);
      } else if (tag === 'img') {
        const inlineImg = serializeInline(node);
        if (inlineImg) out.push(inlineImg);
      } else if (tag === 'ul' || tag === 'ol') {
        const list = serializeList(node, 0);
        if (list) out.push(list);
      } else if (tag === 'blockquote') {
        const inner = serializeBlocks(node).split('\n').map(l => `> ${l}`).join('\n');
        if (inner.trim()) out.push(inner);
      } else if (tag === 'hr') {
        out.push('---');
      } else if (tag === 'table') {
        const md = serializeTable(node);
        if (md) out.push(md);
      } else if (node.matches?.('.table-block, table-block, .table-content')) {
        const tbl = node.querySelector('table');
        if (tbl) {
          const md = serializeTable(tbl);
          if (md) out.push(md);
        }
      } else {
        const nested = serializeBlocks(node);
        if (nested) out.push(nested);
      }
    }
    return out.join('\n\n').replace(/\n{3,}/g, '\n\n').trim();
  };

  const extractUserText = (userEl) => {
    // Gemini renders visible text with aria-hidden="true" alongside a .cdk-visually-hidden "You said ..." heading
    // so screen readers don't read it twice. Only strip visually-hidden a11y nodes and icons—never [aria-hidden="true"].
    const lineNodes = [...userEl.querySelectorAll('.query-text-line')]
      .filter(el => !el.closest('.cdk-visually-hidden, .sr-only, .visually-hidden'));
    if (lineNodes.length) {
      const joined = lineNodes
        .map(n => (n.textContent || '').replace(/\u00a0/g, ' '))
        .join('\n')
        .trim();
      if (joined) return joined;
    }

    const source = userEl.querySelector('.query-text') || userEl;
    const clone = source.cloneNode(true);
    clone.querySelectorAll(
      '.cdk-visually-hidden, .sr-only, .visually-hidden, mat-icon, svg, .luminous-toggle-container, uploader-file-preview, user-query-file-preview'
    ).forEach(el => el.remove());
    let text = (clone.textContent || '').replace(/\r\n/g, '\n').replace(/\u00a0/g, ' ').trim();

    // Strip any leftover "You said" prefix or duplicate "You said X\n\nX" pair
    const parts = text.split(/\n+/).map(p => p.trim()).filter(Boolean);
    if (parts.length >= 2 && /^you said\b/i.test(parts[0])) {
      const rest = parts.slice(1).join('\n').trim();
      if (rest) return rest;
    }
    text = text.replace(/^you said\s*:?\s*/i, '').trim();
    return text;
  };

  const resolveConversationUrl = (hasTurns) => {
    if (!isNewChat()) return location.href;
    if (hasTurns) {
      const selectedLink = document.querySelector(
        'a.selected[href*="/app/"], [aria-current="page"][href*="/app/"], .conversation.selected a[href*="/app/"]'
      );
      if (selectedLink?.href) return selectedLink.href;
    }
    return location.href;
  };

  const userTextCache = new WeakMap();
  const turnMarkdownCache = new WeakMap();

  const extractUserTextCached = (userEl) => {
    const raw = userEl.textContent || '';
    const cached = userTextCache.get(userEl);
    if (cached && cached.raw === raw) return cached.text;
    const text = extractUserText(userEl);
    userTextCache.set(userEl, { raw, text });
    return text;
  };

  const extractPanelMarkdownCached = (panel, isStreamingThis) => {
    if (!panel) return '';
    if (!isStreamingThis) {
      const text = panel.textContent || '';
      const sig = `${text.length}:${panel.childElementCount}:${text.slice(-24)}`;
      const cached = turnMarkdownCache.get(panel);
      if (cached && cached.sig === sig) return cached.md;
      let md = serializeBlocks(panel);
      if (!md) md = (panel.innerText || text).trim();
      turnMarkdownCache.set(panel, { sig, md });
      return md;
    }
    let md = serializeBlocks(panel);
    if (!md) md = (panel.innerText || panel.textContent || '').trim();
    return md;
  };

  const replyText = (model, streaming) => {
    // A pending placeholder can coexist with the mounted answer. Never let an
    // empty or hidden first panel mask a later response in the same turn.
    const contents = model.querySelectorAll('message-content');
    const panels = contents.length ? contents : model.querySelectorAll('.markdown-main-panel');
    for (const content of panels) {
      if (content.closest('[hidden], [aria-hidden="true"], thinking-overlay, model-thoughts')) continue;
      const panels = content.querySelectorAll('.markdown-main-panel, .markdown');
      if (!panels.length) {
        const markdown = extractPanelMarkdownCached(content, streaming);
        if (markdown) return markdown;
      }
      for (const panel of panels) {
        if (panel.closest('[hidden], [aria-hidden="true"]')) continue;
        const markdown = extractPanelMarkdownCached(panel, streaming);
        if (markdown) return markdown;
      }
    }
    return '';
  };

  const extractTurns = () => {
    const containers = [...document.querySelectorAll('.conversation-container')];
    const turns = [];
    const latest = containers.at(-1);
    const pending = latest?.matches('pending-request') ? latest : latest?.querySelector('thinking-dots-animation');
    const generating = Boolean(stopButton() || pending?.getClientRects().length);

    containers.forEach((container, index) => {
      const userEl = container.querySelector('user-query');
      if (userEl) {
        const userText = extractUserTextCached(userEl);
        const hasAttachment = Boolean(userEl.querySelector('img, user-query-file-preview, uploader-file-preview'));
        if (userText || hasAttachment) {
          turns.push({
            id: `u-${index}`,
            turnIndex: index,
            role: 'user',
            text: userText,
            hasAttachment,
            canEdit: Boolean(userEl.querySelector(editPromptSelector)),
            isStreaming: false,
            isThinking: false,
          });
        }
      }

      const models = container.querySelectorAll('model-response');
      if (models.length || (container === latest && generating)) {
        const isLast = index === containers.length - 1;
        const streamingThis = isLast && generating;
        let md = '';
        for (let i = models.length - 1; i >= 0 && !md; i--) {
          md = replyText(models[i], streamingThis);
        }
        const thinkingThis = streamingThis && !md;
        if (md || streamingThis) {
          turns.push({
            id: `a-${index}`,
            turnIndex: index,
            role: 'assistant',
            text: md,
            hasAttachment: false,
            isStreaming: streamingThis,
            isThinking: thinkingThis,
          });
        }
      }
    });

    return { turns, generating };
  };

  // Traverses both light DOM and any open Shadow DOM (e.g., <gem-icon-button>, <gem-menu-item>)
  const queryAllDeep = (root, selector) => {
    const results = [];
    const seen = new Set();
    const visit = (node) => {
      if (!node || seen.has(node)) return;
      seen.add(node);
      if (node.shadowRoot) visit(node.shadowRoot);
      if (node.querySelectorAll) {
        for (const el of node.querySelectorAll(selector)) {
          if (!seen.has(el)) {
            seen.add(el);
            results.push(el);
          }
        }
        for (const el of node.querySelectorAll('*')) {
          if (el.shadowRoot) visit(el.shadowRoot);
        }
      }
    };
    visit(root);
    return results;
  };

  const clickControl = (el) => {
    if (!el) return;
    const innerBtn = el.shadowRoot?.querySelector('button, [role="button"], [role="menuitem"]');
    const target = innerBtn || el;
    target.scrollIntoView?.({ block: 'center' });
    target.click();
  };

  const isDisabledControl = (el) => {
    if (!el) return true;
    if (el.disabled || el.getAttribute?.('aria-disabled') === 'true') return true;
    const inner = el.shadowRoot?.querySelector('button');
    return Boolean(inner && (inner.disabled || inner.getAttribute('aria-disabled') === 'true'));
  };

  const findActiveTtsStopButton = () => {
    // Scope to TTS/response footers instead of scanning every node in document
    const scopes = document.querySelectorAll('tts-control, .response-container-footer, message-actions');
    if (!scopes.length) return null;
    for (const scope of scopes) {
      const candidates = queryAllDeep(
        scope,
        'button[aria-label], gem-icon-button, button[data-test-id*="tts" i], button[data-test-id*="audio" i]'
      );
      const found = candidates.find((btn) => {
        if (!btn.getClientRects().length || isDisabledControl(btn)) return false;
        const innerLabel = btn.shadowRoot?.querySelector('button')?.getAttribute('aria-label') || '';
        const label = (btn.getAttribute('aria-label') || innerLabel || btn.textContent || '').trim();
        return /^(pause|stop|stop listening|pause audio|pause reading|mute)$/i.test(label)
          || /\b(pause|stop)\b.*\b(listen|audio|speech|reading|tts)\b/i.test(label);
      });
      if (found) return found;
    }
    return null;
  };

  const isTtsCurrentlyPlaying = () => {
    const audios = [...document.querySelectorAll('audio')];
    if (audios.some(a => !a.paused && !a.ended && a.readyState >= 2)) return true;
    return Boolean(findActiveTtsStopButton());
  };

  let listenRequest = 0;
  let openListenMenu = null;
  const visibleMenus = () => [...document.querySelectorAll('[role="menu"], .mat-mdc-menu-panel, gem-menu')]
    .filter(menu => menu.getClientRects().length);
  const closeListenMenu = () => {
    const pending = openListenMenu;
    openListenMenu = null;
    if (!pending) return;
    const { button, previous } = pending;
    if (button.isConnected && button.getAttribute('aria-expanded') === 'true') button.click();
    else {
      const menu = visibleMenus().find(el => !previous.has(el));
      menu?.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', bubbles: true }));
    }
  };

  // Use a playback session instead of WebKit's automatic background policy.
  // Only recover audio that was actually playing for this Listen request.
  let previousAudioType = null;
  let readingAudio = null;
  let focusRecoveryUntil = 0;
  const rememberReadingAudio = event => {
    const audio = event.target;
    if (audio instanceof HTMLAudioElement && !audio.muted && audio.volume > 0) readingAudio = audio;
  };
  const recoverReadingAudio = () => {
    const audio = readingAudio;
    if (!audio || performance.now() > focusRecoveryUntil || audio.ended || audio.error || !audio.currentSrc) return;
    if (audio.muted) audio.muted = false;
    if (audio.paused && audio.currentTime > 0 && audio.readyState >= 2) {
      focusRecoveryUntil = 0;
      audio.play().catch(() => {});
    }
  };
  const beginReading = button => {
    const session = navigator.audioSession;
    if (session) {
      previousAudioType = session.type;
      session.type = 'playback';
    }
    document.addEventListener('playing', rememberReadingAudio, true);
    document.addEventListener('pause', recoverReadingAudio, true);
    document.addEventListener('volumechange', recoverReadingAudio, true);
    button.click();
  };
  const endReading = () => {
    document.removeEventListener('playing', rememberReadingAudio, true);
    document.removeEventListener('pause', recoverReadingAudio, true);
    document.removeEventListener('volumechange', recoverReadingAudio, true);
    readingAudio = null;
    focusRecoveryUntil = 0;
    if (previousAudioType !== null) {
      navigator.audioSession.type = previousAudioType;
      previousAudioType = null;
    }
  };

  const stopOfficialListen = () => {
    listenRequest++;
    endReading();
    closeListenMenu();
    const stopBtn = findActiveTtsStopButton();
    if (stopBtn) clickControl(stopBtn);
    document.querySelectorAll('audio').forEach((a) => {
      try {
        a.pause();
        a.currentTime = 0;
      } catch (_) {}
    });
  };

  const listenLabel = /^(?:listen|read aloud|resume listening)(?: to (?:this )?(?:response|reply|answer))?$/i;
  const isListen = el => {
    if ([el.getAttribute('aria-label'), el.title, el.querySelector('.label')?.textContent, el.textContent]
        .some(label => label && listenLabel.test(label.trim()))) return true;
    // Icon-only controls and localized menu rows may not expose an English label.
    const icon = el.querySelector('mat-icon, [data-mat-icon-name], [fonticon]');
    const name = icon?.getAttribute('data-mat-icon-name') || icon?.getAttribute('fonticon') || icon?.textContent;
    return /^(tts|volume_up)$/i.test(name?.trim() || '');
  };
  const responseFooterSelector = '.response-container-footer, message-actions, tts-control, .buttons-container-v2';
  const moreButtonSelector = '[data-test-id="more-menu-button"], [aria-label="Show more options" i], [aria-label="More options" i]';
  const usableControl = el => el.getClientRects().length > 0 && !isDisabledControl(el);
  const listenButton = el => {
    const button = el.matches('button, [role="button"]')
      ? el : el.querySelector('button') || el.shadowRoot?.querySelector('button');
    return button && usableControl(button) ? button : null;
  };

  // Gemini listens for non-bubbling enter events on the turn boundary, not
  // just mouseover on the buttons. The backing window never gets a real hover.
  const revealReplyActions = (turn, reply, target) => {
    target.scrollIntoView({ block: target === reply ? 'end' : 'center', behavior: 'instant' });
    const rect = target.getBoundingClientRect();
    const position = { clientX: rect.left + rect.width / 2, clientY: rect.bottom - 1 };
    const boundary = reply.closest('.message-actions-hover-boundary') || turn;
    for (const node of new Set([turn, boundary, reply, target])) {
      node.dispatchEvent(new PointerEvent('pointerenter', { ...position, pointerType: 'mouse' }));
      node.dispatchEvent(new MouseEvent('mouseenter', position));
    }
    target.dispatchEvent(new MouseEvent('mouseover', { ...position, bubbles: true }));
  };

  const startOfficialListen = async (turnIndex) => {
    stopOfficialListen();
    const request = listenRequest;
    let path = location.pathname;
    let awaitingRoute = isNewChat();
    const current = () => {
      if (request !== listenRequest) return false;
      // The first streaming response assigns a conversation URL in place.
      if (awaitingRoute && !isNewChat()) {
        path = location.pathname;
        awaitingRoute = false;
      }
      return location.pathname === path;
    };
    if (!Number.isInteger(turnIndex) || turnIndex < 0) return 'Reply not found.';
    if (probingThinking) await wait(() => !current() || !probingThinking, 1500);
    if (!current()) return '';

    // Use the same turn order as the overlay transcript. Never substitute the latest reply.
    let deadline = Date.now() + 8000;
    let revealed = null;
    let revealedHeight = 0;
    let revealedContent = null;
    let wasStreaming = false;
    let wasHidden = document.hidden;
    let nextReveal = 0;
    let streamingMenu = null;
    let failure = 'Gemini didn’t load this reply’s toolbar.';
    while (current() && Date.now() < deadline) {
      // Gemini can replace both the pending turn and its footer during generation.
      const turns = document.querySelectorAll('.conversation-container');
      const turn = turns[turnIndex];
      const dots = turn?.querySelector('thinking-dots-animation');
      const streaming = turnIndex === turns.length - 1 && Boolean(stopButton() || dots?.getClientRects().length);
      if (streaming) deadline = Date.now() + 8000;
      const replies = turn?.querySelectorAll('model-response');
      const reply = replies?.[replies.length - 1];
      if (reply) {
        // User prompts and embedded cards can have their own .buttons-container-v2.
        // Scrolling to those keeps the reply's deferred actions outside the viewport.
        const footers = [...turn.querySelectorAll(responseFooterSelector)]
          .filter(el => !el.closest('user-query, message-content') &&
            (!el.closest('model-response') || el.closest('model-response') === reply));
        const actions = footers.find(el => el.matches('message-actions') && el.getClientRects().length);
        const target = actions || footers.find(el => el.getClientRects().length) || reply;
        const content = reply.querySelector('message-content');
        const height = turn.scrollHeight;
        const rect = target.getBoundingClientRect();
        const history = turn.closest('infinite-scroller, [data-test-id="chat-history-container"]');
        const bounds = history?.getBoundingClientRect();
        const outside = rect.bottom <= (bounds?.top ?? 0) || rect.top >= (bounds?.bottom ?? innerHeight)
          || (target === reply && rect.bottom > (bounds?.bottom ?? innerHeight) + 1);
        const becameVisible = wasHidden && !document.hidden;
        wasHidden = document.hidden;
        if (target !== revealed || content !== revealedContent || height !== revealedHeight ||
            becameVisible || (wasStreaming && !streaming) || (Date.now() >= nextReveal && (outside || !actions))) {
          if (becameVisible || height !== revealedHeight || content !== revealedContent) deadline = Date.now() + 8000;
          nextReveal = Date.now() + 600;
          revealedHeight = height;
          revealedContent = content;
          revealReplyActions(turn, reply, target);
          revealed = target;
        }
        wasStreaming = streaming;
        let more = null;
        for (const el of turn.querySelectorAll(moreButtonSelector)) {
          if (el.closest('user-query, message-content')) continue;
          more = listenButton(el);
          if (more) break;
        }
        if (!more) {
          const actions = footers.find(el => el.matches('message-actions'));
          failure = !actions ? 'Gemini didn’t load this reply’s action row.'
            : !actions.getClientRects().length ? 'Gemini kept this reply’s action row hidden.'
            : actions.querySelector(moreButtonSelector) ? 'Gemini’s More button stayed hidden or disabled.'
            : 'Gemini’s reply actions didn’t include More or Listen.';
        }
        for (const footer of footers) {
          for (const el of queryAllDeep(footer, `button, gem-icon-button, [role="button"], ${moreButtonSelector}`)) {
            if (el.closest('user-query, message-content')) continue;
            const button = listenButton(el);
            if (!button) continue;
            if (isListen(el) || isListen(button)) {
              beginReading(button);
              return '';
            }
            if (el.matches(moreButtonSelector) || button.matches(moreButtonSelector)) more = button;
          }
        }
        if (more && (!streaming || more !== streamingMenu)) {
          streamingMenu = streaming ? more : null;
          const previous = new Set(visibleMenus());
          openListenMenu = { button: more, previous };
          if (more.getAttribute('aria-expanded') !== 'true') more.click();
          failure = 'Gemini’s More menu didn’t open for this reply.';
          const openedAt = Date.now();
          try {
            const item = await wait(() => {
              if (!current() || !more.isConnected || !turn.isConnected) return true;
              if (streaming && !stopButton() && !turn.querySelector('thinking-dots-animation')?.getClientRects().length) return true;
              const id = more.getAttribute('aria-controls') || more.getAttribute('aria-owns');
              const menu = (id && (more.getRootNode().getElementById(id) || document.getElementById(id)))
                || visibleMenus().find(el => !previous.has(el));
              if (!menu?.getClientRects().length) {
                // Retry a dismissed menu, not an open menu still receiving its actions.
                return more.getAttribute('aria-expanded') === 'false' && Date.now() - openedAt > 1000;
              }
              failure = 'Gemini’s More menu didn’t include Listen for this reply.';
              for (const entry of queryAllDeep(menu, '[role="menuitem"], gem-menu-item, button')) {
                if (!isListen(entry)) continue;
                if (usableControl(entry)) return entry;
                failure = 'Gemini’s Listen action stayed disabled for this reply.';
              }
              return null;
            }, streaming ? 1500 : Math.max(0, deadline - Date.now()));
            if (!current()) return '';
            if (item?.isConnected && more.isConnected && turn.isConnected) {
              openListenMenu = null;
              beginReading(item);
              return '';
            }
          } finally {
            if (request === listenRequest) closeListenMenu();
          }
        }
      }
      await sleep(streaming ? 220 : 100);
    }
    return current() ? failure : '';
  };

  let isOverlayActive = false;
  let initialHydrationDone = false;
  let domObserver = null;
  let heartbeatTimer = null;
  let lastPayloadKey = '';

  const shouldObserve = () =>
    isOverlayActive || !initialHydrationDone || busyWithAction || attaching || Boolean(stopButton()) || isTtsCurrentlyPlaying();

  const updateObservationMode = () => {
    const active = shouldObserve();
    if (active) {
      if (!domObserver && document.body) {
        domObserver = new MutationObserver(schedulePush);
        domObserver.observe(document.body, {
          childList: true,
          subtree: true,
          characterData: true,
          attributes: true,
          attributeFilter: ['class', 'aria-label', 'disabled', 'aria-disabled'],
        });
      }
      if (!heartbeatTimer) {
        heartbeatTimer = setInterval(() => {
          pushState(false);
          if (!shouldObserve()) updateObservationMode();
        }, 220);
      }
    } else {
      if (domObserver) {
        domObserver.disconnect();
        domObserver = null;
      }
      if (heartbeatTimer) {
        clearInterval(heartbeatTimer);
        heartbeatTimer = null;
      }
    }
  };

  const pushState = (force = false) => {
    try {
      const handler = window.webkit?.messageHandlers?.overlayState;
      if (!handler) return;
      const ed = editor();
      const ready = Boolean(ed);
      const signedOut = ready ? false : Boolean(signInControl());
      if (!initialHydrationDone && (ready || signedOut)) {
        initialHydrationDone = true;
        setTimeout(updateObservationMode, 400);
      }
      const { turns, generating } = extractTurns();
      const previewNodes = previews();
      const attachmentLoading = previewNodes.some(p => p.querySelector('.gem-attachment-content')?.classList.contains('loading'));
      const resolvedUrl = resolveConversationUrl(turns.length > 0);
      const state = {
        url: resolvedUrl,
        isNewChat: /^\/(?:u\/\d+\/)?(?:app\/?)?$/.test(new URL(resolvedUrl).pathname),
        signedOut,
        ready,
        isGenerating: generating,
        ttsPlaying: isTtsCurrentlyPlaying(),
        modelName: currentModelName(),
        attachmentCount: previewNodes.length,
        attachmentLoading,
        turns,
      };
      const key = JSON.stringify(state);
      if (!force && key === lastPayloadKey) return;
      handler.postMessage(state);
      lastPayloadKey = key;
      if (turns.at(-1)?.role === 'assistant' && turns.at(-1).text) return 'reply';
      if (generating) return 'generating';
      return turns.length ? 'idle' : 'empty';
    } catch (_) {
      return 'snapshot-error';
    }
  };

  let scheduled = false;
  const schedulePush = () => {
    if (scheduled) return;
    scheduled = true;
    // Occluded WebKit windows may stop delivering animation frames altogether.
    setTimeout(() => {
      scheduled = false;
      pushState(false);
    }, 50);
  };

  const startObserving = () => {
    pushState(true);
    setTimeout(() => void queueSavedModelDefaults(false), 200);
    updateObservationMode();
    // Cap cold-boot hydration observation window at 8s so a signed-out/idle hidden view still goes to 0Hz
    setTimeout(() => {
      if (!initialHydrationDone) {
        initialHydrationDone = true;
        updateObservationMode();
      }
    }, 8000);
  };

  const findAttachmentPreviews = () => {
    const direct = previews();
    if (direct.length) return direct;
    const composerRoot = document.querySelector('input-area-v2, .input-area-container, fieldset');
    if (!composerRoot) return [];
    return [...composerRoot.querySelectorAll('[class*="file-preview"], [class*="attachment-preview"], [data-test-id*="file-preview"]')]
      .filter(el => el.getClientRects().length > 0 && !el.closest('message-content'));
  };

  const findRemoveButtonInPreview = (preview) => {
    const checkList = (root) => {
      const controls = queryAllDeep(root, 'gem-icon-button, button, [role="button"]');
      // Priority 1: explicit remove / delete / cancel / close label or close icon
      const explicit = controls.find((el) => {
        if (isDisabledControl(el)) return false;
        const inner = el.shadowRoot?.querySelector('button');
        const meta = [
          el.getAttribute('aria-label'),
          inner?.getAttribute('aria-label'),
          el.getAttribute('mattooltip'),
          el.getAttribute('title'),
          inner?.getAttribute('title'),
          el.getAttribute('data-test-id'),
          inner?.getAttribute('data-test-id'),
        ].filter(Boolean).join(' ').toLowerCase();
        if (/\b(remove|delete|cancel|close|dismiss|clear)\b/.test(meta)) return true;
        const icon = el.querySelector('mat-icon') || el.shadowRoot?.querySelector('mat-icon');
        const iconName = ((icon?.textContent || '') + ' ' + (icon?.getAttribute('fonticon') || '')).trim().toLowerCase();
        return /\b(close|cancel|clear|delete)\b/.test(iconName);
      });
      if (explicit) return explicit;
      // Priority 2: compact icon-only button (usually the top-right ✕ badge, not the large thumbnail)
      return controls.find((el) => {
        if (isDisabledControl(el)) return false;
        const r = el.getBoundingClientRect();
        return r.width > 0 && r.width <= 40 && r.height > 0 && r.height <= 40 && !el.querySelector('img');
      }) || null;
    };

    const parent = preview.parentElement;
    return checkList(preview) || (parent && parent.querySelectorAll('uploader-file-preview').length === 1 ? checkList(parent) : null);
  };

  const removeAttachment = async (index, count) => {
    const items = findAttachmentPreviews();
    const preview = items[index];
    if (!preview || items.length !== count) return 'Gemini’s attachments changed. Retry the upload.';
    preview.dispatchEvent(new MouseEvent('mouseenter', { bubbles: true }));
    preview.dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));
    const button = await wait(() => findRemoveButtonInPreview(preview), 1200);
    if (!button) return 'Couldn’t remove the attachment in Gemini.';
    clickControl(button);
    const removed = await wait(() => findAttachmentPreviews().length === count - 1, 3000);
    pushState(true);
    return removed ? '' : 'Gemini didn’t remove the attachment.';
  };

  const clearAllAttachments = async () => {
    for (let count = findAttachmentPreviews().length; count > 0; count--) {
      const error = await removeAttachment(count - 1, count);
      if (error) return error;
    }
    // Reset file inputs so re-attaching the exact same file fires 'change' cleanly
    document.querySelectorAll('input[type="file"]').forEach((input) => {
      try { input.value = ''; } catch (_) {}
    });
    pushState(true);
    return '';
  };

  const attachFile = async ({ file: value, count }) => {
    if (signInControl()) return 'sign-in-required';
    attaching = true;
    try {
      const box = await wait(editor, 15000);
      if (!box) return 'Gemini composer is unavailable.';
      if (signInControl()) return 'sign-in-required';

      if (findAttachmentPreviews().length !== count) return 'Gemini’s attachments changed. Retry the upload.';
      const raw = atob(value.base64);
      const bytes = new Uint8Array(raw.length);
      for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
      const file = new File([bytes], value.name, { type: value.mimeType });
      const data = new DataTransfer();
      data.items.add(file);

      const input = fileInput(value.mimeType);
      if (input) {
        input.value = '';
        input.files = data.files;
        input.dispatchEvent(new Event('change', { bubbles: true }));
      } else {
        // Fallback for Gemini UI layouts that lazy-mount <input type="file">:
        // dispatch a native paste event and fall back to drop if paste wasn't handled.
        box.focus();
        let handled = false;
        try {
          const pasteEvent = new ClipboardEvent('paste', {
            bubbles: true,
            cancelable: true,
            clipboardData: data,
          });
          box.dispatchEvent(pasteEvent);
          await sleep(120);
          handled = pasteEvent.defaultPrevented || findAttachmentPreviews().length > count;
        } catch (_) {}
        if (!handled) {
          const dropEvent = new DragEvent('drop', {
            bubbles: true,
            cancelable: true,
            dataTransfer: data,
          });
          box.dispatchEvent(dropEvent);
        }
      }
      pushState(true);

      const done = await wait(() => {
        const items = findAttachmentPreviews();
        if (items.length !== count + 1) return false;
        return items.every(item => !item.querySelector('.gem-attachment-content.loading, [aria-busy="true"]'));
      }, 30000);
      pushState(true);
      if (done) return '';
      if (signInControl()) return 'sign-in-required';
      return `Gemini didn’t finish uploading ${value.name}.`;
    } finally {
      attaching = false;
      updateObservationMode();
    }
  };

  const setPromptText = (box, text) => {
    box.focus();
    // Clear existing content cleanly and insert lines as <p> elements for Quill/rich-textarea compatibility
    box.textContent = '';
    const lines = text.split('\n');
    if (lines.length === 1) {
      const p = document.createElement('p');
      p.textContent = text;
      box.appendChild(p);
    } else {
      for (const line of lines) {
        const p = document.createElement('p');
        if (line) p.textContent = line;
        else p.appendChild(document.createElement('br'));
        box.appendChild(p);
      }
    }
    box.classList.remove('ql-blank');
    box.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
    box.dispatchEvent(new Event('change', { bubbles: true }));
  };

  const editPrompt = async ({ turnIndex, originalText, text }) => {
    const path = location.pathname;
    const user = document.querySelectorAll('.conversation-container')[turnIndex]?.querySelector('user-query');
    if (!user || extractUserTextCached(user) !== originalText) return 'That prompt is no longer available to edit.';
    if (stopButton() || document.querySelector('pending-request.conversation-container')) {
      return 'Wait for Gemini to finish responding before editing a prompt.';
    }
    const current = () => user.isConnected && location.pathname === path;
    const action = label => [...user.querySelectorAll('button')]
      .find(button => button.textContent.trim() === label && usableControl(button));

    user.scrollIntoView({ block: 'center', behavior: 'instant' });
    user.dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));
    const edit = await wait(() => {
      const control = user.querySelector(editPromptSelector);
      if (!current()) return true;
      return control && listenButton(control);
    }, 3000);
    if (!current() || !edit?.click) return 'Gemini doesn’t offer Edit for this prompt.';
    edit.click();
    try {
      const box = await wait(() => !current() || editor(user), 3000);
      if (!current() || !box?.focus) return 'Gemini’s prompt editor didn’t open.';
      setPromptText(box, text);
      const update = await wait(() => !current() || action('Update'), 3000);
      if (!current() || !update?.click) return 'Gemini didn’t accept the edited text.';
      update.click();
      if (!await wait(() => !box.isConnected, 6000)) return 'Gemini didn’t submit the edit. Try again.';
      return '';
    } finally {
      if (current() && editor(user)) action('Cancel')?.click();
    }
  };

  let sendEpoch = 0;

  globalThis.miniGemOverlay = async (action, payload) => {
    if (action === 'set-active') {
      isOverlayActive = Boolean(payload);
      updateObservationMode();
      if (isOverlayActive) pushState(true);
      return '';
    }
    if (action === 'snapshot' || action === 'refresh') {
      pushState(action === 'snapshot');
      return '';
    }
    if (action === 'apply-defaults') {
      await queueSavedModelDefaults(true);
      return '';
    }
    if (action === 'attach') {
      updateObservationMode();
      return await attachFile(payload);
    }
    if (action === 'remove-attachment') return removeAttachment(payload.index, payload.count);
    if (action === 'clear-attachments') return clearAllAttachments();
    if (action === 'stop') {
      sendEpoch++;
      const btn = stopButton();
      if (btn) btn.click();
      pushState(true);
      updateObservationMode();
      return '';
    }
    if (action === 'listen') {
      busyWithAction = true;
      updateObservationMode();
      try {
        const err = await startOfficialListen(payload?.turnIndex);
        setTimeout(() => pushState(true), 200);
        return err;
      } finally {
        busyWithAction = false;
        updateObservationMode();
      }
    }
    if (action === 'check-reply') {
      // Gemini defers rendering outside the viewport. The native transcript
      // scrolls independently of the backing page.
      const turns = document.querySelectorAll('.conversation-container');
      const latest = turns[turns.length - 1];
      const target = latest?.querySelector('model-response:last-of-type') || latest;
      if (target) {
        const bounds = target.getBoundingClientRect();
        if (bounds.bottom > innerHeight || bounds.top < 0) {
          target.scrollIntoView({ block: 'end', behavior: 'instant' });
        }
      }
      return pushState(true) || 'no-handler';
    }
    if (action === 'listen-state') {
      // Gemini can also play from a detached element. Defer to WebKit in that case.
      if (!readingAudio) return '';
      if (readingAudio.ended) return 'ended';
      return readingAudio.paused || readingAudio.muted || !readingAudio.volume ? 'paused' : 'playing';
    }
    if (action === 'listen-focus-lost') {
      focusRecoveryUntil = performance.now() + 1200;
      recoverReadingAudio();
      return '';
    }
    if (action === 'end-listen') {
      endReading();
      return '';
    }
    if (action === 'stop-listen') {
      stopOfficialListen();
      pushState(true);
      updateObservationMode();
      return '';
    }
    if (action === 'edit-prompt') {
      busyWithAction = true;
      updateObservationMode();
      try {
        return await editPrompt(payload);
      } finally {
        busyWithAction = false;
        updateObservationMode();
      }
    }
    if (action === 'send') {
      const epoch = ++sendEpoch;
      busyWithAction = true;
      updateObservationMode();
      try {
        // Ensure saved Default model / thinking level have finished applying before sending on a new chat
        const route = isNewChat() ? '__new_chat__' : location.pathname;
        if (isNewChat() && defaultsAppliedForRoute !== route) {
          queueSavedModelDefaults(false);
        }
        await Promise.race([defaultsInFlight, sleep(3500)]);
        if (probingThinking) await wait(() => !probingThinking, 1500);
        if (signInControl()) return 'sign-in-required';
        const box = await wait(editor, 15000);
        if (!box) return 'Gemini composer did not load. Try reloading.';
        if (epoch !== sendEpoch) return '';

        if (payload.attachmentCount === 0 && findAttachmentPreviews().length) {
          const error = await clearAllAttachments();
          if (error) return error;
        }
        const readyToSend = () => {
          const items = findAttachmentPreviews();
          return !attaching && items.length === payload.attachmentCount &&
            items.every(item => !item.querySelector('.gem-attachment-content.loading, [aria-busy="true"]'));
        };
        if (!readyToSend()) return 'Gemini’s attachments changed. Retry the upload.';

        const text = (payload?.text || '').trim();
        if (text) {
          setPromptText(box, text);
        } else if (box.textContent.trim()) {
          // Image-only send: clear any stale draft text sitting in the hidden composer
          box.textContent = '';
          box.classList.add('ql-blank');
          box.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'deleteContentBackward', data: null }));
        }

        // Wait briefly for the Send button to become enabled
        const btn = await wait(() => {
          const b = sendButton();
          if (!b) return null;
          if (b.disabled || b.getAttribute('aria-disabled') === 'true') return null;
          return b;
        }, 6000);

        if (epoch !== sendEpoch) return '';
        if (!readyToSend()) return 'Gemini’s attachments changed. Retry the upload.';
        if (!btn && payload.attachmentCount) return 'Gemini isn’t ready to send these attachments.';
        const latestUser = () => {
          const users = document.querySelectorAll('.conversation-container user-query');
          return users[users.length - 1];
        };
        const previous = latestUser();
        const previousText = previous?.textContent;
        if (btn) btn.click();
        else box.dispatchEvent(new KeyboardEvent('keydown', {
          key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true,
        }));

        // A click (especially synthetic Enter) is not an acknowledgement. Never auto-resend.
        const accepted = await wait(() => {
          if (epoch !== sendEpoch || stopButton()) return true;
          const user = latestUser();
          return user && (user !== previous || user.textContent !== previousText);
        }, 8000);
        pushState(true);
        if (accepted) return '';
        return signInControl() ? 'sign-in-required' : 'Gemini didn’t confirm the send. Check the chat before retrying.';
      } finally {
        busyWithAction = false;
        updateObservationMode();
      }
    }
    return 'Unknown overlay action.';
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', startObserving, { once: true });
  } else {
    startObserving();
  }
})();

// Runs in a private WKContentWorld. No native functions are exposed to the page.
(() => {
  if (location.origin !== 'https://gemini.google.com') return;
  const isChat = () => /^\/(?:u\/\d+\/)?app(?:\/|$)/.test(location.pathname);
  const isNew = () => /^\/(?:u\/\d+\/)?app\/?$/.test(location.pathname);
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
  if (!isChat()) return;
  // GEMINI_REFINED
})();

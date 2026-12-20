// Offsets the top-left header bar inside full-screen cross-origin image/file preview iframes below macOS traffic lights.
(() => {
  if (window === window.top) return;
  if (globalThis.__miniGemSubframeOffsetInstalled) return;
  globalThis.__miniGemSubframeOffsetInstalled = true;

  let observer = null;
  let scheduled = false;

  const shiftHeader = () => {
    scheduled = false;
    if (window.innerWidth < 400 || window.innerHeight < 300) return;
    if (document.querySelector('[data-minigem-sub-header="1"]')) {
      observer?.disconnect();
      return;
    }
    for (const btn of document.querySelectorAll('button, [role="button"]')) {
      const r = btn.getBoundingClientRect();
      if (r.width >= 14 && r.height >= 14 && r.top >= 0 && r.top < 54 && r.left >= 0 && r.left < 120) {
        let hdr = btn;
        let cur = btn.parentElement;
        while (cur && cur !== document.body && cur !== document.documentElement) {
          const cr = cur.getBoundingClientRect();
          if (cr.height <= 110 && cr.top < 56) hdr = cur;
          else break;
          cur = cur.parentElement;
        }
        hdr.setAttribute('data-minigem-sub-header', '1');
        hdr.style.setProperty('transform', 'translateY(34px)', 'important');
        observer?.disconnect();
        return;
      }
    }
  };

  shiftHeader();
  if (!document.querySelector('[data-minigem-sub-header="1"]')) {
    observer = new MutationObserver(() => {
      if (scheduled) return;
      scheduled = true;
      requestAnimationFrame(shiftHeader);
    });
    observer.observe(document.documentElement, { childList: true, subtree: true });
    setTimeout(shiftHeader, 200);
    setTimeout(shiftHeader, 600);
    // Stop observing non-lightbox iframes after initial load settle
    setTimeout(() => observer?.disconnect(), 3000);
  }
})();

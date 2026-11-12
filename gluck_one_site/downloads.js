(function (root) {
  function validatePublishedDownload(item, pageOrigin) {
    if (!item || item.status !== 'published') return null;
    if (typeof item.label !== 'string' || !item.label.trim()) return null;
    if (typeof item.version !== 'string' || !item.version.trim()) return null;
    if (typeof item.fileName !== 'string' || !item.fileName.trim()) return null;
    if (typeof item.sha256 !== 'string' || !/^[a-f0-9]{64}$/i.test(item.sha256)) return null;
    if (!item.signature || item.signature.status !== 'verified') return null;

    let url;
    try {
      url = new URL(item.url);
    } catch (_) {
      return null;
    }
    if (url.protocol !== 'https:' || url.origin === pageOrigin) return null;
    if (url.username || url.password) return null;
    return { url: url.href };
  }

  const api = { validatePublishedDownload };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (root) root.GluckOneDownloads = api;
})(typeof window !== 'undefined' ? window : globalThis);

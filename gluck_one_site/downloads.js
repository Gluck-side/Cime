(function (root) {
  function validatePublishedDownload(item, pageOrigin) {
    if (!item || item.status !== 'published') return null;
    if (typeof item.label !== 'string' || !item.label.trim()) return null;
    if (typeof item.version !== 'string' || !item.version.trim()) return null;
    if (typeof item.releasedAt !== 'string' || Number.isNaN(Date.parse(item.releasedAt))) return null;

    let url;
    try {
      url = new URL(item.url);
    } catch (_) {
      return null;
    }
    if (url.protocol !== 'https:') return null;
    if (url.username || url.password) return null;

    if (item.deliveryMethod === 'microsoft_store') {
      if (item.platform !== 'windows' || url.hostname !== 'apps.microsoft.com'
          || !/^\/detail\/[A-Za-z0-9]+\/?$/i.test(url.pathname)) return null;
      return {
        url: url.href,
        actionLabel: item.actionLabel || 'Installer depuis Microsoft Store',
      };
    }

    if (typeof item.fileName !== 'string' || !item.fileName.trim()) return null;
    if (!Number.isSafeInteger(item.sizeBytes) || item.sizeBytes <= 0) return null;
    if (typeof item.sha256 !== 'string' || !/^[a-f0-9]{64}$/i.test(item.sha256)) return null;
    if (!item.signature || item.signature.status !== 'verified') return null;
    if (url.origin === pageOrigin && !/^\/releases\/[A-Za-z0-9._+-]+\.apk$/i.test(url.pathname)) return null;
    return { url: url.href };
  }

  const api = { validatePublishedDownload };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (root) root.CimeDownloads = api;
})(typeof window !== 'undefined' ? window : globalThis);

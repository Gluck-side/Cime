const toggle = document.querySelector('.nav-toggle');
const nav = document.querySelector('#main-nav');
toggle?.addEventListener('click', () => {
  const open = nav.classList.toggle('open');
  toggle.setAttribute('aria-expanded', String(open));
});

const siteRoot = new URL('.', document.currentScript?.src || window.location.href);
const siteConfigPromise = fetch(new URL('site-config.json', siteRoot), { cache: 'no-store' })
  .then(response => response.ok ? response.json() : {})
  .catch(() => ({}));

function appendText(parent, tag, text, className) {
  const element = document.createElement(tag);
  element.textContent = text;
  if (className) element.className = className;
  parent.append(element);
  return element;
}

function loadAnalytics(measurementId) {
  if (!/^G-[A-Z0-9]{6,}$/i.test(measurementId || '')) return;
  if (window.__cimeAnalyticsLoaded) return;
  window.__cimeAnalyticsLoaded = true;
  window.dataLayer = window.dataLayer || [];
  window.gtag = function () { window.dataLayer.push(arguments); };
  window.gtag('js', new Date());
  window.gtag('consent', 'default', {
    analytics_storage: 'granted',
    ad_storage: 'denied',
    ad_user_data: 'denied',
    ad_personalization: 'denied'
  });
  window.gtag('config', measurementId, {
    send_page_view: true,
    allow_google_signals: false,
    allow_ad_personalization_signals: false
  });
  const script = document.createElement('script');
  script.async = true;
  script.src = 'https://www.googletagmanager.com/gtag/js?id=' + encodeURIComponent(measurementId);
  script.referrerPolicy = 'strict-origin-when-cross-origin';
  document.head.append(script);
}

function initCookieConsent(config) {
  const measurementId = typeof config.analyticsMeasurementId === 'string'
    ? config.analyticsMeasurementId.trim() : '';
  const hasAnalytics = /^G-[A-Z0-9]{6,}$/i.test(measurementId);
  const key = 'cime.optional-analytics-consent.v1';
  const noticeKey = 'cime.privacy-notice-dismissed.v1';
  let consent = null;
  try { consent = localStorage.getItem(key); } catch (_) { /* Storage may be disabled. */ }

  const banner = document.createElement('section');
  banner.className = 'cookie-consent';
  banner.id = 'cookie-consent';
  banner.setAttribute('role', 'region');
  banner.setAttribute('aria-label', 'Préférences de confidentialité');
  banner.hidden = true;
  const copy = document.createElement('div');
  copy.className = 'cookie-consent-copy';
  banner.append(copy);
  const actions = document.createElement('div');
  actions.className = 'cookie-consent-actions';
  banner.append(actions);
  document.body.append(banner);

  const closeBanner = () => { banner.hidden = true; };
  const saveConsent = value => {
    consent = value;
    try { localStorage.setItem(key, value); } catch (_) { /* Consent remains in memory. */ }
    closeBanner();
    if (value === 'accepted') loadAnalytics(measurementId);
  };

  function showBanner() {
    copy.replaceChildren();
    actions.replaceChildren();
    if (!hasAnalytics) {
      appendText(copy, 'strong', 'Mesure d’audience désactivée');
      appendText(copy, 'p', 'Aucun outil de mesure ni cookie de suivi n’est configuré sur cette vitrine. Vos choix de langue et d’affichage restent enregistrés uniquement sur votre appareil.');
      const close = appendText(actions, 'button', 'Fermer', 'button secondary cookie-button');
      close.type = 'button';
      close.addEventListener('click', () => {
        try { localStorage.setItem(noticeKey, 'dismissed'); } catch (_) { /* Notice remains dismissible for this visit. */ }
        closeBanner();
      });
    } else {
      appendText(copy, 'strong', 'Choisissez si CIME peut mesurer les visites');
      appendText(copy, 'p', 'La mesure d’audience est facultative. Elle ne démarre qu’après votre accord; les fonctions publicitaires sont désactivées. Vous pouvez modifier ce choix depuis le bas de page.');
      const reject = appendText(actions, 'button', 'Refuser', 'button secondary cookie-button');
      reject.type = 'button';
      reject.addEventListener('click', () => saveConsent('rejected'));
      const accept = appendText(actions, 'button', 'Accepter la mesure', 'button primary cookie-button');
      accept.type = 'button';
      accept.addEventListener('click', () => saveConsent('accepted'));
    }
    banner.hidden = false;
  }

  const footerLinks = document.querySelector('.footer-links');
  if (footerLinks && !footerLinks.querySelector('[data-cookie-settings]')) {
    const settings = appendText(footerLinks, 'button', 'Préférences cookies', 'footer-cookie-settings');
    settings.type = 'button';
    settings.dataset.cookieSettings = '';
  }
  document.querySelectorAll('[data-cookie-settings]').forEach(button =>
    button.addEventListener('click', showBanner));

  const privacySignal = navigator.globalPrivacyControl === true
    || navigator.doNotTrack === '1'
    || window.doNotTrack === '1';
  if (privacySignal) {
    if (consent !== 'rejected') {
      try { localStorage.setItem(key, 'rejected'); } catch (_) { /* Honor signal for this visit. */ }
    }
    consent = 'rejected';
  }
  if (hasAnalytics && consent === 'accepted' && !privacySignal) loadAnalytics(measurementId);
  else if (hasAnalytics && consent !== 'rejected' && !privacySignal) showBanner();
  else if (!hasAnalytics) {
    let noticeDismissed = false;
    try { noticeDismissed = localStorage.getItem(noticeKey) === 'dismissed'; } catch (_) { /* Show the notice for this visit. */ }
    if (!noticeDismissed) showBanner();
  }
}

async function loadSiteConfig() {
  const config = await siteConfigPromise;
  document.querySelectorAll('[data-site-config]').forEach(element => {
    const value = config[element.dataset.siteConfig];
    if (typeof value === 'string' && value.trim()) element.textContent = value;
  });
  if (typeof config.releaseManifest === 'string' && config.releaseManifest.trim()) {
    document.querySelectorAll('[data-release-manifest]').forEach(element => {
      element.dataset.releaseManifest = new URL(config.releaseManifest, siteRoot).href;
    });
  }
  initCookieConsent(config);
}

// Safe, dependency-free renderer for the checked-in Markdown legal drafts.
async function renderDraft(targetId, sourceUrl) {
  const target = document.getElementById(targetId);
  if (!target) return;
  try {
    const response = await fetch(sourceUrl, { cache: 'no-store' });
    if (!response.ok) throw new Error('document unavailable');
    const config = await siteConfigPromise;
    const placeholders = {
      publisherName: config.publisherName || '[éditeur à configurer]',
      publisherCapacity: config.publisherCapacity || '[capacité à confirmer]',
      publisherAddress: config.publisherAddress || '[adresse à compléter]',
      publisherEmail: config.publisherEmail || '[coordonnées à compléter]'
    };
    let markdown = await response.text();
    for (const [key, value] of Object.entries(placeholders))
      markdown = markdown.split('[[' + key + ']]').join(value);
    const lines = markdown.split(/\r?\n/);
    let list = null;
    for (const line of lines) {
      if (!line.trim()) { list = null; continue; }
      const heading = line.match(/^(#{1,3})\s+(.*)$/);
      if (heading) {
        list = null;
        const element = document.createElement(`h${heading[1].length}`);
        element.textContent = heading[2];
        target.append(element);
        continue;
      }
      if (/^>\s?/.test(line)) {
        list = null;
        appendText(target, 'blockquote', line.replace(/^>\s?/, ''));
        continue;
      }
      if (/^---+$/.test(line.trim())) { list = null; target.append(document.createElement('hr')); continue; }
      if (/^[-*]\s+/.test(line)) {
        if (!list) { list = document.createElement('ul'); target.append(list); }
        appendText(list, 'li', line.replace(/^[-*]\s+/, ''));
        continue;
      }
      if (/^\|/.test(line)) continue;
      list = null;
      appendText(target, 'p', line.replace(/\*\*(.*?)\*\*/g, '$1').replace(/`([^`]+)`/g, '$1'));
    }
  } catch (_) {
    target.textContent = 'Le document ne peut pas être chargé dans cet aperçu. Réessayez plus tard ou contactez l’assistance.';
  }
}

async function renderPublishedDownloads(target) {
  const status = document.getElementById('release-status');
  const historyTarget = document.getElementById('release-history');
  const formatBytes = value => {
    if (!Number.isSafeInteger(value) || value <= 0) return 'Taille non renseignée';
    const units = ['octets', 'Ko', 'Mo', 'Go'];
    let amount = value;
    let unit = 0;
    while (amount >= 1024 && unit < units.length - 1) { amount /= 1024; unit++; }
    return new Intl.NumberFormat('fr-FR', { maximumFractionDigits: unit ? 1 : 0 }).format(amount) + ' ' + units[unit];
  };
  const formatDate = value => {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? 'Date non renseignée' : new Intl.DateTimeFormat('fr-FR', { dateStyle: 'long', timeZone: 'UTC' }).format(date);
  };
  const safeExternalUrl = value => {
    try {
      const url = new URL(value, window.location.origin);
      return url.protocol === 'https:' ? url.href : null;
    } catch (_) { return null; }
  };
  try {
    const response = await fetch(target.dataset.releaseManifest, { cache: 'no-store' });
    if (!response.ok) throw new Error('release manifest unavailable');
    const manifest = await response.json();
    let published = 0;
    for (const item of Array.isArray(manifest.downloads) ? manifest.downloads : []) {
      const card = Array.from(target.querySelectorAll('[data-platform]'))
        .find(element => element.dataset.platform === item.platform);
      if (!card) continue;
      const release = window.CimeDownloads?.validatePublishedDownload(item, window.location.origin);
      if (!release) continue;
      const action = card.querySelector('.release-action');
      const link = document.createElement('a');
      link.className = 'button primary release-action';
      link.href = release.url;
      link.target = '_blank';
      link.rel = 'noopener noreferrer';
      link.textContent = 'Télécharger ' + item.label + ' ' + item.version;
      action?.replaceWith(link);
      const version = card.querySelector('[data-release-version]');
      const size = card.querySelector('[data-release-size]');
      const date = card.querySelector('[data-release-date]');
      const hash = card.querySelector('[data-release-hash]');
      if (version) version.textContent = item.version;
      if (size) size.textContent = formatBytes(item.sizeBytes);
      if (date) date.textContent = formatDate(item.releasedAt);
      if (hash) {
        hash.hidden = false;
        hash.textContent = 'SHA-256 : ' + item.sha256.toUpperCase();
      }
      const notesUrl = safeExternalUrl(item.releaseNotesUrl);
      if (notesUrl) {
        const notes = document.createElement('a');
        notes.href = notesUrl;
        notes.rel = 'noopener noreferrer';
        notes.textContent = 'Notes de mise à jour';
        const hashParent = card.querySelector('.release-meta');
        hashParent?.append(document.createTextNode(' · '), notes);
      }
      if (typeof item.minimumVersion === 'string' && item.minimumVersion.trim()) {
        const minimum = document.createElement('p');
        minimum.className = 'small release-requirement';
        minimum.textContent = 'Configuration minimale : ' + item.minimumVersion
          + (Array.isArray(item.architectures) && item.architectures.length ? ' · ' + item.architectures.join(', ') : '');
        card.querySelector('div')?.append(minimum);
      }
      published++;
    }
    if (historyTarget) {
      const releases = Array.isArray(manifest.history) ? manifest.history : [];
      const validHistory = releases.filter(item => item && typeof item.version === 'string'
        && typeof item.releasedAt === 'string' && !Number.isNaN(Date.parse(item.releasedAt))
        && typeof item.label === 'string' && item.label.trim());
      if (validHistory.length) {
        historyTarget.replaceChildren();
        for (const item of validHistory) {
          const entry = document.createElement('article');
          entry.className = 'history-entry';
          const heading = document.createElement('h3');
          heading.textContent = item.label + ' · ' + item.version;
          const date = document.createElement('p');
          date.className = 'small';
          date.textContent = formatDate(item.releasedAt);
          entry.append(heading, date);
          if (Array.isArray(item.notes)) {
            const list = document.createElement('ul');
            for (const note of item.notes) {
              if (typeof note === 'string' && note.trim()) {
                const li = document.createElement('li');
                li.textContent = note;
                list.append(li);
              }
            }
            if (list.childElementCount) entry.append(list);
          }
          historyTarget.append(entry);
        }
      }
    }
    if (published && status)
      status.textContent = 'Des versions vérifiées sont disponibles. Téléchargez uniquement depuis les liens de cette page et contrôlez leur empreinte SHA-256.';
  } catch (_) {
    if (status) status.textContent = 'Le catalogue de versions ne peut pas être chargé. Aucun ancien build de développement n’est proposé.';
  }
}

document.addEventListener('DOMContentLoaded', () => {
  loadSiteConfig();
  document.querySelectorAll('[data-draft]').forEach(element =>
    renderDraft(element.id, element.dataset.draft));
  document.querySelectorAll('[data-release-manifest]').forEach(renderPublishedDownloads);
});

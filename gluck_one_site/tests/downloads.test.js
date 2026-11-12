const test = require('node:test');
const assert = require('node:assert/strict');
const { validatePublishedDownload } = require('../downloads.js');

const pageOrigin = 'https://gluckone.example';
const validItem = {
  status: 'published',
  label: 'Android',
  version: '1.2.3',
  fileName: 'cime.apk',
  url: 'https://github.com/Gluck-side/Cime/releases/download/v1.2.3/cime.apk',
  sha256: 'a'.repeat(64),
  signature: { status: 'verified' }
};

test('allows a signed release with a valid hash on an external HTTPS host', () => {
  const result = validatePublishedDownload(validItem, pageOrigin);
  assert.equal(result.url, validItem.url);
});

test('keeps links unavailable until status is published', () => {
  assert.equal(validatePublishedDownload({ ...validItem, status: 'preparing' }, pageOrigin), null);
});

test('rejects releases without a verified signature or valid SHA-256', () => {
  assert.equal(validatePublishedDownload({ ...validItem, signature: { status: 'unsigned' } }, pageOrigin), null);
  assert.equal(validatePublishedDownload({ ...validItem, sha256: 'not-a-hash' }, pageOrigin), null);
});

test('rejects insecure, same-site, or credential-bearing links', () => {
  assert.equal(validatePublishedDownload({ ...validItem, url: 'http://downloads.example/file.apk' }, pageOrigin), null);
  assert.equal(validatePublishedDownload({ ...validItem, url: pageOrigin + '/file.apk' }, pageOrigin), null);
  assert.equal(validatePublishedDownload({ ...validItem, url: 'https://user:secret@downloads.example/file.apk' }, pageOrigin), null);
});

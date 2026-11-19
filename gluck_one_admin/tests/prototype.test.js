import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import test from 'node:test';
import vm from 'node:vm';

const adminRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const prototypePath = resolve(adminRoot, 'prototypes/supercontrol-preview.html');
const packageJson = JSON.parse(readFileSync(resolve(adminRoot, 'package.json'), 'utf8'));
const appSource = readFileSync(resolve(adminRoot, 'src/main.tsx'), 'utf8');
const html = readFileSync(prototypePath, 'utf8');
const inlineScripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
assert.equal(inlineScripts.length, 1, 'the prototype has one inline application script');

function loadPrototype() {
  const saveButton = {
    listeners: {},
    addEventListener(name, callback) {
      this.listeners[name] = callback;
    },
  };
  const featureInput = {
    dataset: { planCode: 'Standard', featureId: 'analytics' },
    checked: true,
  };
  const ficheInput = {
    dataset: { sheetPlan: 'Basique', sheetTitle: 'Réservation' },
    checked: true,
  };
  const stage = { innerHTML: '' };
  const modal = { hidden: true, addEventListener() {} };
  const document = {
    querySelector(selector) {
      if (selector === '#stage') return stage;
      if (selector === '#modal') return modal;
      return null;
    },
    querySelectorAll(selector) {
      if (selector === '.nav button') return [];
      if (selector === '[data-action="save-plans"]') return [saveButton];
      if (selector === '[data-plan-code][data-feature-id]') return [featureInput];
      if (selector === '[data-sheet-plan][data-sheet-title]') return [ficheInput];
      return [];
    },
    createElement() {
      return { className: '', textContent: '', remove() {} };
    },
    body: { appendChild() {} },
  };
  const context = {
    document,
    window: { scrollTo() {} },
    setTimeout(callback) {
      callback();
    },
    console,
  };
  vm.runInNewContext(
    `${inlineScripts[0][1]}\nglobalThis.__test = { renderPlans, renderSheets, planRights, sheetRights };`,
    context,
    { filename: prototypePath },
  );
  return { context, saveButton };
}

test('the plan room toggles an entitlement and the fiche catalog reflects it', () => {
  const { context, saveButton } = loadPrototype();
  const prototype = context.__test;

  assert.match(prototype.renderPlans(), /data-feature-id="analytics"/);
  assert.equal(prototype.sheetRights['Réservation'].Basique, false);
  saveButton.listeners.click();

  assert.equal(prototype.planRights.Standard.analytics, true);
  assert.equal(prototype.sheetRights['Réservation'].Basique, true);
  assert.match(prototype.renderSheets(), /Accès : Basique · Standard · Complet/);
});

test('the prototype labels unfinished functions and does not advertise a voice quota', () => {
  const { context } = loadPrototype();
  const plansView = context.__test.renderPlans();

  assert.match(plansView, /Pas encore livré/);
  assert.match(plansView, /Saisie vocale VIGIE/);
  assert.doesNotMatch(plansView, /Minutes VIGIE/);
});

test('the private Super Admin development servers only bind loopback', () => {
  assert.equal(packageJson.scripts.dev, 'vite --host 127.0.0.1');
  assert.equal(packageJson.scripts.preview, 'vite preview --host 127.0.0.1');
});

test('the private Super Admin session is not persisted by the browser client', () => {
  assert.match(appSource, /persistSession:\s*false/);
  assert.match(appSource, /autoRefreshToken:\s*true/);
});

test('the real Super Admin console refuses non-local browser hosts', () => {
  const declaration = appSource.match(
    /function isPrivateAdminHost\(hostname:string\) \{[\s\S]*?\n\}/,
  )?.[0];
  assert.ok(declaration, 'the loopback-only runtime guard is present');
  const isPrivateAdminHost = vm.runInNewContext(
    `${declaration.replace('(hostname:string)', '(hostname)')}\nisPrivateAdminHost`,
  );
  assert.equal(isPrivateAdminHost('127.0.0.1'), true);
  assert.equal(isPrivateAdminHost('localhost'), true);
  assert.equal(isPrivateAdminHost('[::1]'), true);
  assert.equal(isPrivateAdminHost('cime-admin-staging.onrender.com'), false);
  assert.equal(isPrivateAdminHost('localhost.example.com'), false);
  assert.match(appSource, /private-console-blocked/);
});

test('the presentation prototype is kept out of the public build directory', () => {
  assert.equal(existsSync(resolve(adminRoot, 'public/prototype.html')), false);
  assert.equal(existsSync(prototypePath), true);
  assert.doesNotMatch(appSource, /href=["']\/prototype\.html["']/);
});

test('Super Admin annual subscription prices equal ten monthly base prices', () => {
  const declaration = appSource.match(
    /function planAmount\(plan:Plan,months:number\) \{[\s\S]*?\n\}/,
  )?.[0];
  assert.ok(declaration, 'the Admin price calculator is present');
  const calculate = vm.runInNewContext(
    `${declaration.replace('plan:Plan,months:number', 'plan,months')}\nplanAmount`,
    { Date },
  );
  const monthly = {
    monthly_price: 3000,
    promo_price: null,
    period_months: 1,
  };
  const annual = { ...monthly, period_months: 12 };
  assert.equal(calculate(monthly, 12), 30000);
  assert.equal(calculate(annual, 12), 30000);
  assert.equal(calculate(annual, 24), 60000);
});

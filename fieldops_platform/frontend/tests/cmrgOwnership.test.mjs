import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const sourceRoot = new URL('../src/', import.meta.url);

test('public CMRG copy describes owned features without competitor branding or subscription pricing', async () => {
  const [landing, exports, situationRoom, payouts] = await Promise.all([
    readFile(new URL('MarketingLandingPage.jsx', sourceRoot), 'utf8'),
    readFile(new URL('ExportCenter.jsx', sourceRoot), 'utf8'),
    readFile(new URL('SituationRoom.jsx', sourceRoot), 'utf8'),
    readFile(new URL('PayoutsPanel.jsx', sourceRoot), 'utf8'),
  ]);
  const userFacingCopy = `${landing}\n${exports}\n${situationRoom}\n${payouts}`.toLowerCase();

  assert.doesNotMatch(userFacingCopy, /surveycto|wecollect/);
  assert.match(landing, /no per-user or per-submission software licence fees/i);
  assert.match(landing, /hosting, database, storage, domain, backups/i);
  assert.match(landing, /Finance controls/);
  assert.match(landing, /Offline field collection/);
  assert.match(situationRoom, /openEnumerator/);
  assert.match(situationRoom, /FieldMessenger/);
  assert.match(situationRoom, /Recent submissions/);
  assert.match(situationRoom, /Relevant evidence/);
  assert.match(payouts, /Payment register/);
  assert.match(payouts, /who has been paid/);
});

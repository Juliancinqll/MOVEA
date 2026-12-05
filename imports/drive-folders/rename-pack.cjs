// Renames the Tami package (title and description) in Firestore.
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const id = 'drive_pack_tami_tutoriales';
const fields = {
  title: {stringValue: 'Pack Tami'},
  description: {stringValue: 'Cuatro coreografías paso a paso con Tami: BAD de ATEEZ, GABRIELA de KATSEYE, This That de Stray Kids y ROCKSTAR de Lisa. Aprende cada una con calma y practica a tu ritmo.'},
};
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = `https://firestore.googleapis.com/v1/${root}/packages/${id}`;
  const r = await fetch(`${url}?updateMask.fieldPaths=title&updateMask.fieldPaths=description&currentDocument.exists=true`, {method: 'PATCH', headers, body: JSON.stringify({fields})});
  assert(r.ok, `HTTP ${r.status} ${await r.text()}`);
  const doc = await (await fetch(url, {headers})).json();
  assert.equal(doc.fields.title.stringValue, 'Pack Tami');
  console.log('Paquete:', doc.fields.title.stringValue);
})().catch(e => {console.error(e.message); process.exitCode = 1;});

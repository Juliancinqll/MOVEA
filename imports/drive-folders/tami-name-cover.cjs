// Instructor name "Tami" and ROCKSTAR cover = clean frame of the face-to-camera video (part 2).
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const image = 'https://lh3.googleusercontent.com/d/1CU83FqsO_1Df7WAGRDbNTNI3KDCYfS7Q=w1200';
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = p => `https://firestore.googleapis.com/v1/${root}/${p}`;
  const patch = async (p, field, value) => {
    const r = await fetch(`${url(p)}?updateMask.fieldPaths=${field}&currentDocument.exists=true`, {method: 'PATCH', headers, body: JSON.stringify({fields: {[field]: {stringValue: value}}})});
    assert(r.ok, `${p}: HTTP ${r.status} ${await r.text()}`);
    assert.equal((await (await fetch(url(p), {headers})).json()).fields[field].stringValue, value);
    console.log(p, field, '->', value);
  };
  await patch('instructors/drive_tami_tutoriales', 'name', 'Tami');
  await patch('courses/drive_15tiX2NNcGXPjYc0C0NEOctY9ESw4_6kE', 'image_url', image);
})().catch(e => {console.error(e.message); process.exitCode = 1;});

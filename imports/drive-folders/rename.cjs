// Renames three Drive courses in Firestore.
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const titles = {
  '1s4T7Y4r4CufjXsRBwmR': 'Baile para principiantes',
  'drive_1xBYtgfl3FBJGBIkPc8yVLkKqGRYOe-jn': 'DIE FOR YOU - Mirror Dance practice',
  'drive_1Y9XyL98YSDeA0RSV7AEqzVUS0AO6nDb9': 'This That de Stray Kids - paso a paso',
};
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = id => `https://firestore.googleapis.com/v1/${root}/courses/${id}`;
  for (const [id, title] of Object.entries(titles)) {
    const r = await fetch(`${url(id)}?updateMask.fieldPaths=title&currentDocument.exists=true`, {method: 'PATCH', headers, body: JSON.stringify({fields: {title: {stringValue: title}}})});
    assert(r.ok, `${id}: HTTP ${r.status} ${await r.text()}`);
    const doc = await (await fetch(url(id), {headers})).json();
    assert.equal(doc.fields.title.stringValue, title);
    console.log(id, '->', title);
  }
})().catch(e => {console.error(e.message); process.exitCode = 1;});

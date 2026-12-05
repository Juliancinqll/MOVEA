// Changes the cover of "ROCKSTAR de Lisa - paso a paso" to a frame of the dance rehearsal video.
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const id = 'drive_15tiX2NNcGXPjYc0C0NEOctY9ESw4_6kE';
const image = 'https://lh3.googleusercontent.com/d/16yLCmmqh5vI5TYOAORhHFmKr1OwDHF4o=w1200';
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = `https://firestore.googleapis.com/v1/${root}/courses/${id}`;
  const r = await fetch(`${url}?updateMask.fieldPaths=image_url&currentDocument.exists=true`, {method: 'PATCH', headers, body: JSON.stringify({fields: {image_url: {stringValue: image}}})});
  assert(r.ok, `HTTP ${r.status} ${await r.text()}`);
  const doc = await (await fetch(url, {headers})).json();
  assert.equal(doc.fields.image_url.stringValue, image);
  console.log('Portada actualizada:', doc.fields.title.stringValue);
})().catch(e => {console.error(e.message); process.exitCode = 1;});

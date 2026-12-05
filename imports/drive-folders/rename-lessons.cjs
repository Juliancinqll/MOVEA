// Gives the single lesson of two Drive courses the same title as its course.
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const titles = {
  'drive_1xBYtgfl3FBJGBIkPc8yVLkKqGRYOe-jn': 'DIE FOR YOU - Mirror Dance practice',
  'drive_1Y9XyL98YSDeA0RSV7AEqzVUS0AO6nDb9': 'This That de Stray Kids - paso a paso',
};
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = p => `https://firestore.googleapis.com/v1/${root}/${p}`;
  for (const [courseId, title] of Object.entries(titles)) {
    const course = await (await fetch(url(`courses/${courseId}`), {headers})).json();
    assert.equal(course.fields.title.stringValue, title, 'course title differs');
    const lesson = `lessons/${courseId}_lesson`;
    const r = await fetch(`${url(lesson)}?updateMask.fieldPaths=title&currentDocument.exists=true`, {method: 'PATCH', headers, body: JSON.stringify({fields: {title: {stringValue: title}}})});
    assert(r.ok, `${lesson}: HTTP ${r.status} ${await r.text()}`);
    const doc = await (await fetch(url(lesson), {headers})).json();
    assert.equal(doc.fields.title.stringValue, title);
    console.log(lesson, '->', title);
  }
})().catch(e => {console.error(e.message); process.exitCode = 1;});

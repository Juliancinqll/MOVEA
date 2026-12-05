// Creates the "Ponte fit bailando" package (only if missing).
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const id = 'drive_pack_ponte_fit_bailando';
const courses = ['drive_13cM0WWW1OogUdH-G5kFUaw2Cw9Zldgsm', 'drive_1eFINNiZVRL-SVZgQ7-pn5Q7QUU54nGr-'];
const data = {
  title: 'Ponte fit bailando',
  description: 'Dos clases para ponerte fit bailando en casa: salsa y merengue, y 30 minutos de merengueton al estilo Zumba. Suda, diviertete y muevete a tu ritmo.'.replace('diviertete', 'diviértete').replace('merengueton', 'merengueton'),
  price_cents: 3000,
  image_url: 'https://lh3.googleusercontent.com/d/13cM0WWW1OogUdH-G5kFUaw2Cw9Zldgsm=w1200',
};
data.description = 'Dos clases para ponerte fit bailando en casa: salsa y merengue, y 30 minutos de merenguetón al estilo Zumba. Suda, diviértete y muévete a tu ritmo.';
(async () => {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = p => `https://firestore.googleapis.com/v1/${root}/${p}`;
  const get = async p => { const r = await fetch(url(p), {headers}); return r.status === 404 ? null : r.json(); };
  let total = 0;
  for (const c of courses) { const d = await get(`courses/${c}`); assert(d, c); total += Number(d.fields.price_cents.integerValue); }
  assert(!(await get(`packages/${id}`)), 'package already exists');
  const res = await fetch(`https://firestore.googleapis.com/v1/${root}:commit`, {method: 'POST', headers, body: JSON.stringify({writes: [{
    update: {name: `${root}/packages/${id}`, fields: {
      title: {stringValue: data.title}, description: {stringValue: data.description},
      price_cents: {integerValue: String(data.price_cents)}, image_url: {stringValue: data.image_url},
      course_ids: {arrayValue: {values: courses.map(c => ({stringValue: c}))}}}},
    currentDocument: {exists: false}}]})});
  assert(res.ok, `HTTP ${res.status} ${await res.text()}`);
  const saved = await get(`packages/${id}`);
  assert.deepEqual(saved.fields.course_ids.arrayValue.values.map(v => v.stringValue), courses);
  console.log(`Paquete "${data.title}" creado: S/ ${data.price_cents / 100} (por separado S/ ${total / 100})`);
})().catch(e => {console.error(e.message); process.exitCode = 1;});

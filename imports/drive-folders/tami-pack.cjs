// Assigns Tami Tutoriales as instructor of her four courses and creates a package with them.
// Dry run by default; --apply writes to Firestore (the package is only created if missing).
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const tami = 'drive_tami_tutoriales';
const courses = [
  'drive_1zXSATPMr3wkDxqYkmUtSWmOlHVZXKiRp', // BAD de ATEEZ
  'drive_1F973IsNzZaMFeRG2ZwuRbUTJihOeQch0', // GABRIELA de KATSEYE
  'drive_1Y9XyL98YSDeA0RSV7AEqzVUS0AO6nDb9', // This That de Stray Kids
  'drive_15tiX2NNcGXPjYc0C0NEOctY9ESw4_6kE', // ROCKSTAR de Lisa
];
const pack = {
  id: 'drive_pack_tami_tutoriales',
  data: {
    title: 'Pack Tami Tutoriales',
    description: 'Cuatro coreografías paso a paso con Tami Tutoriales: BAD de ATEEZ, GABRIELA de KATSEYE, This That de Stray Kids y ROCKSTAR de Lisa. Aprende cada una con calma y practica a tu ritmo.',
    price_cents: 6000,
    image_url: 'https://lh3.googleusercontent.com/d/1zXSATPMr3wkDxqYkmUtSWmOlHVZXKiRp=w1200',
  },
};
(async () => {
  const apply = process.argv.includes('--apply');
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const token = await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  const headers = {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'};
  const url = p => `https://firestore.googleapis.com/v1/${root}/${p}`;
  const get = async p => { const r = await fetch(url(p), {headers}); return r.status === 404 ? null : r.json(); };
  assert(await get(`instructors/${tami}`), 'Tami instructor missing');
  let total = 0;
  for (const id of courses) {
    const c = await get(`courses/${id}`);
    assert(c, `Missing course ${id}`);
    total += Number(c.fields.price_cents.integerValue);
    console.log(c.fields.title.stringValue, '| instructor actual:', c.fields.instructor_id?.stringValue ?? 'ninguno');
  }
  console.log(`Suma de cursos: S/ ${total / 100}; precio del paquete: S/ ${pack.data.price_cents / 100}`);
  const exists = await get(`packages/${pack.id}`);
  if (!apply) return console.log(exists ? 'El paquete ya existe' : 'El paquete se crearía');
  const writes = courses.map(id => ({update: {name: `${root}/courses/${id}`, fields: {instructor_id: {stringValue: tami}}}, updateMask: {fieldPaths: ['instructor_id']}, currentDocument: {exists: true}}));
  if (!exists) writes.push({update: {name: `${root}/packages/${pack.id}`, fields: {
    title: {stringValue: pack.data.title}, description: {stringValue: pack.data.description},
    price_cents: {integerValue: String(pack.data.price_cents)}, image_url: {stringValue: pack.data.image_url},
    course_ids: {arrayValue: {values: courses.map(id => ({stringValue: id}))}}}}, currentDocument: {exists: false}});
  const res = await fetch(`https://firestore.googleapis.com/v1/${root}:commit`, {method: 'POST', headers, body: JSON.stringify({writes})});
  assert(res.ok, `HTTP ${res.status} ${await res.text()}`);
  for (const id of courses) assert.equal((await get(`courses/${id}`)).fields.instructor_id.stringValue, tami);
  const saved = await get(`packages/${pack.id}`);
  assert.deepEqual(saved.fields.course_ids.arrayValue.values.map(v => v.stringValue), courses);
  assert.equal(saved.fields.title.stringValue, pack.data.title);
  console.log('Aplicado y verificado.');
})().catch(e => {console.error(e.message); process.exitCode = 1;});

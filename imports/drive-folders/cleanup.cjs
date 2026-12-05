// Edits requested after the first import: removes a duplicate lesson and the test lesson,
// completes the metadata of the Drive courses and sets the cover of "Curso de baile".
// Dry run by default; --apply writes to Firestore.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const base = `https://firestore.googleapis.com/v1/${root}`.replace('https://firestore.googleapis.com/v1/projects', 'https://firestore.googleapis.com/v1/projects');
const url = p => `https://firestore.googleapis.com/v1/${root}/${p}`;
const encode = v => v === null ? {nullValue: null} : typeof v === 'boolean' ? {booleanValue: v} :
  typeof v === 'number' ? {integerValue: String(v)} : {stringValue: v};
const app = path.resolve(__dirname, '../../flutter_app');

const baile1 = '1s4T7Y4r4CufjXsRBwmR';
const duplicate = 'drive_1VAyR9GrGyiUl_6LcHecPSkYWeC7Zn-VE_lesson'; // "APRENDE A BAILAR.mp4" = same class as principiantes (2)
const testLesson = 'TKax3PL94Ior6qweQZJm'; // "Prueba de video"
const coverId = '1zNbHCiFFwaw4PKlcOVdnE7TONjd0nFKI';
const cover = `https://lh3.googleusercontent.com/d/${coverId}=w1200`;

const deletes = [`lessons/${duplicate}`, `lesson_videos/${duplicate}`, `lessons/${testLesson}`, `lesson_videos/${testLesson}`];
const patches = [
  {path: 'instructors/drive_juanfe', create: true, data: {name: 'JuanFe', bio: null, avatar_url: null}},
  {path: `courses/${baile1}`, data: {
    title: 'Curso de baile', style: 'Baile', level: 'Para empezar', instructor_id: 'drive_juanfe',
    description: 'Aprende a bailar desde cero con JuanFe: calienta el cuerpo, descubre los pasos básicos con clases para principiantes y practica una clase de hip hop. Para avanzar a tu ritmo, desde casa.',
    duration_text: '1 h 2 min', image_url: cover, is_published: true}},
  // Lessons of "Curso de baile" in module "Clases": renumbered after removing the duplicate.
  {path: 'lessons/drive_1zNbHCiFFwaw4PKlcOVdnE7TONjd0nFKI_lesson', data: {sort_order: 0}},
  {path: 'lessons/drive_1MdUDnG3lMPlfKVhak3jDefqPs8_fLvDf_lesson', data: {sort_order: 1}},
  {path: 'lessons/drive_13jAsPBEuIcRJ-K4_3FcjjK9iamOSUV08_lesson', data: {sort_order: 2}},
  {path: 'lessons/drive_1Nu3vDlGsOfl7DV2CMtxk3R6n1cU-_9gB_lesson', data: {sort_order: 3}},
  // The module "Clases" was created with the first file's id.
  {path: 'courses/drive_1xBYtgfl3FBJGBIkPc8yVLkKqGRYOe-jn', data: {
    title: 'Curso de baile 2', style: 'Coreografía', level: 'Avanzado', duration_text: '2 min 21 s',
    description: 'Pop-up class de coreografía sobre "Die For You" de The Weeknd, nivel 4. Una clase corta e intensa para llevar tu baile al siguiente nivel.'}},
  {path: 'courses/drive_1Y9XyL98YSDeA0RSV7AEqzVUS0AO6nDb9', data: {
    title: 'Curso de baile 4', style: 'Coreografía', level: 'Todos los niveles', duration_text: '13 min 28 s',
    description: 'Tutorial paso a paso de la coreografía "This That" de Stray Kids. Aprende cada movimiento con calma y practícalo a tu ritmo.'}},
];

async function main() {
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const account = auth.getGlobalDefaultAccount();
  assert(account, 'Sign in to Firebase CLI first');
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  async function request(u, method = 'GET', body) {
    const res = await fetch(u, {method, headers: {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'},
      ...(body ? {body: JSON.stringify(body)} : {}), signal: AbortSignal.timeout(45000)});
    if (res.status === 404 && method === 'GET') return null;
    if (!res.ok) throw Error(`Firestore ${method}: HTTP ${res.status} ${await res.text()}`);
    return res.json();
  }
  for (const p of deletes) console.log('borrar', p, (await request(url(p))) ? '(existe)' : '(ya no existe)');
  for (const p of patches) console.log('actualizar', p.path, JSON.stringify(Object.keys(p.data)));
  // Sanity: the lessons being renumbered really belong to the course.
  for (const p of patches.filter(x => x.path.startsWith('lessons/'))) {
    const doc = await request(url(p.path));
    assert(doc && doc.fields.course_id.stringValue === baile1, p.path);
  }
  if (!process.argv.includes('--apply')) return;
  const writes = [
    ...deletes.map(p => ({delete: `${root}/${p}`})),
    ...patches.map(p => ({
      update: {name: `${root}/${p.path}`, fields: Object.fromEntries(Object.entries(p.data).map(([k, v]) => [k, encode(v)]))},
      updateMask: {fieldPaths: Object.keys(p.data)},
      ...(p.create ? {currentDocument: {exists: false}} : {})})),
  ];
  const existing = await request(url('instructors/drive_juanfe'));
  if (existing) writes.forEach(w => { if (w.update?.name.endsWith('instructors/drive_juanfe')) delete w.currentDocument; });
  const receipt = await request(`https://firestore.googleapis.com/v1/${root}:commit`, 'POST', {writes});
  fs.writeFileSync(path.join(__dirname, 'cleanup-receipt.json'), JSON.stringify({commitTime: receipt.commitTime, deleted: deletes, updated: patches.map(p => p.path)}, null, 2) + '\n');
  for (const p of deletes) assert.equal(await request(url(p)), null, p);
  for (const p of patches) {
    const doc = await request(url(p.path));
    for (const [k, v] of Object.entries(p.data)) assert.deepEqual(Object.values(doc.fields[k])[0], v === null ? null : typeof v === 'number' ? String(v) : v, `${p.path}.${k}`);
  }
  console.log('Aplicado y verificado.');
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

// Prepares the catalog by default. --apply creates only missing courses and staff.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = 'projects/movea-server/databases/(default)/documents';
const base = `https://firestore.googleapis.com/v1/${root}`;
const read = name => JSON.parse(fs.readFileSync(path.join(__dirname, name), 'utf8'));
const save = (name, value) => fs.writeFileSync(path.join(__dirname, name), JSON.stringify(value, null, 2) + '\n');
const encode = value => value === null ? {nullValue: null} : typeof value === 'boolean' ? {booleanValue: value} :
  typeof value === 'number' ? {integerValue: String(value)} : {stringValue: value};
const fields = data => Object.fromEntries(Object.entries(data).map(([k, v]) => [k, encode(v)]));
const decode = data => Object.fromEntries(Object.entries(data).map(([k, v]) =>
  [k, 'integerValue' in v ? Number(v.integerValue) : 'nullValue' in v ? null : 'booleanValue' in v ? v.booleanValue : v.stringValue]));

async function main() {
  const media = read('media.json');
  const before = read('before.json');
  const instructors = [
    {id: 'drive_natalia_vanq', data: {name: 'Natalia Vanq', bio: null, avatar_url: null}},
    {id: 'drive_tami_tutoriales', data: {name: 'Tami Tutoriales', bio: null, avatar_url: null}},
  ];
  const descriptions = [
    {title: 'Ponte fit bailando salsa y merengue', style: 'Salsa y merengue', instructor: 0,
      description: 'Clase de baile de salsa y merengue con Natalia Vanq para practicar en casa.'},
    {title: 'BAD de ATEEZ - Paso a paso', style: 'Coreografía', instructor: 1,
      description: 'Tutorial paso a paso de BAD de ATEEZ, por Tami Tutoriales.'},
    {title: 'GABRIELA de KATSEYE - Paso a paso', style: 'Coreografía', instructor: 1,
      description: 'Tutorial paso a paso en español de GABRIELA de KATSEYE, por Tami Tutoriales.'},
  ];
  assert.equal(media.length, 3);
  const lastOrder = Math.max(0, ...(before.courses.documents || []).map(d => Number(d.fields.sort_order?.integerValue || 0)));
  const courses = media.map((file, i) => {
    const details = descriptions[i], id = `drive_${file.id}`, module = `${id}_module`, lesson = `${id}_lesson`;
    assert(file.duration_seconds > 0 && file.video_url.includes(file.id));
    assert(fs.existsSync(path.resolve(__dirname, '../../flutter_app', file.asset)));
    return {id, source_id: file.id, records: [
      {path: `courses/${id}`, data: {
        title: details.title, description: details.description, style: details.style, level: 'Todos los niveles',
        price_cents: 2000, image_url: file.image_url, sample_video_url: null,
        instructor_id: instructors[details.instructor].id,
        duration_text: `${Math.floor(file.duration_seconds / 60)} min ${file.duration_seconds % 60} s`,
        is_featured: false, is_published: true, sort_order: lastOrder + i + 1,
      }},
      {path: `modules/${module}`, data: {course_id: id, title: 'Clase completa', sort_order: 0}},
      {path: `lessons/${lesson}`, data: {course_id: id, module_id: module, title: details.title,
        duration_seconds: file.duration_seconds, is_free_sample: false, sort_order: 0}},
      {path: `lesson_videos/${lesson}`, data: {course_id: id, video_url: file.video_url}},
    ]};
  });
  save('courses.json', {instructors, courses});
  console.log(JSON.stringify(courses.map(c => ({title: c.records[0].data.title, soles: 20, duration: c.records[0].data.duration_text})), null, 2));
  if (!process.argv.includes('--apply')) return;
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const account = auth.getGlobalDefaultAccount();
  assert(account, 'Sign in to Firebase CLI first');
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  async function request(url, method = 'GET', body) {
    const res = await fetch(url, {method, headers: {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'},
      ...(body ? {body: JSON.stringify(body)} : {}), signal: AbortSignal.timeout(45000)});
    if (res.status === 404 && method === 'GET') return null;
    if (!res.ok) throw Error(`Firestore ${method}: HTTP ${res.status}`);
    return res.json();
  }
  const planned = [];
  for (const instructor of instructors) {
    const document = `instructors/${instructor.id}`;
    if (!(await request(`${base}/${document}`))) planned.push({path: document, data: instructor.data});
  }
  for (const course of courses) {
    if (await request(`${base}/courses/${course.id}`)) continue;
    planned.push(...course.records);
  }
  if (planned.length) {
    const writes = planned.map(r => ({update: {name: `${root}/${r.path}`, fields: fields(r.data)}, currentDocument: {exists: false}}));
    const receipt = await request(`${base}:commit`, 'POST', {writes});
    save('receipt.json', {project: 'movea-server', commitTime: receipt.commitTime, created: planned.map(r => r.path)});
  }
  for (const record of planned) {
    const actual = await request(`${base}/${record.path}`);
    assert.deepEqual(decode(actual.fields), record.data, record.path);
  }
  // Public metadata is readable, while full lesson links require access.
  for (const course of courses) {
    const publicCourse = await fetch(`${base}/courses/${course.id}`);
    assert.equal(publicCourse.status, 200);
    await publicCourse.body.cancel();
    const privateLesson = await fetch(`${base}/${course.records[3].path}`);
    assert.equal(privateLesson.status, 403);
    await privateLesson.body.cancel();
  }
  save('verification.json', {verifiedNewDocuments: planned.length, publishedCourses: courses.length, fullVideoLinksRequireAccess: true});
  console.log(`Verified ${planned.length} new documents; 3 published courses with access-controlled lesson links.`);
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

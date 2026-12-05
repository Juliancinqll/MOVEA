// Dry run by default. --apply creates only documents that do not exist yet (never overwrites or deletes).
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
  const media = read(process.env.MEDIA || 'media.json');
  // Existing documents (read with the Firebase CLI login) decide sort orders and what is missing.
  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const account = auth.getGlobalDefaultAccount();
  assert(account, 'Sign in to Firebase CLI first');
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  async function request(url, method = 'GET', body) {
    const res = await fetch(url, {method, headers: {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'},
      ...(body ? {body: JSON.stringify(body)} : {}), signal: AbortSignal.timeout(45000)});
    if (res.status === 404 && method === 'GET') return null;
    if (!res.ok) throw Error(`Firestore ${method}: HTTP ${res.status} ${await res.text()}`);
    return res.json();
  }
  const list = async name => (await request(`${base}/${name}?pageSize=300`)).documents || [];
  const courseDocs = await list('courses');
  let order = Math.max(0, ...courseDocs.map(d => Number(d.fields.sort_order?.integerValue || 0)));
  const moduleDocs = await list('modules');
  const planned = [];
  const summary = [];
  for (const course of media.courses) {
    const total = course.files.reduce((s, f) => s + f.duration_seconds, 0);
    let courseId = course.existing_id, moduleId, moduleOrder = 0;
    if (courseId) {
      assert(courseDocs.some(d => d.name.endsWith(`/courses/${courseId}`)), `Missing course ${courseId}`);
      moduleOrder = 1 + Math.max(-1, ...moduleDocs.filter(d => d.fields.course_id?.stringValue === courseId)
        .map(d => Number(d.fields.sort_order?.integerValue || 0)));
    } else {
      courseId = `drive_${course.files[0].id}`;
      order += 1;
      planned.push({path: `courses/${courseId}`, data: {
        title: course.title, description: course.description || `${course.title}: clases de baile para practicar en casa, a tu ritmo.`,
        style: course.style || 'Baile', level: course.level || 'Todos los niveles', price_cents: 2000, image_url: course.files[0].image_url,
        sample_video_url: null, instructor_id: course.instructor_id ?? null,
        duration_text: `${Math.round(total / 60)} min`, is_featured: false, is_published: true, sort_order: order}});
    }
    moduleId = `drive_${course.files[0].id}_module`;
    planned.push({path: `modules/${moduleId}`, data: {course_id: courseId, title: 'Clases', sort_order: moduleOrder}});
    course.files.forEach((file, i) => {
      const lesson = `drive_${file.id}_lesson`;
      assert(file.duration_seconds > 0 && file.video_url.includes(file.id));
      planned.push({path: `lessons/${lesson}`, data: {course_id: courseId, module_id: moduleId, title: file.title,
        duration_seconds: file.duration_seconds, is_free_sample: false, sort_order: i}});
      planned.push({path: `lesson_videos/${lesson}`, data: {course_id: courseId, video_url: file.video_url}});
    });
    summary.push(`${course.title} (${courseId}): ${course.files.length} clase(s), ${Math.round(total / 60)} min`);
  }
  // Skip documents that already exist, so re-running is safe.
  const todo = [];
  for (const record of planned) if (!(await request(`${base}/${record.path}`))) todo.push(record);
  console.log(summary.join('\n'));
  console.log(`${todo.length} documentos nuevos de ${planned.length} planificados`);
  if (!process.argv.includes('--apply')) return;
  if (todo.length) {
    const writes = todo.map(r => ({update: {name: `${root}/${r.path}`, fields: fields(r.data)}, currentDocument: {exists: false}}));
    const receipt = await request(`${base}:commit`, 'POST', {writes});
    save(process.env.RECEIPT || 'receipt.json', {project: 'movea-server', commitTime: receipt.commitTime, created: todo.map(r => r.path)});
  }
  for (const record of todo) {
    const actual = await request(`${base}/${record.path}`);
    assert.deepEqual(decode(actual.fields), record.data, record.path);
  }
  save('verification.json', {verifiedNewDocuments: todo.length});
  console.log(`Verificados ${todo.length} documentos nuevos.`);
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

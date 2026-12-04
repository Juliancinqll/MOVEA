import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, Timestamp, writeBatch } from 'firebase/firestore';

let env;
let visitor, alice, bob, admin;
const profile = role => ({email: `${role}@example.com`, display_name: role, role, created_at: Timestamp.now()});
const course = published => ({title: 'Ballet', description: '', style: 'Ballet', level: 'Inicial', price_cents: 1900,
  image_url: null, sample_video_url: null, instructor_id: null, duration_text: null, is_featured: false, is_published: published, sort_order: 0});
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-movea', firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') } });
  visitor = env.unauthenticatedContext().firestore();
  alice = env.authenticatedContext('alice', {email: 'student@example.com'}).firestore();
  bob = env.authenticatedContext('bob', {email: 'student@example.com'}).firestore();
  admin = env.authenticatedContext('admin', {email: 'admin@example.com'}).firestore();
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    await Promise.all([
      setDoc(doc(db, 'users/alice'), profile('student')),
      setDoc(doc(db, 'users/bob'), profile('student')),
      setDoc(doc(db, 'users/admin'), profile('admin')),
      setDoc(doc(db, 'courses/public'), course(true)),
      setDoc(doc(db, 'courses/draft'), course(false)),
      setDoc(doc(db, 'modules/module'), {course_id: 'public', title: 'Módulo', sort_order: 0}),
      setDoc(doc(db, 'lessons/paid'), {course_id: 'public', module_id: 'module', title: 'Clase', duration_seconds: 100, is_free_sample: false, sort_order: 0}),
      setDoc(doc(db, 'lessons/free'), {course_id: 'public', module_id: 'module', title: 'Muestra', duration_seconds: 100, is_free_sample: true, sort_order: 1}),
      setDoc(doc(db, 'lesson_videos/paid'), {course_id: 'public', video_url: 'https://youtu.be/abcdefghijk'}),
      setDoc(doc(db, 'lesson_videos/free'), {course_id: 'public', video_url: 'https://youtu.be/abcdefghijk'}),
    ]);
  });
});
after(async () => { await env?.cleanup(); });

test('public catalog query works, unfiltered query and drafts fail', async () => {
  await assertSucceeds(getDocs(query(collection(visitor, 'courses'), where('is_published', '==', true))));
  await assertFails(getDocs(collection(visitor, 'courses')));
  await assertFails(getDoc(doc(visitor, 'courses/draft')));
  await assertSucceeds(getDocs(collection(admin, 'courses')));
});
test('public syllabus query works without disclosing paid video documents', async () => {
  await assertSucceeds(getDocs(query(collection(visitor, 'lessons'), where('course_id', '==', 'public'))));
  await assertSucceeds(getDocs(query(collection(visitor, 'modules'), where('course_id', '==', 'public'))));
  await assertFails(getDoc(doc(visitor, 'lesson_videos/paid')));
  await assertSucceeds(getDoc(doc(visitor, 'lesson_videos/free')));
  await assertFails(getDocs(collection(alice, 'lesson_videos')));
});
test('registration creates only an own student profile', async () => {
  const newcomer = env.authenticatedContext('new', {email: 'student@example.com'}).firestore();
  await assertFails(setDoc(doc(newcomer, 'users/new'), {...profile('admin'), created_at: serverTimestamp()}));
  await assertFails(setDoc(doc(newcomer, 'users/someone-else'), {...profile('student'), created_at: serverTimestamp()}));
  await assertSucceeds(setDoc(doc(newcomer, 'users/new'), {...profile('student'), created_at: serverTimestamp()}));
});
test('profile edits cannot elevate role or insert unexpected fields', async () => {
  await assertSucceeds(updateDoc(doc(alice, 'users/alice'), {display_name: 'Ana'}));
  await assertFails(updateDoc(doc(alice, 'users/alice'), {role: 'admin'}));
  await assertFails(updateDoc(doc(alice, 'users/alice'), {admin: true}));
  await assertFails(updateDoc(doc(alice, 'users/alice'), {email: 'someone-else@example.com'}));
  await assertFails(updateDoc(doc(admin, 'users/alice'), {role: 'admin'}));
});
test('private profiles cannot be listed or read by other students', async () => {
  await assertFails(getDoc(doc(bob, 'users/alice')));
  await assertFails(getDocs(collection(alice, 'users')));
  await assertSucceeds(getDocs(collection(admin, 'users')));
});
test('only admins can modify catalog and prices', async () => {
  await assertFails(updateDoc(doc(alice, 'courses/public'), {price_cents: 0}));
  await assertSucceeds(updateDoc(doc(admin, 'courses/public'), {title: 'Ballet nuevo'}));
  await assertFails(updateDoc(doc(admin, 'courses/public'), {price_cents: -10}));
  await assertFails(updateDoc(doc(admin, 'lessons/paid'), {video_url: 'secret'}));
});
test('requests never grant access and students cannot approve them', async () => {
  await assertSucceeds(setDoc(doc(alice, 'users/alice/requests/public'), {status: 'pending', updated_at: serverTimestamp()}));
  await assertFails(updateDoc(doc(alice, 'users/alice/requests/public'), {status: 'approved', updated_at: serverTimestamp()}));
  await assertFails(setDoc(doc(alice, 'users/bob/requests/public'), {status: 'pending', updated_at: serverTimestamp()}));
  await assertFails(getDoc(doc(alice, 'lesson_videos/paid')));
});
test('only administrators grant access; revocation immediately denies new video reads', async () => {
  const grant = {active: true, updated_by: 'admin', updated_at: serverTimestamp()};
  await assertFails(setDoc(doc(alice, 'users/alice/enrollments/public'), grant));
  await assertSucceeds(setDoc(doc(admin, 'users/alice/enrollments/public'), grant));
  await assertSucceeds(getDoc(doc(alice, 'lesson_videos/paid')));
  await assertFails(getDoc(doc(bob, 'lesson_videos/paid')));
  await assertSucceeds(updateDoc(doc(admin, 'users/alice/enrollments/public'), {active: false, updated_at: serverTimestamp()}));
  await assertFails(getDoc(doc(alice, 'lesson_videos/paid')));
});
test('progress is private, validates values, and requires lesson access', async () => {
  const progress = {course_id: 'public', completed: true, position_seconds: 20, updated_at: serverTimestamp()};
  await assertFails(setDoc(doc(alice, 'users/alice/progress/paid'), progress));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/progress/free'), progress));
  await assertFails(getDoc(doc(bob, 'users/alice/progress/free')));
  await assertFails(setDoc(doc(alice, 'users/alice/progress/free'), {...progress, completed: 'yes'}));
  await assertFails(setDoc(doc(alice, 'users/alice/progress/free'), {...progress, position_seconds: -1}));
  await assertFails(setDoc(doc(alice, 'users/alice/progress/free'), {...progress, course_id: 'another'}));
});
test('administrator can atomically save lesson metadata and its separate video', async () => {
  const batch = writeBatch(admin);
  batch.set(doc(admin, 'lessons/new'), {course_id: 'public', module_id: 'module', title: 'Nueva', duration_seconds: 0, is_free_sample: false, sort_order: 0});
  batch.set(doc(admin, 'lesson_videos/new'), {course_id: 'public', video_url: 'https://youtu.be/abcdefghijk'});
  await assertSucceeds(batch.commit());
  await assertFails(getDoc(doc(alice, 'lesson_videos/new')));
});
test('simulated purchase: students enroll themselves only in published courses, once', async () => {
  const enrollment = () => ({active: true, updated_at: serverTimestamp(), updated_by: 'alice'});
  await assertSucceeds(setDoc(doc(alice, 'users/alice/enrollments/public'), enrollment()));
  // Una vez creada, la alumna no puede editarla ni quitarla.
  await assertFails(updateDoc(doc(alice, 'users/alice/enrollments/public'), {active: false, updated_at: serverTimestamp(), updated_by: 'alice'}));
  await assertFails(deleteDoc(doc(alice, 'users/alice/enrollments/public')));
  await assertFails(setDoc(doc(alice, 'users/bob/enrollments/public'), {...enrollment(), updated_by: 'alice'}));
  await assertFails(setDoc(doc(alice, 'users/alice/enrollments/draft'), enrollment()));
  await assertFails(setDoc(doc(alice, 'users/alice/enrollments/public2'), {...enrollment(), active: false}));
});
test('simulated purchase: students record only their own completed purchases', async () => {
  const purchase = () => ({total_cents: 1900, status: 'completed', created_at: serverTimestamp(), items: [{item_type: 'course', course_id: 'public', price_cents: 1900}]});
  await assertSucceeds(setDoc(doc(alice, 'users/alice/purchases/p1'), purchase()));
  await assertFails(updateDoc(doc(alice, 'users/alice/purchases/p1'), {total_cents: 1}));
  await assertFails(deleteDoc(doc(alice, 'users/alice/purchases/p1')));
  await assertFails(setDoc(doc(alice, 'users/bob/purchases/p2'), purchase()));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/p3'), {...purchase(), status: 'refunded'}));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/p4'), {...purchase(), items: []}));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/p5'), {...purchase(), total_cents: -1}));
});
test('unknown collections remain denied', async () => {
  await assertFails(setDoc(doc(alice, 'roles/alice'), {role: 'admin'}));
  await assertFails(getDocs(collection(visitor, 'internal')));
});

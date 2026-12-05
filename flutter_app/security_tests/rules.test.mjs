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

const inDays = d => Timestamp.fromMillis(Date.now() + d * 86400000);
const sub = (paid, first, days = 30, plan = 'monthly') => ({status: 'active', plan, paid_cents: paid, first_month_discount: first,
  current_period_end: inDays(days), updated_at: serverTimestamp()});
test('subscription: discounted first month only once, renewal at full price', async () => {
  const ref = doc(alice, 'users/alice/subscription/current');
  await assertFails(setDoc(ref, sub(1, true)));                 // precio inventado
  await assertFails(setDoc(ref, sub(2990, false)));             // primera vez sin descuento no es creación válida
  await assertFails(setDoc(ref, sub(1495, true, 400)));         // periodo demasiado largo
  await assertFails(setDoc(doc(alice, 'users/bob/subscription/current'), sub(1495, true)));
  await assertSucceeds(setDoc(ref, sub(1495, true)));
  await assertFails(setDoc(ref, sub(1495, true)));              // el descuento no se repite
  await assertSucceeds(setDoc(ref, sub(2990, false)));          // renovar a precio completo
  await assertFails(deleteDoc(ref));                            // no se puede borrar para repetir el descuento
});
test('subscription: Movea Plus has its own price and never carries the first-month discount', async () => {
  const ref = doc(alice, 'users/alice/subscription/current');
  await assertFails(setDoc(ref, sub(5990, true, 30, 'plus')));  // Plus no lleva descuento
  await assertFails(setDoc(ref, sub(2990, false, 30, 'plus'))); // precio del plan mensual no vale para Plus
  await assertFails(setDoc(ref, sub(5990, false, 30, 'vip')));  // plan inventado
  await assertSucceeds(setDoc(ref, sub(5990, false, 30, 'plus')));
  await assertSucceeds(setDoc(ref, sub(5990, false, 30, 'plus'))); // renovar Plus
  await assertFails(setDoc(ref, sub(1495, true)));              // y el descuento del mes ya no se puede crear
});
test('subscription: cancel only flips status; other users cannot read it', async () => {
  const ref = doc(alice, 'users/alice/subscription/current');
  await assertSucceeds(setDoc(ref, sub(1495, true)));
  await assertFails(updateDoc(ref, {status: 'canceled', current_period_end: inDays(300), updated_at: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref, {status: 'canceled', updated_at: serverTimestamp()}));
  await assertFails(getDoc(doc(bob, 'users/alice/subscription/current')));
  await assertSucceeds(getDoc(doc(admin, 'users/alice/subscription/current')));
});
test('subscription: grants paid lesson videos while valid, not otherwise', async () => {
  await assertFails(getDoc(doc(alice, 'lesson_videos/paid')));
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'users/alice/subscription/current'),
      {status: 'active', plan: 'monthly', paid_cents: 1495, first_month_discount: true, current_period_end: inDays(10), updated_at: Timestamp.now()});
  });
  await assertSucceeds(getDoc(doc(alice, 'lesson_videos/paid')));
  await assertFails(getDoc(doc(bob, 'lesson_videos/paid')));
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'users/alice/subscription/current'),
      {status: 'active', plan: 'monthly', paid_cents: 1495, first_month_discount: true, current_period_end: inDays(-1), updated_at: Timestamp.now()});
  });
  await assertFails(getDoc(doc(alice, 'lesson_videos/paid')));
});

const card = n => ({[`card${n}_enabled`]: true, [`card${n}_title`]: 'TITULO', [`card${n}_text`]: 'texto', [`card${n}_action`]: 'Ir',
  [`card${n}_link`]: '/catalog', [`card${n}_bg`]: '#FF4F8B', [`card${n}_brand`]: '#3D1126',
  [`card${n}_title_color`]: '#3D1126', [`card${n}_text_color`]: '#FFFFFF'});
const promo = (over = {}) => ({monthly_price_cents: 6000, plus_price_cents: 9000, first_month_percent_off: 25, first_month_cents: 4500, first_free_enabled: true,
  ...card(1), ...card(2), updated_at: serverTimestamp(), updated_by: 'admin', ...over});
test('promo settings: public read, admin-only valid writes', async () => {
  await assertSucceeds(setDoc(doc(admin, 'settings/promotions'), promo()));
  await assertSucceeds(getDoc(doc(visitor, 'settings/promotions')));
  await assertFails(setDoc(doc(alice, 'settings/promotions'), promo({updated_by: 'alice'})));
  await assertFails(setDoc(doc(visitor, 'settings/promotions'), promo()));
  await assertFails(setDoc(doc(admin, 'settings/other'), promo()));
  await assertFails(deleteDoc(doc(admin, 'settings/promotions')));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({card1_bg: 'rojo'})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({card2_link: 'https://evil.example'})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({first_month_percent_off: 101})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({monthly_price_cents: 5})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({plus_price_cents: 5})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({first_month_cents: 1})));       // no coincide con el %
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({card1_title: ''})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({extra: 'x'})));
  await assertFails(setDoc(doc(admin, 'settings/promotions'), promo({updated_by: 'alice'})));
});
test('subscription prices follow the configured promo settings', async () => {
  await assertSucceeds(setDoc(doc(admin, 'settings/promotions'), promo()));
  const ref = doc(alice, 'users/alice/subscription/current');
  await assertFails(setDoc(ref, sub(1495, true)));              // precio por defecto ya no vale
  await assertSucceeds(setDoc(ref, sub(4500, true)));           // primer mes configurado
  await assertFails(setDoc(ref, sub(2990, false)));             // renovación al precio viejo
  await assertSucceeds(setDoc(ref, sub(6000, false)));          // renovación al precio configurado
  await assertFails(setDoc(ref, sub(5990, false, 30, 'plus')));  // Plus al precio por defecto ya no vale
  await assertSucceeds(setDoc(ref, sub(9000, false, 30, 'plus'))); // Plus al precio configurado
});

const product = published => ({name: 'Camiseta', description: 'x', category: 'ropa', price_cents: 5990,
  images: ['https://example.com/a.jpg'], sizes: ['S', 'M'], is_published: published, sort_order: 1});
const shipping = {name: 'Ana', phone: '999111222', address: 'Av. Lima 1', city: 'Lima', notes: ''};
const order = (over = {}) => ({total_cents: 5990, status: 'completed', created_at: serverTimestamp(),
  items: [{item_type: 'product', product_id: 'shirt', name: 'Camiseta', variant: 'M', quantity: 1, price_cents: 5990}], shipping, ...over});
test('shop: public sees published products, only admin writes catalog and stock', async () => {
  await assertSucceeds(setDoc(doc(admin, 'products/shirt'), product(true)));
  await assertSucceeds(setDoc(doc(admin, 'products/draft'), product(false)));
  await assertSucceeds(setDoc(doc(admin, 'products/shirt/stock/M'), {qty: 5}));
  await assertSucceeds(getDocs(query(collection(visitor, 'products'), where('is_published', '==', true))));
  await assertFails(getDoc(doc(visitor, 'products/draft')));
  await assertSucceeds(getDoc(doc(visitor, 'products/shirt/stock/M')));
  await assertFails(setDoc(doc(alice, 'products/x'), product(true)));
  await assertFails(setDoc(doc(admin, 'products/bad'), {...product(true), category: 'comida'}));
  await assertFails(setDoc(doc(admin, 'products/bad'), {...product(true), price_cents: -1}));
  await assertFails(setDoc(doc(admin, 'products/bad'), {...product(true), extra: 1}));
  await assertFails(setDoc(doc(admin, 'products/shirt/stock/S'), {qty: -1}));
});
test('shop: buyers can only decrease stock, never raise it or go negative', async () => {
  await assertSucceeds(setDoc(doc(admin, 'products/shirt'), product(true)));
  await assertSucceeds(setDoc(doc(admin, 'products/shirt/stock/M'), {qty: 5}));
  const stock = doc(alice, 'products/shirt/stock/M');
  await assertFails(updateDoc(stock, {qty: 6}));                // subir
  await assertFails(updateDoc(stock, {qty: -1}));               // negativo
  await assertFails(updateDoc(stock, {qty: 5}));                // sin cambio
  await assertFails(updateDoc(doc(visitor, 'products/shirt/stock/M'), {qty: 4})); // sin sesión
  await assertSucceeds(updateDoc(stock, {qty: 4}));
  await assertFails(deleteDoc(stock));
});
test('shop: purchases may carry valid shipping data only', async () => {
  await assertSucceeds(setDoc(doc(alice, 'users/alice/purchases/o1'), order()));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/o2'), order({shipping: {...shipping, phone: '1'}})));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/o3'), order({shipping: {...shipping, extra: 'x'}})));
  await assertFails(setDoc(doc(alice, 'users/alice/purchases/o4'), order({shipping: 'Lima'})));
});

// Run without arguments to prepare the catalog; --apply creates missing products.
// Uses the existing Firebase CLI session. Never stores credentials in this folder.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const project = 'movea-server';
const root = `projects/${project}/databases/(default)/documents`;
const base = `https://firestore.googleapis.com/v1/${root}`;
const readJson = name => JSON.parse(fs.readFileSync(path.join(__dirname, name), 'utf8'));
const saveJson = (name, value) => fs.writeFileSync(path.join(__dirname, name), JSON.stringify(value, null, 2) + '\n');

function encode(value) {
  if (typeof value === 'string') return {stringValue: value};
  if (typeof value === 'boolean') return {booleanValue: value};
  if (Number.isSafeInteger(value)) return {integerValue: String(value)};
  if (Array.isArray(value)) return {arrayValue: {values: value.map(encode)}};
  throw new Error('Unsupported Firestore value');
}
const fields = object => Object.fromEntries(Object.entries(object).map(([k, v]) => [k, encode(v)]));
function decode(value) {
  if ('stringValue' in value) return value.stringValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('arrayValue' in value) return (value.arrayValue.values || []).map(decode);
  throw new Error('Unexpected Firestore value');
}
const decodeFields = object => Object.fromEntries(Object.entries(object).map(([k, v]) => [k, decode(v)]));

async function main() {
  const files = readJson('downloaded-files.json');
  const products = files.map((file, i) => {
    let filename = file.filename;
    // Price confirmed by the owner: "6o" means 60 soles.
    if (file.id === '1qyYhQphE8pBd4xYmnKbOGbnyELbmIBxS') filename = filename.replace('6o soles', '60 soles');
    const stem = filename.replace(/\.avif$/i, '');
    const matches = [...stem.matchAll(/\s+(\d+(?:[.,]\d{1,2})?)\s+soles\b/gi)];
    assert.equal(matches.length, 1, `Ambiguous price: ${filename}`);
    const match = matches[0];
    const name = (stem.slice(0, match.index).replace(/\s+a$/i, '') + ' ' + stem.slice(match.index + match[0].length)).trim().replace(/\s+/g, ' ');
    const price = Math.round(Number(match[1].replace(',', '.')) * 100);
    assert(name.length > 0 && name.length <= 120);
    assert(Number.isSafeInteger(price) && price > 0 && price <= 10000000);
    assert(fs.existsSync(path.join(__dirname, file.local_file)), `Missing image: ${name}`);
    return {
      id: `drive_${file.id}`,
      source_file: file.filename,
      source_id: file.id,
      data: {
        name,
        description: '',
        category: /^(Brazaletes|Correa|Gorro|Guantes)\b/i.test(name) ? 'accesorios' : 'ropa',
        price_cents: price,
        images: [file.image_url],
        sizes: [],
        is_published: true,
        sort_order: i,
      },
      stock: {'Única': 30},
    };
  });
  assert.equal(products.length, 44);
  assert.equal(new Set(products.map(p => p.id)).size, products.length);
  saveJson('products.json', products);
  console.log(JSON.stringify({project, count: products.length, unitsEach: 30, products: products.map(p => ({name: p.data.name, soles: p.data.price_cents / 100}))}, null, 2));
  if (!process.argv.includes('--apply')) return;

  const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
  const account = auth.getGlobalDefaultAccount();
  if (!account) throw new Error('Sign in with Firebase CLI first');
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  async function request(url, method = 'GET', body) {
    const res = await fetch(url, {
      method,
      headers: {Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json'},
      ...(body ? {body: JSON.stringify(body)} : {}),
      signal: AbortSignal.timeout(60000),
    });
    if (!res.ok) throw new Error(`Firestore ${method}: HTTP ${res.status}`);
    return res.json();
  }
  const existing = [];
  let pageToken;
  do {
    const page = await request(`${base}/products?pageSize=1000${pageToken ? '&pageToken=' + encodeURIComponent(pageToken) : ''}`);
    existing.push(...(page.documents || []));
    pageToken = page.nextPageToken;
  } while (pageToken);
  const writes = [];
  for (const p of products) {
    const prior = existing.find(d => d.name === `${root}/products/${p.id}` ||
      d.fields.images?.arrayValue?.values?.some(v => v.stringValue?.includes(p.source_id)));
    if (prior) continue;
    writes.push({update: {name: `${root}/products/${p.id}`, fields: fields(p.data)}, currentDocument: {exists: false}});
    writes.push({update: {name: `${root}/products/${p.id}/stock/Única`, fields: fields({qty: 30})}, currentDocument: {exists: false}});
  }
  if (writes.length) {
    const commit = await request(`${base}:commit`, 'POST', {writes});
    saveJson('import-receipt.json', {project, created: writes.length / 2, commitTime: commit.commitTime, ids: writes.filter((_, i) => i % 2 === 0).map(w => w.update.name)});
    console.log(`Created ${writes.length / 2} products.`);
  } else {
    console.log('No new products; existing data left unchanged.');
  }
  // Read back every created document and its stock, comparing with the prepared catalog.
  const created = new Set(writes.filter((_, i) => i % 2 === 0).map(w => w.update.name));
  for (const p of products.filter(p => created.has(`${root}/products/${p.id}`))) {
    const [doc, stock] = await Promise.all([
      request(`${base}/products/${p.id}`),
      request(`${base}/products/${p.id}/stock/${encodeURIComponent('Única')}`),
    ]);
    assert.deepEqual(decodeFields(doc.fields), p.data);
    assert.deepEqual(decodeFields(stock.fields), {qty: 30});
  }
  saveJson('verification.json', {project, verifiedCreatedProducts: created.size, stockPerProduct: 30, allFieldsMatch: true});
  console.log(`Verified ${created.size} products, including names, prices, images, visibility and stock.`);
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

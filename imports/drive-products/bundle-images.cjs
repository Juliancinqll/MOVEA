// Keep JPEG/PNG copies of imported product photos with the app, avoiding runtime
// dependence on Drive's image endpoint. Does not change the originals on Drive.
const fs = require('node:fs');
const path = require('node:path');
const app = path.resolve(__dirname, '../../flutter_app');
const directory = path.join(app, 'assets/images/products');
const files = JSON.parse(fs.readFileSync(path.join(__dirname, 'downloaded-files.json'), 'utf8'));

async function download(file) {
  for (const extension of ['jpg', 'png']) {
    if (fs.existsSync(path.join(directory, `${file.id}.${extension}`))) {
      file.asset = `assets/images/products/${file.id}.${extension}`;
      return;
    }
  }
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const response = await fetch(file.image_url, {signal: AbortSignal.timeout(45000)});
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const bytes = Buffer.from(await response.arrayBuffer());
      const type = response.headers.get('content-type');
      const jpeg = type?.startsWith('image/jpeg') && bytes[0] === 0xff && bytes[1] === 0xd8;
      const png = type?.startsWith('image/png') && bytes.subarray(0, 8).toString('hex') === '89504e470d0a1a0a';
      if ((!jpeg && !png) || bytes.length < 1000) throw new Error('Expected a complete JPEG or PNG image');
      const extension = jpeg ? 'jpg' : 'png';
      fs.writeFileSync(path.join(directory, `${file.id}.${extension}`), bytes);
      file.asset = `assets/images/products/${file.id}.${extension}`;
      console.log(`Saved ${file.filename}`);
      return;
    } catch (error) {
      if (attempt === 2) throw new Error(`${file.filename}: ${error.message}`);
    }
  }
}

async function main() {
  fs.mkdirSync(directory, {recursive: true});
  let next = 0;
  await Promise.all(Array.from({length: 4}, async () => {
    while (next < files.length) await download(files[next++]);
  }));
  // Match only the original imported URLs; admin replacements still load normally.
  const mapping = [
    '// Generated from the verified Drive import by imports/drive-products/bundle-images.cjs.',
    '// These photos are bundled so the imported catalog can render without Drive.',
    'const bundledProductImages = <String, String>{',
    ...files.map(file => `  '${file.image_url}': '${file.asset}',`),
    '};',
    '',
  ].join('\n');
  fs.writeFileSync(path.join(app, 'lib/data/bundled_product_images.dart'), mapping);
  console.log(`Bundled ${files.length} product images.`);
}
main().catch(error => {console.error(error.message); process.exitCode = 1;});

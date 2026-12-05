const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

async function getImage(url) {
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const response = await fetch(url, {signal: AbortSignal.timeout(60000)});
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const bytes = Buffer.from(await response.arrayBuffer());
      return {bytes, type: response.headers.get('content-type')};
    } catch (error) {
      if (attempt === 2) throw new Error(`${url}: ${error.message}`);
    }
  }
}

async function main() {
  const files = JSON.parse(fs.readFileSync(path.join(__dirname, 'source-files.json'), 'utf8'));
  let next = 0;
  await Promise.all(Array.from({length: 4}, async () => {
    while (next < files.length) {
      const file = files[next++];
      const target = path.join(__dirname, 'images', `${file.id}.avif`);
      if (!fs.existsSync(target) || fs.statSync(target).size !== file.bytes) {
        const {bytes} = await getImage(`https://drive.usercontent.google.com/download?id=${file.id}&export=download`);
        if (bytes.length !== file.bytes || bytes.toString('ascii', 4, 8) !== 'ftyp') {
          throw new Error(`${file.filename}: invalid image download`);
        }
        fs.writeFileSync(target, bytes);
      }
      file.sha256 = crypto.createHash('sha256').update(fs.readFileSync(target)).digest('hex');
      file.local_file = `images/${file.id}.avif`;
      file.image_url = `https://lh3.googleusercontent.com/d/${file.id}=w1200`;
      const preview = await getImage(file.image_url);
      if (!preview.type?.startsWith('image/')) {
        throw new Error(`${file.filename}: public preview is not an image`);
      }
      console.log(`Downloaded and verified: ${file.filename}`);
    }
  }));
  fs.writeFileSync(path.join(__dirname, 'downloaded-files.json'), JSON.stringify(files, null, 2) + '\n');
  console.log(`Verified ${files.length} original images and public image URLs.`);
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const app = path.resolve(__dirname, '../../flutter_app');
const source = JSON.parse(fs.readFileSync(path.join(__dirname, process.env.SOURCE || 'source-files.json'), 'utf8'));
const files = source.courses.flatMap(c => c.files);

async function request(url, headers = {}) {
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const r = await fetch(url, {headers, signal: AbortSignal.timeout(45000)});
      if (!r.ok || (headers.Range && r.status !== 206)) {
        await r.body.cancel();
        throw Error(`Unexpected HTTP ${r.status}`);
      }
      return {bytes: Buffer.from(await r.arrayBuffer()), type: r.headers.get('content-type')};
    } catch (e) { if (attempt === 2) throw e; }
  }
}

function boxes(b, start = 0, end = b.length) {
  const result = [];
  for (let p = start; p + 8 <= end;) {
    let size = b.readUInt32BE(p), header = 8;
    if (size === 1) { size = Number(b.readBigUInt64BE(p + 8)); header = 16; }
    if (size === 0) size = end - p;
    if (size < header || p + size > end) break;
    result.push({type: b.toString('ascii', p + 4, p + 8), p: p + header, end: p + size});
    p += size;
  }
  return result;
}
const child = (b, parent, type) => boxes(b, parent.p, parent.end).find(x => x.type === type);

async function duration(file) {
  const url = `https://drive.usercontent.google.com/download?id=${file.id}&export=download&confirm=t`;
  const range = async (start, end) => (await request(url, {Range: `bytes=${start}-${end}`})).bytes;
  let b = await range(0, 262143);
  let moov = boxes(b).find(x => x.type === 'moov');
  if (!moov) {
    // moov is not at the start: walk the top-level boxes with small ranges to find it.
    let pos = 0;
    while (pos < file.bytes) {
      const h = await range(pos, pos + 15);
      let boxSize = h.readUInt32BE(0), header = 8;
      if (boxSize === 1) { boxSize = Number(h.readBigUInt64BE(8)); header = 16; }
      if (boxSize === 0) boxSize = file.bytes - pos;
      if (h.toString('ascii', 4, 8) === 'moov') {
        b = await range(pos, pos + boxSize - 1);
        moov = boxes(b).find(x => x.type === 'moov');
        break;
      }
      pos += boxSize;
    }
  }
  assert(moov, `Movie header not found for ${file.id}`);
  const mvhd = child(b, moov, 'mvhd');
  const p = mvhd.p + (b[mvhd.p] === 1 ? 20 : 12);
  const scale = b.readUInt32BE(p);
  const length = b[mvhd.p] === 1 ? Number(b.readBigUInt64BE(p + 4)) : b.readUInt32BE(p + 4);
  if (length) return Math.round(length / scale);
  // Fragmented MP4s store timing in the final random-access index and fragment.
  const tracks = new Map();
  for (const trak of boxes(b, moov.p, moov.end).filter(x => x.type === 'trak')) {
    const tkhd = child(b, trak, 'tkhd');
    const trackId = b.readUInt32BE(tkhd.p + (b[tkhd.p] === 1 ? 20 : 12));
    const mdhd = child(b, child(b, trak, 'mdia'), 'mdhd');
    tracks.set(trackId, b.readUInt32BE(mdhd.p + (b[mdhd.p] === 1 ? 20 : 12)));
  }
  const tail = await range(file.bytes - 65536, file.bytes - 1);
  const mfraSize = tail.readUInt32BE(tail.length - 4);
  assert(mfraSize <= tail.length);
  const mfra = boxes(tail, tail.length - mfraSize).find(x => x.type === 'mfra');
  assert(mfra, 'Missing random-access index');
  let seconds = 0;
  const fragments = new Map();
  for (const tfra of boxes(tail, mfra.p, mfra.end).filter(x => x.type === 'tfra')) {
    const id = tail.readUInt32BE(tfra.p + 4), width = tail[tfra.p] === 1 ? 8 : 4;
    const packed = tail.readUInt32BE(tfra.p + 8), count = tail.readUInt32BE(tfra.p + 12);
    const entrySize = width * 2 + ((packed >> 4 & 3) + 1) + ((packed >> 2 & 3) + 1) + ((packed & 3) + 1);
    const last = tfra.p + 16 + (count - 1) * entrySize;
    const integer = offset => width === 8 ? Number(tail.readBigUInt64BE(offset)) : tail.readUInt32BE(offset);
    const time = integer(last), offset = integer(last + width);
    if (!fragments.has(offset)) fragments.set(offset, await range(offset, Math.min(offset + 65535, file.bytes - 1)));
    const f = fragments.get(offset), moof = boxes(f).find(x => x.type === 'moof');
    assert(moof);
    for (const traf of boxes(f, moof.p, moof.end).filter(x => x.type === 'traf')) {
      const tfhd = child(f, traf, 'tfhd');
      if (f.readUInt32BE(tfhd.p + 4) !== id) continue;
      const flags = f.readUInt32BE(tfhd.p) & 0xffffff;
      let pos = tfhd.p + 8 + (flags & 1 ? 8 : 0) + (flags & 2 ? 4 : 0);
      const defaultDuration = flags & 8 ? f.readUInt32BE(pos) : 0;
      let elapsed = 0;
      for (const trun of boxes(f, traf.p, traf.end).filter(x => x.type === 'trun')) {
        const flags = f.readUInt32BE(trun.p) & 0xffffff, count = f.readUInt32BE(trun.p + 4);
        pos = trun.p + 8 + (flags & 1 ? 4 : 0) + (flags & 4 ? 4 : 0);
        assert(flags & 0x100 || defaultDuration, 'Missing sample duration');
        for (let i = 0; i < count; i++) {
          elapsed += flags & 0x100 ? f.readUInt32BE(pos) : defaultDuration;
          pos += (flags & 0x100 ? 4 : 0) + (flags & 0x200 ? 4 : 0) + (flags & 0x400 ? 4 : 0) + (flags & 0x800 ? 4 : 0);
        }
      }
      seconds = Math.max(seconds, (time + elapsed) / tracks.get(id));
    }
  }
  assert(Number.isFinite(seconds) && seconds > 0 && seconds < 86400);
  return Math.round(seconds);
}

async function size(file) {
  const url = `https://drive.usercontent.google.com/download?id=${file.id}&export=download&confirm=t`;
  const r = await fetch(url, {headers: {Range: 'bytes=0-0'}, signal: AbortSignal.timeout(45000)});
  assert.equal(r.status, 206, `Drive did not serve ${file.id}`);
  await r.body.cancel();
  return Number(r.headers.get('content-range').split('/')[1]);
}

async function main() {
  const assets = path.join(app, 'assets/images/courses');
  fs.mkdirSync(assets, {recursive: true});
  for (const file of files) {
    file.bytes = await size(file);
    file.duration_seconds = await duration(file);
    file.video_url = `https://drive.google.com/file/d/${file.id}/view`;
    console.log(`${file.title}: ${file.duration_seconds} s, ${file.bytes} bytes`);
  }
  // Cover = frame of the first video of each course (Drive thumbnail).
  const covers = [];
  for (const course of source.courses) {
    const file = course.files[0];
    if (course.existing_id) continue; // the existing course keeps its current cover
    file.image_url = `https://lh3.googleusercontent.com/d/${file.id}=w1200`;
    const image = await request(file.image_url);
    const extension = image.type?.startsWith('image/jpeg') ? 'jpg' : image.type?.startsWith('image/png') ? 'png' : null;
    assert(extension && image.bytes.length > 1000, 'Invalid cover image');
    file.asset = `assets/images/courses/${file.id}.${extension}`;
    if (!fs.existsSync(path.join(app, file.asset))) fs.writeFileSync(path.join(app, file.asset), image.bytes);
    covers.push(file);
  }
  fs.writeFileSync(path.join(__dirname, process.env.MEDIA || 'media.json'), JSON.stringify(source, null, 2) + '\n');
  // Merge new covers into the bundled map (keeps the entries of earlier imports).
  const dart = path.join(app, 'lib/data/bundled_course_images.dart');
  let text = fs.readFileSync(dart, 'utf8');
  for (const f of covers) {
    if (text.includes(f.image_url)) continue;
    const entry = `  '${f.image_url}': '${f.asset}',`;
    text = text.replace(/\r?\n};/, `\n${entry}\n};`);
  }
  fs.writeFileSync(dart, text);
}
main().catch(e => {console.error(e.message); process.exitCode = 1;});

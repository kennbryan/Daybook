// Backup dan restore akun (Authentication) dan data (Firestore) Daybook.
//   node firebase-backup.js backup
//   node firebase-backup.js periksa [folder]
//   node firebase-backup.js restore [folder] [--project ID] [--jalankan]
// Restore hanya mengisi yang hilang. Akun dan data yang masih ada tidak diubah.
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const readline = require('readline/promises');

const ASAL = 'daybook-26ea9';
const DATA = process.env.DAYBOOK_BACKUP_DIR || path.join(__dirname, 'data');
const FS_EMU = process.env.FIRESTORE_EMULATOR_HOST, AUTH_EMU = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const emulator = !!(FS_EMU && AUTH_EMU);
const FIRESTORE = emulator ? `http://${FS_EMU}/v1` : 'https://firestore.googleapis.com/v1';
const AUTH = emulator ? `http://${AUTH_EMU}/identitytoolkit.googleapis.com` : 'https://identitytoolkit.googleapis.com';

function gagal(pesan) { throw new Error(pesan); }
const sha = (isi) => crypto.createHash('sha256').update(isi).digest('hex');

let token = 'owner';
async function masuk(project) {
  if (emulator) return;
  const lib = 'firebase-tools/lib/';
  const auth = require(lib + 'auth'), {requireAuth} = require(lib + 'requireAuth'), {getAccessToken} = require(lib + 'apiv2');
  const akun = auth.getGlobalDefaultAccount();
  if (!akun) gagal('Belum login. Jalankan dulu: npx firebase login');
  const opsi = {projectId: project};
  auth.setActiveAccount(opsi, akun);
  await requireAuth(opsi);
  token = await getAccessToken();
}

async function api(url, body, project) {
  for (let coba = 1; ; coba++) {
    let jawab, teks;
    try {
      jawab = await fetch(url, {
        method: body ? 'POST' : 'GET', signal: AbortSignal.timeout(30000),
        headers: {authorization: `Bearer ${token}`, 'content-type': 'application/json', ...(!emulator && {'x-goog-user-project': project})},
        body: body && JSON.stringify(body),
      });
      teks = await jawab.text();
    } catch (e) {
      if (coba < 4) { await new Promise((r) => setTimeout(r, coba * 1000)); continue; }
      throw new Error('Tidak bisa menghubungi Firebase: ' + e.message);
    }
    if (jawab.ok) return JSON.parse(teks || '{}');
    if ((jawab.status === 429 || jawab.status >= 500) && coba < 4) { await new Promise((r) => setTimeout(r, coba * 1500)); continue; }
    let pesan = teks.slice(0, 300);
    try { pesan = JSON.parse(teks).error.message; } catch {}
    throw new Error(`${jawab.status} ${pesan}`);
  }
}

async function ambilAkun(project) {
  const semua = [];
  for (let halaman = ''; ;) {
    const r = await api(`${AUTH}/v1/projects/${project}/accounts:batchGet?maxResults=1000${halaman && '&nextPageToken=' + encodeURIComponent(halaman)}`, null, project);
    semua.push(...(r.users ?? []));
    if (!r.nextPageToken || !r.users?.length) return semua;
    halaman = r.nextPageToken;
  }
}

async function ambilDokumen(project) {
  const akar = `projects/${project}/databases/(default)/documents`, semua = [], BANYAK = 500;
  for (;;) {
    const q = {from: [{allDescendants: true}], orderBy: [{field: {fieldPath: '__name__'}}], limit: BANYAK};
    if (semua.length) q.startAt = {values: [{referenceValue: `${akar}/${semua.at(-1).jalur}`}], before: false};
    const isi = (await api(`${FIRESTORE}/${akar}:runQuery`, {structuredQuery: q}, project)).filter((x) => x.document);
    semua.push(...isi.map(({document: d}) => ({jalur: d.name.slice(akar.length + 1), fields: d.fields ?? {}})));
    if (isi.length < BANYAK) return semua;
  }
}

const hitung = (dokumen) => {
  const n = {};
  for (const d of dokumen) { const k = d.jalur.split('/').filter((_, i) => i % 2 === 0).join('/'); n[k] = (n[k] ?? 0) + 1; }
  return n;
};
const tampil = (akun, dokumen) => {
  console.log(`  Akun login     : ${akun}`);
  const nama = {users: 'Profil', usernames: 'Username', 'users/habits': 'Habit', 'users/logs': 'Progres harian', 'users/journals': 'Check-in'};
  for (const [k, v] of Object.entries(dokumen)) console.log(`  ${(nama[k] ?? k).padEnd(15)}: ${v}`);
};

async function backup() {
  await masuk(ASAL);
  console.log(`Mengambil data dari ${ASAL}...`);
  const [akun, dokumen, config] = await Promise.all([ambilAkun(ASAL), ambilDokumen(ASAL), api(`${AUTH}/admin/v2/projects/${ASAL}/config`, null, ASAL).catch((e) => { if (emulator) return {}; throw e; })]);
  const hash = config.signIn?.hashConfig;
  if (!emulator && !hash?.signerKey) gagal('Kunci hash password tidak terbaca. Pakai akun Google pemilik project.');
  if (!emulator && akun.some((a) => a.passwordHash && !a.salt)) gagal('Hash password tidak lengkap. Pakai akun Google pemilik project.');
  const w = new Date(), dua = (n) => String(n).padStart(2, '0');
  const nama = `${w.getFullYear()}-${dua(w.getMonth() + 1)}-${dua(w.getDate())}_${dua(w.getHours())}${dua(w.getMinutes())}${dua(w.getSeconds())}`;
  const sementara = path.join(DATA, '.sedang-dibuat-' + nama), hasil = path.join(DATA, nama);
  fs.mkdirSync(sementara, {recursive: true});
  const file = {'akun.json': JSON.stringify({hash, akun}, null, 1), 'data.json': JSON.stringify(dokumen, null, 1)};
  for (const [n, isi] of Object.entries(file)) fs.writeFileSync(path.join(sementara, n), isi);
  fs.writeFileSync(path.join(sementara, 'ringkasan.json'), JSON.stringify({
    project: ASAL, waktu: w.toISOString(), akun: akun.length, dokumen: hitung(dokumen),
    sha256: Object.fromEntries(Object.entries(file).map(([n, isi]) => [n, sha(isi)])),
  }, null, 1));
  fs.renameSync(sementara, hasil);
  baca(hasil);
  console.log('\nBackup selesai dan sudah dibaca ulang:');
  tampil(akun.length, hitung(dokumen));
  console.log(`\nLokasi: ${hasil}\nIsinya data pribadi pengguna. Jangan dibagikan atau dimasukkan ke GitHub.`);
}

function terbaru() {
  const d = fs.existsSync(DATA) ? fs.readdirSync(DATA).filter((n) => /^\d{4}-/.test(n)).sort() : [];
  if (!d.length) gagal('Belum ada backup.');
  return path.join(DATA, d.at(-1));
}

function baca(folder) {
  const isi = {};
  let r;
  try {
    r = JSON.parse(fs.readFileSync(path.join(folder, 'ringkasan.json'), 'utf8'));
    for (const n of ['akun.json', 'data.json']) isi[n] = fs.readFileSync(path.join(folder, n), 'utf8');
  } catch (e) { gagal('Backup tidak bisa dibaca: ' + e.message); }
  for (const n in isi) if (sha(isi[n]) !== r.sha256[n]) gagal(`${n} rusak atau sudah diubah. Pakai backup lain.`);
  const {hash, akun} = JSON.parse(isi['akun.json']), dokumen = JSON.parse(isi['data.json']);
  if (akun.length !== r.akun || JSON.stringify(hitung(dokumen)) !== JSON.stringify(r.dokumen)) gagal('Jumlah isi backup tidak cocok.');
  return {ringkasan: r, hash, akun, dokumen};
}

async function restore(folder, project, jalankan) {
  const b = baca(folder);
  await masuk(project);
  const [akunAda, dokumenAda] = await Promise.all([ambilAkun(project), ambilDokumen(project)]);
  const id = new Set(akunAda.map((a) => a.localId)), email = new Set(akunAda.map((a) => a.email)), jalur = new Set(dokumenAda.map((d) => d.jalur));
  const akun = b.akun.filter((a) => !id.has(a.localId) && !email.has(a.email));
  // Email yang sudah didaftarkan ulang punya id baru. Data dan username lamanya tidak dicampur.
  const bentrok = new Set(b.akun.filter((a) => !id.has(a.localId) && email.has(a.email)).map((a) => a.localId));
  const pemilik = (d) => d.jalur.startsWith('users/') ? d.jalur.split('/')[1] : d.fields.uid?.stringValue;
  const dokumen = b.dokumen.filter((d) => !jalur.has(d.jalur) && !bentrok.has(pemilik(d)));
  console.log(`Backup  : ${path.basename(folder)}\nTujuan  : ${project}\n\nYang hilang dan akan dikembalikan:`);
  tampil(akun.length, hitung(dokumen));
  if (bentrok.size) console.log(`\nDilewati: ${bentrok.size} akun, karena emailnya sudah didaftarkan ulang.`);
  if (!akun.length && !dokumen.length) return console.log('\nTidak ada yang hilang. Tidak ada yang diubah.');
  if (!jalankan) return console.log('\nIni baru pengecekan. Tidak ada yang diubah.');
  if (!emulator) {
    const t = readline.createInterface({input: process.stdin, output: process.stdout});
    const jawab = await t.question(`\nKetik ${project} untuk melanjutkan: `); t.close();
    if (jawab.trim() !== project) return console.log('Dibatalkan. Tidak ada yang diubah.');
  }
  let salah = 0;
  for (let i = 0; i < akun.length; i += 500) {
    const {algorithm, ...kunci} = b.hash ?? {};
    const users = akun.slice(i, i + 500).map(({localId, email, emailVerified, displayName, photoUrl, disabled, passwordHash, salt, createdAt, lastLoginAt, customAttributes, providerUserInfo}) =>
      ({localId, email, emailVerified, displayName, photoUrl, disabled, passwordHash, salt, createdAt, lastLoginAt, customAttributes,
        providerUserInfo: providerUserInfo?.filter((p) => p.providerId !== 'password')}));
    const r = await api(`${AUTH}/v1/projects/${project}/accounts:batchCreate`, {...(b.hash && {hashAlgorithm: algorithm, ...kunci}), users, allowOverwrite: false}, project);
    for (const e of r.error ?? []) { salah++; console.error(`  Akun ke-${i + (e.index ?? 0) + 1} gagal: ${e.message}`); }
  }
  const akar = `projects/${project}/databases/(default)/documents`;
  for (let i = 0; i < dokumen.length; i += 200) {
    const writes = dokumen.slice(i, i + 200).map((d) => ({update: {name: `${akar}/${d.jalur}`, fields: d.fields}, currentDocument: {exists: false}}));
    const r = await api(`${FIRESTORE}/projects/${project}/databases/(default)/documents:batchWrite`, {writes}, project);
    r.status.forEach((s, k) => { if (s.code) { salah++; console.error(`  ${dokumen[i + k].jalur.split('/')[0]} gagal: ${s.message}`); } });
  }
  const [akunBaru, dokumenBaru] = await Promise.all([ambilAkun(project), ambilDokumen(project)]);
  const idBaru = new Set(akunBaru.map((a) => a.localId)), isiBaru = new Map(dokumenBaru.map((d) => [d.jalur, d.fields]));
  const urut = (x) => x && typeof x === 'object' && !Array.isArray(x) ? Object.fromEntries(Object.keys(x).sort().map((k) => [k, urut(x[k])])) : Array.isArray(x) ? x.map(urut) : x;
  const sama = (a, c) => JSON.stringify(urut(a)) === JSON.stringify(urut(c));
  salah += akun.filter((a) => !idBaru.has(a.localId)).length + dokumen.filter((d) => !sama(d.fields, isiBaru.get(d.jalur))).length;
  if (salah) gagal(`Ada ${salah} yang belum kembali. Jalankan restore sekali lagi; yang sudah kembali tidak akan diubah.`);
  console.log('\nRestore selesai. Semua yang hilang sudah kembali dan isinya cocok dengan backup.');
}

(async () => {
  if (!!FS_EMU !== !!AUTH_EMU) gagal('Isi kedua alamat emulator, atau kosongkan keduanya.');
  const arg = process.argv.slice(2), perintah = arg.shift();
  const jalankan = arg.includes('--jalankan'), p = arg.indexOf('--project');
  const project = p >= 0 ? arg.splice(p, 2)[1] : ASAL;
  if (!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project ?? '')) gagal('Project ID tidak benar.');
  const nama = arg.find((a) => !a.startsWith('--'));
  const folder = () => nama ? (fs.existsSync(nama) ? path.resolve(nama) : path.join(DATA, nama)) : terbaru();
  if (perintah === 'backup') await backup();
  else if (perintah === 'periksa') { const f = folder(), b = baca(f); console.log(`Backup ${path.basename(f)} utuh:`); tampil(b.akun.length, b.ringkasan.dokumen); }
  else if (perintah === 'restore') await restore(folder(), project, jalankan);
  else console.log('Pakai: node firebase-backup.js backup | periksa | restore [folder] [--project ID] [--jalankan]');
})().catch((e) => { console.error('\nGAGAL: ' + e.message); process.exitCode = 1; })
  // Beri waktu koneksi menutup; keluar paksa langsung membuat Node di Windows error.
  .finally(() => setTimeout(() => process.exit(), 1000).unref());

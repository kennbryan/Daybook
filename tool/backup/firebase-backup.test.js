// Uji backup dan restore dengan akun palsu dan server Firebase tiruan.
// Jalankan: node --test tool/backup/firebase-backup.test.js
const {test, before, after, beforeEach, afterEach} = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto'), fs = require('node:fs'), http = require('node:http');
const os = require('node:os'), path = require('node:path'), {spawn} = require('node:child_process');

const ALAT = path.join(__dirname, 'firebase-backup.js');
const AKAR = 'projects/daybook-26ea9/databases/(default)/documents';

// Kunci dan cara hash yang sama dengan Firebase Authentication (scrypt).
const kunci = {algorithm: 'SCRYPT', signerKey: crypto.randomBytes(64).toString('base64'), saltSeparator: 'Bw==', rounds: 8, memoryCost: 14};
function hashPassword(password, salt, k = kunci) {
  const bytes = (s) => Buffer.from(s, 'base64');
  const turunan = crypto.scryptSync(password, Buffer.concat([bytes(salt), bytes(k.saltSeparator)]), 32,
    {N: 2 ** k.memoryCost, r: k.rounds, p: 1, maxmem: 2 ** 26});
  const c = crypto.createCipheriv('aes-256-ctr', turunan, Buffer.alloc(16));
  return Buffer.concat([c.update(bytes(k.signerKey)), c.final()]).toString('base64');
}

const teks = (stringValue) => ({stringValue});
function akunPalsu(id, password) {
  const salt = crypto.randomBytes(8).toString('base64');
  return {localId: id, email: `${id}@example.com`, emailVerified: true, salt, passwordHash: hashPassword(password, salt), createdAt: '1790000000000'};
}
function dataPalsu(id) {
  return {
    [`users/${id}`]: {username: teks(id), name: teks('Nama ' + id)},
    [`usernames/${id}`]: {uid: teks(id)},
    [`users/${id}/habits/h1`]: {id: teks('h1'), name: teks('Baca buku'), target: {integerValue: '20'}},
    [`users/${id}/logs/2026-12-31`]: {date: teks('2026-12-31'), values: {mapValue: {fields: {h1: {integerValue: '5'}}}}},
    [`users/${id}/journals/2026-12-31`]: {date: teks('2026-12-31'), sleep: {doubleValue: 7.5}, syncedAt: {timestampValue: '2026-12-31T01:02:03.456Z'}},
  };
}

let server, alamat, folder;
let akun, dokumen, tulis, impor; // isi Firebase tiruan, jumlah penulisan, dan permintaan impor akun

function jawab(url, body) {
  if (url.pathname.endsWith('/config')) return {signIn: {hashConfig: kunci}};
  if (url.pathname.endsWith('accounts:batchGet')) {
    // Dua akun per halaman, supaya pengambilan halaman berikutnya ikut diuji.
    const mulai = Number(url.searchParams.get('nextPageToken') ?? 0), semua = [...akun.values()];
    return {users: semua.slice(mulai, mulai + 2), ...(mulai + 2 < semua.length && {nextPageToken: String(mulai + 2)})};
  }
  if (url.pathname.endsWith('accounts:batchCreate')) {
    tulis++; impor = body;
    for (const a of body.users) akun.set(a.localId, a);
    return {};
  }
  if (url.pathname.endsWith('documents:runQuery')) {
    const q = body.structuredQuery, awal = q.startAt?.values[0].referenceValue;
    const isi = [...dokumen].map(([j, fields]) => ({name: `${AKAR}/${j}`, fields})).sort((a, b) => (a.name < b.name ? -1 : 1));
    return isi.filter((d) => !awal || d.name > awal).slice(0, q.limit).map((document) => ({document}));
  }
  if (url.pathname.endsWith('documents:batchWrite')) {
    tulis++;
    return {status: body.writes.map(({update, currentDocument}) => {
      const j = update.name.slice(AKAR.length + 1);
      if (currentDocument?.exists === false && dokumen.has(j)) return {code: 6, message: 'sudah ada'};
      dokumen.set(j, update.fields);
      return {};
    })};
  }
}

function jalankan(...arg) {
  return new Promise((selesai) => {
    const p = spawn(process.execPath, [ALAT, ...arg], {env: {...process.env, DAYBOOK_BACKUP_DIR: folder,
      FIRESTORE_EMULATOR_HOST: alamat, FIREBASE_AUTH_EMULATOR_HOST: alamat}});
    let keluaran = '';
    p.stdout.on('data', (d) => (keluaran += d)); p.stderr.on('data', (d) => (keluaran += d));
    p.on('close', (kode) => selesai({kode, keluaran}));
  });
}
const keadaan = () => structuredClone({akun: [...akun.keys()].sort(), dokumen: Object.fromEntries([...dokumen].sort())});
const kosongkan = () => { akun.clear(); dokumen.clear(); };
const isiBackup = () => path.join(folder, fs.readdirSync(folder)[0]);

before(async () => {
  server = http.createServer((minta, balas) => {
    let body = '';
    minta.on('data', (d) => (body += d));
    minta.on('end', () => {
      const isi = jawab(new URL(minta.url, 'http://x'), body && JSON.parse(body));
      balas.writeHead(isi ? 200 : 404, {'content-type': 'application/json', connection: 'close'});
      balas.end(JSON.stringify(isi ?? {error: {message: 'tidak dikenal'}}));
    });
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  alamat = `127.0.0.1:${server.address().port}`;
});
after(() => server.close());

beforeEach(async () => {
  folder = fs.mkdtempSync(path.join(os.tmpdir(), 'daybook-uji-'));
  akun = new Map(['ani', 'budi', 'cici'].map((id) => [id, akunPalsu(id, `Rahasia1.${id}`)]));
  dokumen = new Map(['ani', 'budi', 'cici'].flatMap((id) => Object.entries(dataPalsu(id))));
  const {kode, keluaran} = await jalankan('backup');
  assert.equal(kode, 0, keluaran);
  tulis = 0; impor = undefined;
});
afterEach(() => fs.rmSync(folder, {recursive: true, force: true}));

test('Firebase kosong: semua akun dan data kembali sama persis', async () => {
  const awal = keadaan();
  kosongkan();
  const {kode, keluaran} = await jalankan('restore', '--jalankan');
  assert.equal(kode, 0, keluaran);
  assert.deepEqual(keadaan(), awal);
});

test('password lama tetap cocok setelah restore', async () => {
  kosongkan();
  await jalankan('restore', '--jalankan');
  assert.equal(impor.hashAlgorithm, 'SCRYPT');
  for (const id of ['ani', 'budi', 'cici']) {
    const a = akun.get(id);
    assert.equal(hashPassword(`Rahasia1.${id}`, a.salt, impor), a.passwordHash);
    assert.notEqual(hashPassword('Salah123.', a.salt, impor), a.passwordHash);
  }
});

test('data lebih dari satu halaman ikut semua', async () => {
  for (let i = 0; i < 1200; i++) dokumen.set(`users/ani/logs/x${String(i).padStart(4, '0')}`, {date: teks('x')});
  fs.rmSync(folder, {recursive: true});
  assert.equal((await jalankan('backup')).kode, 0);
  const awal = keadaan();
  kosongkan();
  assert.equal((await jalankan('restore', '--jalankan')).kode, 0);
  assert.deepEqual(keadaan(), awal);
});

test('hanya yang hilang yang kembali, data yang lebih baru tidak ditimpa', async () => {
  const baru = {...dokumen.get('users/ani/habits/h1'), name: teks('Nama baru')};
  dokumen.set('users/ani/habits/h1', baru);
  akun.delete('budi');
  dokumen.delete('users/budi');
  const {kode, keluaran} = await jalankan('restore', '--jalankan');
  assert.equal(kode, 0, keluaran);
  assert.ok(akun.has('budi') && dokumen.has('users/budi'));
  assert.deepEqual(impor.users.map((a) => a.localId), ['budi']);
  assert.deepEqual(dokumen.get('users/ani/habits/h1'), baru);
});

test('tanpa --jalankan tidak ada yang ditulis', async () => {
  kosongkan();
  const {keluaran} = await jalankan('restore');
  assert.match(keluaran, /Akun login\s+: 3/);
  assert.equal(tulis, 0);
});

test('tidak ada yang hilang: tidak ada yang ditulis', async () => {
  const {keluaran} = await jalankan('restore', '--jalankan');
  assert.match(keluaran, /Tidak ada yang hilang/);
  assert.equal(tulis, 0);
});

test('email yang sudah didaftarkan ulang tidak dicampur dengan akun lama', async () => {
  akun.delete('cici');
  akun.set('cici-baru', {...akunPalsu('cici-baru', 'Rahasia1.x'), email: 'cici@example.com'});
  for (const j of [...dokumen.keys()]) if (j.includes('/cici') || j.startsWith('users/cici')) dokumen.delete(j);
  const {keluaran} = await jalankan('restore', '--jalankan');
  assert.match(keluaran, /Dilewati: 1 akun/);
  assert.ok(!akun.has('cici') && !dokumen.has('users/cici') && !dokumen.has('usernames/cici'));
});

test('backup yang rusak ditolak sebelum menulis apa pun', async () => {
  fs.appendFileSync(path.join(isiBackup(), 'data.json'), ' ');
  kosongkan();
  const {kode, keluaran} = await jalankan('restore', '--jalankan');
  assert.equal(kode, 1);
  assert.match(keluaran, /rusak atau sudah diubah/);
  assert.equal(tulis, 0);
});

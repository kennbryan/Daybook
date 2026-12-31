# Backup dan restore Firebase Daybook

Menyimpan semua akun login (email, id, dan hash password) dan semua isi Firestore ke laptop, lalu mengembalikannya kalau
hilang. Setelah restore, pengguna login dengan email dan password yang sama.

## Cara pakai
Pertama kali: pasang Node.js 22 ke atas, lalu jalankan `npm install` di folder ini.

- **Backup:** klik dua kali `1-BACKUP.bat`. Hasilnya ada di folder `data`, satu folder per backup.
- **Restore:** klik dua kali `2-RESTORE.bat`. Program menampilkan apa saja yang hilang, lalu meminta kamu mengetik nama
  project. Kalau diketik lain, tidak ada yang diubah.

Backup tidak berjalan sendiri. Yang bisa kembali hanya data sampai backup terakhir, jadi jalankan rutin dan sebelum
mengubah sesuatu di Firebase.

## Yang perlu diketahui
- Restore memakai backup terbaru dan hanya mengisi yang hilang. Data yang masih ada tidak ditimpa.
- Data yang masih ada tapi isinya salah: hapus dulu dokumennya di Firebase Console, lalu jalankan restore.
- Akun yang sengaja dihapus pemiliknya setelah backup akan ikut kembali. Hapus lagi akun itu setelah restore.
- Memakai backup lama: `node firebase-backup.js restore NAMA_FOLDER --jalankan`
- Hanya mengecek: `node firebase-backup.js restore` (tanpa `--jalankan`)
- Kalau diminta login: `npx firebase login`, pakai akun Google pemilik project.

## Kalau project Firebase-nya hilang seluruhnya
1. Buat project baru, aktifkan login Email/Password, dan buat database Firestore di `asia-southeast2`.
2. Terbitkan `firestore.rules` dari repo ke project itu.
3. Jalankan `node firebase-backup.js restore --project ID_PROJECT_BARU --jalankan`
4. Ganti pengaturan Firebase di aplikasi dengan `flutterfire configure`, ganti nama project dan key di
   `hosting/delete-account.js`, lalu bagikan versi aplikasi yang baru.

## Keamanan
Folder `data` berisi email, catatan pribadi, dan hash password pengguna. Jangan masukkan ke GitHub atau membagikannya.

## Pengujian
```bash
node --test tool/backup/firebase-backup.test.js
```
Tes memakai akun palsu dan server tiruan di komputer sendiri, jadi tidak perlu login Firebase atau `npm install`.

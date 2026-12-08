# MengJeda

**Nama Kelompok: Awal bukanlah mula**

MengJeda adalah aplikasi yang membantu pengguna mengurangi screen time gadget dengan membuat sesi jeda dan notifikasi yang dapat dikustomisasi. Pop-up jeda menutupi layar sehingga pengguna benar-benar berhenti sejenak dari penggunaan gadget. Selain itu, tersedia fitur jadwal aktivitas, alarm pengingat, dan rekap penggunaan jeda.

Aplikasi memantau pemakaian HP, lalu memunculkan pop-up jeda pada waktu yang ditentukan. Pop-up bisa diatur sesuai selera, mulai dari ukuran hingga foto atau GIF favorit, ditemani pesan motivasi yang menyesuaikan kebiasaan pemakaian, serta bisa digunakan berbagai kalangan.


## Identitas Kelompok

| No | Nama | NIM | Nama Akun Github |
|---|---|---|---|
| 1 | Nailah Salmah | 241401002 | @Nailah0906 |
| 2 | MHD. Hafiz | 241401068 | @Hafiz237 |
| 3 | Ahmad Zahran Syauqi | 241401092 | @ahmadzahnransyauqi |

Repository: https://github.com/Hafiz237/project-app-mengjeda


## Tujuan Aplikasi

- Membatasi durasi pemakaian HP lewat sesi jeda otomatis.
- Membuat pengingat jeda lebih personal dan menarik daripada notifikasi biasa.
- Menggabungkan jeda dengan pengingat aktivitas harian, seperti makan, olahraga, dan tidur.
- Memberi pendampingan lewat pesan motivasi berbasis AI.


## Fitur-Fitur

| Fitur | Deskripsi |
|---|---|
| Jeda otomatis | Pop-up jeda muncul setiap interval pemakaian aktif tertentu, bahkan di atas aplikasi lain. Interval dan durasi jeda dapat diatur. |
| Pop-up kustom | Pilih ukuran pop-up (seperempat, setengah, atau penuh layar) dan media foto atau GIF yang ditampilkan. Pop-up dilengkapi hitung mundur. |
| Pesan motivasi AI | Pesan di beranda dibuat oleh AI (Gemini) berdasarkan screen time dan jumlah jeda hari ini. Saat offline, aplikasi memakai pesan cadangan. |
| Batas waktu per aplikasi | Tetapkan batas harian untuk aplikasi tertentu. Pop-up jeda muncul saat batas terlampaui. |
| Aplikasi pengecualian | Pilih aplikasi penting, misalnya WhatsApp. Jeda otomatis ditunda selama aplikasi itu dibuka. |
| Alarm | Buat, ubah, dan hapus alarm dengan label dan waktu. Notifikasi tetap berbunyi walau aplikasi ditutup. |
| Media kustom | Unggah gambar dan audio, lalu pilih yang dipakai di pop-up jeda. |
| Statistik | Lihat screen time hari ini dan 7 hari terakhir, aplikasi paling lama dipakai, serta riwayat jeda. |


## Cara Menjalankan Aplikasi

### 1. Install dependency

Masuk ke folder project melalui terminal, lalu jalankan:

```
flutter pub get
```

### 2. Aktifkan Developer Mode (Windows)

Nyalakan mode developer dengan perintah berikut di terminal:

```
start ms-settings:developers
```

### 3. Jalankan aplikasi

```
flutter run
```

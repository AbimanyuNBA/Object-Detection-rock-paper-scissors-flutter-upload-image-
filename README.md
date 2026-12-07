# Aplikasi Deteksi Objek Batu-Gunting-Kertas (Rock-Paper-Scissors) On-Device

Aplikasi mobile berbasis **Flutter** yang mampu mendeteksi gestur tangan **Batu (*Rock*)**, **Gunting (*Scissors*)**, dan **Kertas (*Paper*)** secara *on-device* (offline tanpa koneksi internet/API server) menggunakan model **YOLOv11 Nano (`yolo11n`)** yang telah dikonversi ke format **TensorFlow Lite (`.tflite`)**.

---

## Fitur Utama

* **Deteksi Objek On-Device:** Inferensi berjalan langsung di perangkat Android menggunakan `tflite_flutter` tanpa memerlukan koneksi internet maupun API key eksternal.
* **Input Kamera & Galeri:** Mendukung pengambilan foto secara langsung dari kamera perangkat maupun unggah gambar dari galeri melalui `image_picker`.
* **Visualisasi Bounding Box & Skor Akurasi:** Menggambar kotak pembatas (*bounding box*) secara proporsional di atas objek beserta label kelas dan persentase tingkat kepercayaan (*confidence score*).
* **Non-Maximum Suppression (NMS):** Menyaring kotak deteksi yang saling tumpang tindih agar hasil deteksi bersih dan akurat.

---

## Arsitektur & Alur Kerja Sistem

1. **Dataset & Pelatihan Model (Roboflow + Google Colab):**
   * Dataset *Rock-Paper-Scissors* diambil dari Roboflow Universe dalam format **YOLOv11**.
   * Model `yolo11n.pt` dilatih menggunakan framework Ultralytics pada resolusi input `640x640`, kemudian diekspor ke format `best_float32.tflite` (dengan header biner standar `TFL3`) beserta daftar kelas pada `labels.txt`.
2. **Preprocessing Gambar (Flutter):**
   * Gambar yang dipilih pengguna didekode menggunakan paket `image`, diubah ukurannya (*resize*) menjadi `640x640` piksel, dan dinormalisasi nilai piksel RGB-nya ke rentang `0.0 – 1.0` menjadi tensor `[1, 640, 640, 3]`.
3. **Inferensi & Post-Processing:**
   * Model TFLite memproses tensor input dan menghasilkan output tensor `[1, 7, 8400]` (4 koordinat *bounding box* + 3 skor kelas).
   * Sistem menyaring prediksi di atas ambang batas `confThreshold = 0.35`, menjalankan algoritma *Non-Maximum Suppression* (`iouThreshold = 0.45`), lalu menskalakan koordinat kotak kembali ke dimensi gambar asli.

---

## Struktur Proyek

```text
rock_paper_scissors/
├── android/
│   ├── app/
│   │   └── build.gradle.kts        # Konfigurasi noCompress untuk file .tflite
│   └── build.gradle.kts            # Penyelarasan target JVM Kotlin & Java
├── assets/
│   ├── labels.txt                  # Daftar kelas objek (paper, rock, scissors)
│   └── model.tflite                # Model YOLOv11n hasil ekspor TFLite
├── lib/
│   ├── services/
│   │   └── detector_service.dart   # Preprocessing, inferensi TFLite, dan NMS
│   ├── widgets/
│   │   └── box_painter.dart        # CustomPainter untuk menggambar bounding box
│   └── main.dart                   # Antarmuka utama aplikasi (UI)
├── pubspec.yaml                    # Konfigurasi dependensi dan aset Flutter
└── README.md                       # Dokumentasi proyek
```

---

## Teknologi & Dependensi

| Komponen | Teknologi / Paket | Keterangan |
| :--- | :--- | :--- |
| **Framework Mobile** | Flutter (Dart SDK `^3.14.0`) | Pengembangan antarmuka lintas platform |
| **Machine Learning** | Ultralytics YOLOv11 (`yolo11n`) | Arsitektur deteksi objek *real-time* |
| **Runtime Inferensi** | `tflite_flutter: ^0.12.1` | Menjalankan model `.tflite` secara lokal di perangkat |
| **Pengambilan Gambar** | `image_picker: ^1.1.2` | Akses kamera dan galeri perangkat |
| **Manipulasi Citra** | `image: ^4.3.0` | Decode gambar, *resize* `640x640`, dan ekstraksi piksel RGB |

---

## Cara Instalasi dan Menjalankan Aplikasi

### 1. Prasyarat
* **Flutter SDK** terpasang dan terkonfigurasi dengan baik (`flutter doctor`).
* Perangkat fisik **Android** dengan mode **USB Debugging** aktif (direkomendasikan dibandingkan emulator untuk performa TFLite native).

### 2. Langkah Instalasi
1. **Clone atau salin folder proyek** ke direktori lokal Anda, lalu masuk ke folder proyek melalui terminal:
   ```bash
   cd rock_paper_scissors
   ```
2. **Pastikan file aset model tersedia** di dalam folder `assets/`:
   * `assets/model.tflite` (hasil ekspor `best_float32.tflite` dari YOLOv11)
   * `assets/labels.txt` (berisi `paper`, `rock`, `scissors`)
3. **Unduh seluruh dependensi Flutter:**
   ```bash
   flutter pub get
   ```
4. **Jalankan aplikasi pada perangkat Android yang terhubung:**
   ```bash
   flutter run
   ```

---

## Cara Penggunaan Aplikasi

1. Buka aplikasi **Deteksi Objek On-Device** di perangkat Android Anda.
2. Pilih sumber gambar dengan menekan tombol **Kamera** (untuk memotret gestur tangan secara langsung) atau **Upload Gambar** (untuk memilih foto dari galeri).
3. Tunggu proses inferensi selesai sesaat.
4. Aplikasi akan menampilkan **kotak pembatas berwarna hijau** pada objek yang terdeteksi beserta nama kelas dan tingkat akurasinya di bagian bawah layar.

---

## Catatan Konfigurasi Penting

* **Kompatibilitas Ekspor TFLite:** Gunakan `ultralytics==8.4.82` saat mengekspor model di Google Colab (`best_model.export(format="tflite")`) dan gunakan file `best_float32.tflite` agar kompatibel dengan runtime `tflite_flutter: ^0.12.1`.
* **Pencegahan Kompresi Aset Android:** Pada `android/app/build.gradle.kts`, pastikan ekstensi `tflite` dan `lite` dimasukkan ke dalam `androidResources { noCompress += listOf("tflite", "lite") }` agar file model tidak rusak saat proses pengemasan APK.
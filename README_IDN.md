# pgvector-termux-install

Panduan instalasi pgvector extension untuk PostgreSQL di Termux (Android)

[![Language](https://img.shields.io/badge/language-Shell-89e051.svg)](https://github.com/Faishalbhitex/pgvector-termux-install)
[![PostgreSQL](https://img.shields.io/badge/postgresql-17.0-336791.svg)](https://www.postgresql.org/)
[![pgvector](https://img.shields.io/badge/pgvector-v0.8.1-blue.svg)](https://github.com/pgvector/pgvector)

> **Catatan**: Untuk versi English, lihat [README.md](README.md)

## 📋 Daftar Isi

- [Prerequisites](#prerequisites)
- [Instalasi Cepat](#instalasi-cepat)
- [Instalasi Manual](#instalasi-manual)
- [Contoh Penggunaan](#contoh-penggunaan)
- [Tips & Troubleshooting](#tips--troubleshooting)
- [Lisensi](#lisensi)

## Prerequisites

Pastikan paket-paket berikut sudah terinstal di Termux:

```bash
pkg update && pkg upgrade
pkg install postgresql clang git make
```

Verifikasi instalasi:
```bash
psql --version    # PostgreSQL 17.0 atau lebih tinggi
gcc -v            # clang version 20.1.7 atau lebih tinggi  
git --version     # git version 2.50.1 atau lebih tinggi
```

## Instalasi Cepat

### Instalasi Otomatis (Rekomendasi)

Download dan jalankan script instalasi:

```bash
# Download script
curl -O https://raw.githubusercontent.com/Faishalbhitex/pgvector-termux-install/main/install.sh

# Jadikan executable
chmod +x install.sh

# Jalankan installer
./install.sh
```

Script menyediakan tiga mode:
1. **Full automatic** - Semua proses otomatis
2. **Step-by-step** - Anda konfirmasi setiap langkah
3. **Build only** - Skip setup PostgreSQL

### Instalasi Custom

Anda bisa kustomisasi instalasi dengan environment variables:

```bash
# Install versi spesifik
PGVECTOR_VERSION=v0.8.1 ./install.sh

# Gunakan nama database custom
DB_NAME=my_vector_db ./install.sh

# Gunakan direktori data custom
PGDATA_DIR=$HOME/my_pgdata ./install.sh
```

## Instalasi Manual

Jika Anda prefer instalasi manual:

### 1. Setup PostgreSQL

```bash
# Inisialisasi database cluster
mkdir -p $HOME/pgdata
initdb -D $HOME/pgdata

# Start PostgreSQL server
pg_ctl -D $HOME/pgdata -l $HOME/pgdata/logfile start

# Buat database (contoh: vector_db)
createdb vector_db
```

### 2. Build pgvector

```bash
# Masuk ke direktori tmp
cd $PREFIX/tmp

# Clone repository
git clone --branch v0.8.1 https://github.com/pgvector/pgvector.git
cd pgvector

# Build
make clean
make SHLIB_LINK="-lm"
```

### 3. Install Extension

```bash
# Install ke PostgreSQL
make install

# Opsional: Jalankan test
make SHLIB_LINK="-lm" installcheck
```

Output yang diharapkan:
```
# All 14 tests passed.
```

### 4. Aktivasi Extension

```bash
# Koneksi ke database
psql --host localhost --dbname vector_db

# Buat extension
CREATE EXTENSION vector;

# Verifikasi
\dx
```

## Contoh Penggunaan

### Operasi Dasar

#### Membuat Tabel dengan Vector Column

```sql
CREATE TABLE items (
    id bigserial PRIMARY KEY,
    embedding vector(3)
);
```

#### Insert Data

```sql
INSERT INTO items (embedding) VALUES
('[1,2,3]'),
('[4,5,6]'),
('[1,1,1]');
```

#### Query Vector Mirip

```sql
-- Cari 3 vector terdekat dengan [1,2,3]
SELECT id, embedding, embedding <-> '[1,2,3]' AS distance
FROM items
ORDER BY embedding <-> '[1,2,3]'
LIMIT 3;
```

### Distance Operators

pgvector mendukung tiga operator jarak:

```sql
-- L2 distance (Euclidean)
SELECT embedding <-> '[3,1,2]' AS distance FROM items;

-- Inner product (negatif untuk similarity)
SELECT (embedding <#> '[3,1,2]') * -1 AS inner_product FROM items;

-- Cosine similarity
SELECT 1 - (embedding <=> '[3,1,2]') AS cosine_similarity FROM items;
```

### Filtering

```sql
-- Ambil vector dalam threshold jarak tertentu
SELECT * FROM items 
WHERE embedding <-> '[3,1,2]' < 5;
```

### Aggregate Functions

```sql
-- Hitung rata-rata vector
SELECT AVG(embedding) FROM items;

-- Group by kategori (jika punya kolom category_id)
SELECT category_id, AVG(embedding) 
FROM items 
GROUP BY category_id;
```

### Indexing

#### IVFFlat Index

Direkomendasikan untuk dataset kecil hingga sedang:

```sql
CREATE INDEX ON items 
USING ivfflat (embedding vector_l2_ops) 
WITH (lists = 100);
```

#### HNSW Index

Performa lebih baik untuk dataset besar:

```sql
CREATE INDEX ON items 
USING hnsw (embedding vector_l2_ops);
```

### Contoh Lengkap

```sql
-- Buat tabel
CREATE TABLE products (
    id bigserial PRIMARY KEY,
    name text,
    description text,
    embedding vector(384)  -- misal dari sentence-transformers
);

-- Insert sample data
INSERT INTO products (name, description, embedding) VALUES
('Product A', 'Deskripsi A', '[0.1, 0.2, ...]'),
('Product B', 'Deskripsi B', '[0.3, 0.4, ...]');

-- Buat index
CREATE INDEX ON products 
USING hnsw (embedding vector_cosine_ops);

-- Cari produk mirip
SELECT name, description, 
       1 - (embedding <=> '[0.1, 0.2, ...]') AS similarity
FROM products
ORDER BY embedding <=> '[0.1, 0.2, ...]'
LIMIT 5;
```

## Tips & Troubleshooting

### Multi-Terminal Workflow

Untuk development yang nyaman, gunakan 2 terminal Termux:
- **Terminal 1**: Jalankan PostgreSQL server dan psql
- **Terminal 2**: Build dan install extension

### Lokasi File Penting

- Extension binary: `$PREFIX/lib/postgresql/vector.so`
- SQL files: `$PREFIX/share/postgresql/extension/`
- Header files: `$PREFIX/include/postgresql/server/extension/vector/`

### Build Gagal

Jika build gagal, coba:

```bash
cd $PREFIX/tmp/pgvector
make clean
make SHLIB_LINK="-lm"
make install
```

### Update pgvector

Untuk update ke versi lebih baru:

```bash
cd $PREFIX/tmp/pgvector
git fetch --tags
git checkout v0.8.1  # atau versi terbaru
make clean
make SHLIB_LINK="-lm"
make install
```

Kemudian di psql:
```sql
ALTER EXTENSION vector UPDATE TO '0.8.1';
```

### Manajemen PostgreSQL

```bash
# Start server
pg_ctl -D $HOME/pgdata start

# Stop server
pg_ctl -D $HOME/pgdata stop

# Restart server
pg_ctl -D $HOME/pgdata restart

# Cek status
pg_ctl -D $HOME/pgdata status
```

### Masalah Umum

**Masalah**: `ERROR: could not load library`
**Solusi**: Pastikan Anda menjalankan `make install` setelah build

**Masalah**: `NOTICE: ivfflat index created with little data`
**Solusi**: Ini hanya peringatan. Tambahkan lebih banyak data sebelum buat index atau abaikan untuk testing

**Masalah**: Server tidak mau start
**Solusi**: Cek apakah port 5432 sudah dipakai atau cek log di `$HOME/pgdata/logfile`

## Informasi Tambahan

- **Dokumentasi Resmi**: https://github.com/pgvector/pgvector
- **PostgreSQL versi yang didukung**: 12+
- **Dimensi vector yang didukung**: 1 - 16,000
- **Metrik jarak**: L2, Inner Product, Cosine

## Environment Info

Tested on:
- **Device**: vivo 1907
- **Android**: 12
- **Termux**: 0.118.3
- **PostgreSQL**: 17.0
- **Clang**: 20.1.7
- **Architecture**: aarch64 (arm64-v8a)

## Kontribusi

Kontribusi sangat diterima! Silakan:
- Laporkan bug
- Saran perbaikan
- Submit pull request

## Acknowledgments

- [pgvector](https://github.com/pgvector/pgvector) - Extension original oleh Andrew Kane
- [Termux](https://termux.dev/) - Android terminal emulator

## Lisensi

Panduan ini disediakan dengan MIT License. pgvector sendiri dilisensikan dengan PostgreSQL License.

---

**Dibuat dengan ❤️ untuk pengguna Termux**

Jika ini membantu, silakan ⭐ star repository ini!

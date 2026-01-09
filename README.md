# pgvector-termux-install

pgvector extension installation guide for PostgreSQL on Termux (Android)

[![Language](https://img.shields.io/badge/language-Shell-89e051.svg)](https://github.com/Faishalbhitex/pgvector-termux-install)
[![PostgreSQL](https://img.shields.io/badge/postgresql-17.0-336791.svg)](https://www.postgresql.org/)
[![pgvector](https://img.shields.io/badge/pgvector-v0.8.1-blue.svg)](https://github.com/pgvector/pgvector)

> **Note**: For Indonesian version, see [README_IDN.md](README_IDN.md)

## 📋 Table of Contents

- [Prerequisites](#prerequisites)
- [Quick Install](#quick-install)
- [Manual Installation](#manual-installation)
- [Usage Examples](#usage-examples)
- [Tips & Troubleshooting](#tips--troubleshooting)
- [License](#license)

## Prerequisites

Ensure the following packages are installed in Termux:

```bash
pkg update && pkg upgrade
pkg install postgresql clang git make
```

Verify installation:
```bash
psql --version    # PostgreSQL 17.0 or higher
gcc -v            # clang version 20.1.7 or higher
git --version     # git version 2.50.1 or higher
```

## Quick Install

### Automatic Installation (Recommended)

Download and run the installation script:

```bash
# Download the script
curl -O https://raw.githubusercontent.com/Faishalbhitex/pgvector-termux-install/main/install.sh

# Make it executable
chmod +x install.sh

# Run installer
./install.sh
```

The script offers three modes:
1. **Full automatic** - Everything is done automatically
2. **Step-by-step** - You confirm each step
3. **Build only** - Skip PostgreSQL setup

### Custom Installation

You can customize the installation with environment variables:

```bash
# Install specific version
PGVECTOR_VERSION=v0.8.1 ./install.sh

# Use custom database name
DB_NAME=my_vector_db ./install.sh

# Use custom data directory
PGDATA_DIR=$HOME/my_pgdata ./install.sh
```

## Manual Installation

If you prefer manual installation:

### 1. Setup PostgreSQL

```bash
# Initialize database cluster
mkdir -p $HOME/pgdata
initdb -D $HOME/pgdata

# Start PostgreSQL server
pg_ctl -D $HOME/pgdata -l $HOME/pgdata/logfile start

# Create database (example: vector_db)
createdb vector_db
```

### 2. Build pgvector

```bash
# Navigate to tmp directory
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
# Install to PostgreSQL
make install

# Optional: Run tests
make SHLIB_LINK="-lm" installcheck
```

Expected output:
```
# All 14 tests passed.
```

### 4. Activate Extension

```bash
# Connect to database
psql --host localhost --dbname vector_db

# Create extension
CREATE EXTENSION vector;

# Verify
\dx
```

## Usage Examples

### Basic Operations

#### Create Table with Vector Column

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

#### Query Similar Vectors

```sql
-- Find 3 nearest vectors to [1,2,3]
SELECT id, embedding, embedding <-> '[1,2,3]' AS distance
FROM items
ORDER BY embedding <-> '[1,2,3]'
LIMIT 3;
```

### Distance Operators

pgvector supports three distance operators:

```sql
-- L2 distance (Euclidean)
SELECT embedding <-> '[3,1,2]' AS distance FROM items;

-- Inner product (negative for similarity)
SELECT (embedding <#> '[3,1,2]') * -1 AS inner_product FROM items;

-- Cosine similarity
SELECT 1 - (embedding <=> '[3,1,2]') AS cosine_similarity FROM items;
```

### Filtering

```sql
-- Get vectors within distance threshold
SELECT * FROM items 
WHERE embedding <-> '[3,1,2]' < 5;
```

### Aggregate Functions

```sql
-- Calculate average vector
SELECT AVG(embedding) FROM items;

-- Group by category (if you have category_id column)
SELECT category_id, AVG(embedding) 
FROM items 
GROUP BY category_id;
```

### Indexing

#### IVFFlat Index

Recommended for small to medium datasets:

```sql
CREATE INDEX ON items 
USING ivfflat (embedding vector_l2_ops) 
WITH (lists = 100);
```

#### HNSW Index

Better performance for large datasets:

```sql
CREATE INDEX ON items 
USING hnsw (embedding vector_l2_ops);
```

### Complete Example

```sql
-- Create table
CREATE TABLE products (
    id bigserial PRIMARY KEY,
    name text,
    description text,
    embedding vector(384)  -- e.g., from sentence-transformers
);

-- Insert sample data
INSERT INTO products (name, description, embedding) VALUES
('Product A', 'Description A', '[0.1, 0.2, ...]'),
('Product B', 'Description B', '[0.3, 0.4, ...]');

-- Create index
CREATE INDEX ON products 
USING hnsw (embedding vector_cosine_ops);

-- Search similar products
SELECT name, description, 
       1 - (embedding <=> '[0.1, 0.2, ...]') AS similarity
FROM products
ORDER BY embedding <=> '[0.1, 0.2, ...]'
LIMIT 5;
```

## Tips & Troubleshooting

### Multi-Terminal Workflow

For comfortable development, use 2 Termux terminals:
- **Terminal 1**: Run PostgreSQL server and psql
- **Terminal 2**: Build and install extensions

### Important File Locations

- Extension binary: `$PREFIX/lib/postgresql/vector.so`
- SQL files: `$PREFIX/share/postgresql/extension/`
- Header files: `$PREFIX/include/postgresql/server/extension/vector/`

### Build Failures

If build fails, try:

```bash
cd $PREFIX/tmp/pgvector
make clean
make SHLIB_LINK="-lm"
make install
```

### Update pgvector

To update to a newer version:

```bash
cd $PREFIX/tmp/pgvector
git fetch --tags
git checkout v0.8.1  # or latest version
make clean
make SHLIB_LINK="-lm"
make install
```

Then in psql:
```sql
ALTER EXTENSION vector UPDATE TO '0.8.1';
```

### PostgreSQL Management

```bash
# Start server
pg_ctl -D $HOME/pgdata start

# Stop server
pg_ctl -D $HOME/pgdata stop

# Restart server
pg_ctl -D $HOME/pgdata restart

# Check status
pg_ctl -D $HOME/pgdata status
```

### Common Issues

**Issue**: `ERROR: could not load library`
**Solution**: Ensure you ran `make install` after building

**Issue**: `NOTICE: ivfflat index created with little data`
**Solution**: This is just a warning. Add more data before creating index or ignore for testing

**Issue**: Server won't start
**Solution**: Check if port 5432 is already in use or check logs at `$HOME/pgdata/logfile`

## Additional Information

- **Official Documentation**: https://github.com/pgvector/pgvector
- **Supported PostgreSQL versions**: 12+
- **Supported vector dimensions**: 1 - 16,000
- **Distance metrics**: L2, Inner Product, Cosine

## Environment Info

Tested on:
- **Device**: vivo 1907
- **Android**: 12
- **Termux**: 0.118.3
- **PostgreSQL**: 17.0
- **Clang**: 20.1.7
- **Architecture**: aarch64 (arm64-v8a)

## Contributing

Contributions are welcome! Feel free to:
- Report bugs
- Suggest improvements
- Submit pull requests

## Acknowledgments

- [pgvector](https://github.com/pgvector/pgvector) - Original extension by Andrew Kane
- [Termux](https://termux.dev/) - Android terminal emulator

## License

This guide is provided under MIT License. pgvector itself is licensed under the PostgreSQL License.

---

**Made with ❤️ for Termux users**

If you find this helpful, please ⭐ star this repository!

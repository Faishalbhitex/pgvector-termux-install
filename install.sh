#!/data/data/com.termux/files/usr/bin/bash

# pgvector Installation Script for Termux
# GitHub: https://github.com/Faishalbhitex/pgvector-termux-install

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PGVECTOR_VERSION="${PGVECTOR_VERSION:-v0.8.1}"
PGDATA_DIR="${PGDATA_DIR:-$HOME/pgdata}"
DB_NAME="${DB_NAME:-vector_db}"
INSTALL_DIR="$PREFIX/tmp/pgvector"

# Functions
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_banner() {
    echo -e "${GREEN}"
    echo "╔═══════════════════════════════════════════════════╗"
    echo "║     pgvector Installer for Termux (Android)      ║"
    echo "║              Version: $PGVECTOR_VERSION                    ║"
    echo "╚═══════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

check_prerequisites() {
    print_info "Checking prerequisites..."
    
    local missing_packages=()
    
    if ! command -v psql &> /dev/null; then
        missing_packages+=("postgresql")
    fi
    
    if ! command -v clang &> /dev/null && ! command -v gcc &> /dev/null; then
        missing_packages+=("clang")
    fi
    
    if ! command -v git &> /dev/null; then
        missing_packages+=("git")
    fi
    
    if ! command -v make &> /dev/null; then
        missing_packages+=("make")
    fi
    
    if [ ${#missing_packages[@]} -gt 0 ]; then
        print_error "Missing required packages: ${missing_packages[*]}"
        echo ""
        read -p "Do you want to install missing packages? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            print_info "Installing packages..."
            pkg update && pkg install -y "${missing_packages[@]}"
            print_success "Packages installed successfully"
        else
            print_error "Installation cancelled"
            exit 1
        fi
    else
        print_success "All prerequisites are met"
    fi
}

check_postgresql() {
    print_info "Checking PostgreSQL setup..."
    
    if [ ! -d "$PGDATA_DIR" ]; then
        print_warning "PostgreSQL data directory not found"
        read -p "Initialize PostgreSQL database cluster? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            mkdir -p "$PGDATA_DIR"
            initdb -D "$PGDATA_DIR"
            print_success "Database cluster initialized at $PGDATA_DIR"
        fi
    fi
    
    # Check if PostgreSQL is running
    if ! pg_ctl -D "$PGDATA_DIR" status &> /dev/null; then
        print_warning "PostgreSQL is not running"
        read -p "Start PostgreSQL server? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            pg_ctl -D "$PGDATA_DIR" -l "$PGDATA_DIR/logfile" start
            sleep 2
            print_success "PostgreSQL server started"
        fi
    else
        print_success "PostgreSQL is running"
    fi
}

clone_pgvector() {
    print_info "Cloning pgvector repository..."
    
    cd "$PREFIX/tmp"
    
    if [ -d "pgvector" ]; then
        print_warning "pgvector directory already exists"
        read -p "Remove and re-clone? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -rf pgvector
        else
            print_info "Using existing directory"
            return 0
        fi
    fi
    
    git clone --branch "$PGVECTOR_VERSION" https://github.com/pgvector/pgvector.git
    print_success "Repository cloned successfully"
}

build_pgvector() {
    print_info "Building pgvector extension..."
    
    cd "$INSTALL_DIR"
    
    make clean 2>/dev/null || true
    
    if ! make SHLIB_LINK="-lm"; then
        print_error "Build failed"
        exit 1
    fi
    
    print_success "Build completed successfully"
}

install_pgvector() {
    print_info "Installing pgvector extension..."
    
    cd "$INSTALL_DIR"
    
    if ! make install; then
        print_error "Installation failed"
        exit 1
    fi
    
    print_success "Extension installed to PostgreSQL"
}

run_tests() {
    print_info "Running tests..."
    
    cd "$INSTALL_DIR"
    
    if make SHLIB_LINK="-lm" installcheck; then
        print_success "All tests passed"
    else
        print_warning "Some tests failed, but installation may still work"
    fi
}

create_extension() {
    print_info "Creating extension in database..."
    
    # Check if database exists
    if ! psql -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
        print_warning "Database '$DB_NAME' does not exist"
        read -p "Create database '$DB_NAME'? (y/n) " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            createdb "$DB_NAME"
            print_success "Database created"
        else
            print_warning "Skipping extension creation"
            return 0
        fi
    fi
    
    # Create extension
    if psql -d "$DB_NAME" -c "CREATE EXTENSION IF NOT EXISTS vector;" &> /dev/null; then
        print_success "Extension created in database '$DB_NAME'"
        
        # Verify
        print_info "Installed extensions:"
        psql -d "$DB_NAME" -c "\dx"
    else
        print_error "Failed to create extension"
        print_info "You can create it manually by running:"
        echo "  psql -d $DB_NAME -c 'CREATE EXTENSION vector;'"
    fi
}

show_summary() {
    echo ""
    echo -e "${GREEN}╔═══════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║           Installation Summary                    ║${NC}"
    echo -e "${GREEN}╚═══════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  PostgreSQL Version: $(psql --version | awk '{print $3}')"
    echo -e "  pgvector Version:   $PGVECTOR_VERSION"
    echo -e "  Database:           $DB_NAME"
    echo -e "  Data Directory:     $PGDATA_DIR"
    echo ""
    echo -e "${BLUE}Next Steps:${NC}"
    echo "  1. Connect to database:"
    echo "     psql -d $DB_NAME"
    echo ""
    echo "  2. Test the extension:"
    echo "     CREATE TABLE items (id bigserial PRIMARY KEY, embedding vector(3));"
    echo "     INSERT INTO items (embedding) VALUES ('[1,2,3]'), ('[4,5,6]');"
    echo "     SELECT * FROM items ORDER BY embedding <-> '[1,2,3]' LIMIT 2;"
    echo ""
    echo -e "${BLUE}Useful Commands:${NC}"
    echo "  - Start PostgreSQL:  pg_ctl -D $PGDATA_DIR start"
    echo "  - Stop PostgreSQL:   pg_ctl -D $PGDATA_DIR stop"
    echo "  - Status:            pg_ctl -D $PGDATA_DIR status"
    echo ""
}

# Main installation flow
main() {
    print_banner
    
    echo "Installation Mode:"
    echo "  1) Full automatic installation"
    echo "  2) Manual step-by-step installation"
    echo "  3) Build only (skip PostgreSQL setup)"
    echo ""
    read -p "Choose mode [1-3]: " -n 1 -r mode
    echo ""
    echo ""
    
    case $mode in
        1)
            # Full automatic
            check_prerequisites
            check_postgresql
            clone_pgvector
            build_pgvector
            install_pgvector
            run_tests
            create_extension
            show_summary
            ;;
        2)
            # Step by step
            check_prerequisites
            
            read -p "Setup PostgreSQL? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && check_postgresql
            
            read -p "Clone pgvector repository? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && clone_pgvector
            
            read -p "Build pgvector? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && build_pgvector
            
            read -p "Install pgvector? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && install_pgvector
            
            read -p "Run tests? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && run_tests
            
            read -p "Create extension in database? (y/n) " -n 1 -r
            echo ""
            [[ $REPLY =~ ^[Yy]$ ]] && create_extension
            
            show_summary
            ;;
        3)
            # Build only
            check_prerequisites
            clone_pgvector
            build_pgvector
            install_pgvector
            run_tests
            
            print_success "Build completed! You can now create the extension manually."
            echo "  psql -d YOUR_DATABASE -c 'CREATE EXTENSION vector;'"
            ;;
        *)
            print_error "Invalid option"
            exit 1
            ;;
    esac
    
    print_success "Installation completed!"
}

# Run main function
main

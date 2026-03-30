#!/usr/bin/env bash
# ============================================================
# ZABIAN Setup Script — Linux / macOS
# "The constellation that watches over you."
# ============================================================

set -e

PURPLE='\033[0;35m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

banner() {
echo -e "${PURPLE}"
cat << 'EOF'
  ███████╗ █████╗ ██████╗ ██╗ █████╗ ███╗   ██╗
     ███╔╝██╔══██╗██╔══██╗██║██╔══██╗████╗  ██║
    ███╔╝ ███████║██████╔╝██║███████║██╔██╗ ██║
   ███╔╝  ██╔══██║██╔══██╗██║██╔══██║██║╚██╗██║
  ███████╗██║  ██║██████╔╝██║██║  ██║██║ ╚████║
  ╚══════╝╚═╝  ╚═╝╚═════╝ ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝
EOF
echo -e "${NC}"
echo -e "${CYAN}  The constellation that watches over you.${NC}"
echo ""
}

step() { echo -e "${CYAN}[>>>] $1${NC}"; }
ok()   { echo -e "${GREEN}[ OK] $1${NC}"; }
warn() { echo -e "${YELLOW}[!!!] $1${NC}"; }
fail() { echo -e "${RED}[ERR] $1${NC}"; exit 1; }

banner

step "Checking prerequisites..."
command -v node >/dev/null 2>&1 || fail "Node.js not found. Install from https://nodejs.org"
command -v python3 >/dev/null 2>&1 || fail "Python 3 not found. Install from https://python.org"
command -v cargo >/dev/null 2>&1 || fail "Rust not found. Install from https://rustup.rs"
ok "All prerequisites found."

step "Setting up Python virtual environment..."
VENV="./backend/.venv"
if [ ! -d "$VENV" ]; then
    python3 -m venv "$VENV"
    ok "Virtual environment created."
else
    ok "Virtual environment already exists."
fi

step "Installing Python dependencies..."
"$VENV/bin/pip" install --upgrade pip -q
"$VENV/bin/pip" install -r ./backend/requirements.txt
ok "Python dependencies installed."

step "Installing Node.js dependencies..."
npm install
ok "Node.js dependencies installed."

if [ ! -f "./backend/.env" ] && [ -f "./.env.example" ]; then
    cp "./.env.example" "./backend/.env"
    ok "Created backend/.env — edit it to add API keys."
fi

step "Checking for Ollama..."
if command -v ollama >/dev/null 2>&1; then
    ok "Ollama found."
    step "Pulling llama3.1:8b (this may take a while)..."
    ollama pull llama3.1:8b && ok "Model ready." || warn "Model pull failed — try manually: ollama pull llama3.1:8b"
else
    warn "Ollama not found. Install from https://ollama.ai for local AI."
fi

step "Creating data directories..."
mkdir -p ~/.zabian/{data,memory,models,chroma}
ok "Data dirs ready at ~/.zabian/"

echo ""
echo -e "${PURPLE}  ============================================${NC}"
echo -e "${NC}   ZABIAN is ready to launch.${NC}"
echo -e "${PURPLE}  ============================================${NC}"
echo ""
echo -e "${CYAN}  To start:  ./scripts/start.sh${NC}"
echo -e "${CYAN}  Or:        npm run start:dev${NC}"
echo ""

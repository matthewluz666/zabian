#!/usr/bin/env bash
# ============================================================
# ZABIAN Start Script — Linux / macOS
# ============================================================

PURPLE='\033[0;35m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
NC='\033[0m'

echo -e "${PURPLE}[ZABIAN] Starting...${NC}"

VENV="./backend/.venv"
if [ ! -d "$VENV" ]; then
    echo -e "\033[0;31m[ZABIAN] Venv not found. Run scripts/setup.sh first.\033[0m"
    exit 1
fi

# Start backend
echo -e "${CYAN}[ZABIAN] Starting Python backend on :8000...${NC}"
PYTHONPATH=./backend "$VENV/bin/uvicorn" backend.main:app --reload --port 8000 &
BACKEND_PID=$!
echo -e "${GREEN}[ZABIAN] Backend running (PID: $BACKEND_PID)${NC}"

sleep 2

# Start Tauri
echo -e "${CYAN}[ZABIAN] Launching Tauri app...${NC}"
npm run tauri:dev

# Cleanup
kill $BACKEND_PID 2>/dev/null
echo -e "${PURPLE}[ZABIAN] All services stopped.${NC}"

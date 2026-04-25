#!/bin/bash
set -e

echo ""
echo "🧠 EVE Code — Installing..."
echo ""

OS=$(uname -s)
ARCH=$(uname -m)
EVE_DIR="$HOME/.eve"
mkdir -p "$EVE_DIR"

# 1. Ollama
if ! command -v ollama &>/dev/null; then
  echo "📦 Installing Ollama..."
  if [ "$OS" = "Darwin" ]; then
    brew install ollama 2>/dev/null || curl -fsSL https://ollama.ai/install.sh | sh
  else
    curl -fsSL https://ollama.ai/install.sh | sh
  fi
fi

# Start Ollama
ollama serve > "$EVE_DIR/ollama.log" 2>&1 &
sleep 3

# Pull embed model
echo "📦 Pulling embed model (274MB)..."
ollama pull nomic-embed-text --quiet

# 2. Qdrant
echo "📦 Installing Qdrant..."
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  curl -sL https://github.com/qdrant/qdrant/releases/download/v1.17.1/qdrant-aarch64-apple-darwin.tar.gz | tar xz -C "$EVE_DIR"
elif [ "$OS" = "Darwin" ]; then
  curl -sL https://github.com/qdrant/qdrant/releases/download/v1.17.1/qdrant-x86_64-apple-darwin.tar.gz | tar xz -C "$EVE_DIR"
else
  curl -sL https://github.com/qdrant/qdrant/releases/download/v1.17.1/qdrant-x86_64-unknown-linux-musl.tar.gz | tar xz -C "$EVE_DIR"
fi
chmod +x "$EVE_DIR/qdrant"

# 3. EVE server binary
echo "📦 Installing EVE server..."
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  curl -sL https://evecode.dev/releases/eve-aarch64-apple-darwin -o "$EVE_DIR/eve-server"
elif [ "$OS" = "Darwin" ]; then
  curl -sL https://evecode.dev/releases/eve-x86_64-apple-darwin -o "$EVE_DIR/eve-server"
else
  curl -sL https://evecode.dev/releases/eve-x86_64-linux -o "$EVE_DIR/eve-server"
fi
chmod +x "$EVE_DIR/eve-server"

# 4. eve CLI
cat > "$HOME/.local/bin/eve" << 'SCRIPT'
#!/bin/bash
EVE_DIR="$HOME/.eve"

start_services() {
  curl -s http://localhost:6333/healthz > /dev/null 2>&1 || \
    "$EVE_DIR/qdrant" > "$EVE_DIR/qdrant.log" 2>&1 &
  curl -s http://localhost:11434/api/tags > /dev/null 2>&1 || \
    ollama serve > "$EVE_DIR/ollama.log" 2>&1 &
  sleep 2
  curl -s http://localhost:8091/health > /dev/null 2>&1 || \
    "$EVE_DIR/eve-server" > "$EVE_DIR/eve.log" 2>&1 &
  sleep 3
}

case "$1" in
  start)   start_services; echo "✅ EVE running" ;;
  stop)    pkill -f "eve-server" 2>/dev/null; pkill -f "qdrant" 2>/dev/null; echo "✅ Stopped" ;;
  ask)     shift; curl -s -X POST http://localhost:8091/ask -H "Content-Type: application/json" -d "{\"question\":\"$*\"}" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['answer'])" ;;
  ingest)  shift; curl -s -X POST http://localhost:8091/ingest -H "Content-Type: application/json" -d "{\"text\":\"$*\",\"source\":\"cli\"}" | python3 -c "import sys,json;print('✅ Done')" ;;
  chat)    start_services
           echo "🧠 EVE Code — type your question, /quit to exit"
           while IFS= read -r -p $'\n› ' line; do
             [ "$line" = "/quit" ] && break
             [ -z "$line" ] && continue
             curl -s -X POST http://localhost:8091/ask -H "Content-Type: application/json" \
               -d "{\"question\":$(echo "$line" | python3 -c 'import sys,json;print(json.dumps(sys.stdin.read().strip()))')}" \
               | python3 -c "import sys,json;d=json.load(sys.stdin);print('EVE:',d['answer'])"
           done ;;
  *)       echo "EVE Code — AI coding assistant"
           echo "  eve start          — start services"
           echo "  eve chat           — interactive chat"
           echo "  eve ask 'question' — quick question"
           echo "  eve ingest 'text'  — add to knowledge base"
           echo "  eve stop           — stop services"
           ;;
esac
SCRIPT

mkdir -p "$HOME/.local/bin"
chmod +x "$HOME/.local/bin/eve"

# Add to PATH
if ! echo "$PATH" | grep -q "$HOME/.local/bin"; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc" 2>/dev/null
fi

echo ""
echo "✅ EVE Code installed!"
echo ""
echo "   eve start     — start EVE"
echo "   eve chat      — start chatting"
echo ""
echo "Open a new terminal and run: eve start"
echo ""

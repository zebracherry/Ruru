#!/usr/bin/env bash
# RURU quickstart — minimal one-command bring-up for a Linux cloud box.
#
# What it does (and nothing else):
#   1. finds `docker compose`
#   2. creates .env from .env.example if missing
#   3. generates POSTGRES_PASSWORD and RURU_RUNNER_TOKEN if they are unset
#   4. (optional) wires a DeepSeek / OpenAI-compatible API key
#   5. builds the core images and starts the core stack
#   6. prints the URL and the one-time setup token
#
# Usage:
#   ./quickstart.sh                         # bring up, configure the LLM later in the UI
#   DEEPSEEK_API_KEY=sk-xxxx ./quickstart.sh   # wire DeepSeek automatically
#   ./quickstart.sh --deepseek sk-xxxx      # same, as a flag
#   ./quickstart.sh --model deepseek-v4-pro      # use the stronger DeepSeek model
#   ./quickstart.sh --expose                # bind the UI to 0.0.0.0 (see the warning)
#
# For bug bounty / pentest on a remote VM the safe default is 127.0.0.1 + an SSH
# tunnel:  ssh -L 8787:127.0.0.1:8787 user@your-box   then open http://localhost:8787
set -euo pipefail
cd "$(dirname "$0")"

DEEPSEEK_KEY="${DEEPSEEK_API_KEY:-}"
MODEL="deepseek-flash"
EXPOSE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --deepseek) DEEPSEEK_KEY="${2:-}"; shift 2 ;;
    --model)    MODEL="${2:-}"; shift 2 ;;
    --expose)   EXPOSE=1; shift ;;
    -h|--help)  grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

say() { printf '\033[1;36m[quickstart]\033[0m %s\n' "$1"; }
die() { printf '\033[1;31m[quickstart] %s\033[0m\n' "$1" >&2; exit 1; }

# 1. docker compose
command -v docker >/dev/null 2>&1 || die "Docker is not installed. See https://docs.docker.com/engine/install/"
if docker compose version >/dev/null 2>&1; then
  COMPOSE="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
  COMPOSE="docker-compose"
else
  die "Docker Compose v2 is required (the 'docker compose' subcommand)."
fi
docker info >/dev/null 2>&1 || die "Cannot talk to the Docker daemon. Start Docker or add your user to the 'docker' group."

# a value generator that does not depend on openssl being present
rand() { head -c32 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

# set_env KEY VALUE  — replace the line if the key exists, else append it
set_env() {
  local k="$1" v="$2"
  if grep -q "^${k}=" .env; then
    # use a non-/ delimiter; values here are tokens/urls without '|'
    sed -i.bak "s|^${k}=.*|${k}=${v}|" .env && rm -f .env.bak
  else
    printf '%s=%s\n' "$k" "$v" >> .env
  fi
}
get_env() { grep "^$1=" .env | head -1 | cut -d= -f2-; }

# 2. .env
if [ ! -f .env ]; then
  cp .env.example .env
  say "created .env from .env.example"
fi

# 3. required secrets
pw="$(get_env POSTGRES_PASSWORD || true)"
if [ -z "$pw" ] || [ "$pw" = "change-me-please" ]; then
  set_env POSTGRES_PASSWORD "$(rand)"
  say "generated POSTGRES_PASSWORD"
fi
if [ -z "$(get_env RURU_RUNNER_TOKEN || true)" ]; then
  set_env RURU_RUNNER_TOKEN "$(rand)"
  say "generated RURU_RUNNER_TOKEN"
fi

# 4. optional DeepSeek wiring
if [ -n "$DEEPSEEK_KEY" ]; then
  set_env OPENAI_API_KEY "$DEEPSEEK_KEY"
  set_env RURU_LLM_PROVIDER "openai"
  set_env RURU_LLM_BASE_URL "https://api.deepseek.com"
  set_env RURU_LLM_MODEL "$MODEL"
  say "wired DeepSeek (provider=openai, model=$MODEL)"
else
  say "no LLM key given — set one in .env or later in the UI under System -> LLM"
fi

# bind address
if [ "$EXPOSE" -eq 1 ]; then
  set_env RURU_BIND_ADDR "0.0.0.0"
  say "UI bound to 0.0.0.0 — make sure a firewall/security group restricts port 8787"
fi

# 5. build + up (core stack only: postgres, ruru, ruru-runner, ruru-worker, ruru-egress-proxy)
say "building core images (this takes a while on first run)…"
$COMPOSE build ruru ruru-runner
$COMPOSE --profile build-only build ruru-worker ruru-egress-proxy
say "starting the stack…"
$COMPOSE up -d

# 6. URL + setup token
addr="$(get_env RURU_BIND_ADDR || echo 127.0.0.1)"
[ "$addr" = "0.0.0.0" ] && shown="your-server-ip" || shown="localhost"
say "waiting for the setup token…"
token=""
for _ in $(seq 1 30); do
  token="$($COMPOSE logs ruru 2>/dev/null | grep -o 'Setup token[: ]*[A-Za-z0-9._-]*' | tail -1 || true)"
  [ -n "$token" ] && break
  sleep 2
done
echo
say "RURU is up.  Open:  http://${shown}:8787"
if [ -n "$token" ]; then
  say "$token"
else
  say "setup token not captured yet — run:  $COMPOSE logs ruru | grep 'Setup token'"
fi
[ "$shown" = "localhost" ] && say "Remote box? Tunnel it:  ssh -L 8787:127.0.0.1:8787 user@your-box"

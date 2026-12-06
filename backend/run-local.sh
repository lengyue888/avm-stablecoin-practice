#!/usr/bin/env bash
#
# 启动后端，并自动载入本地部署的合约地址。
#
#   bash backend/run-local.sh
#
set -euo pipefail

cd "$(dirname "$0")"

ENV_FILE=""
for candidate in "../.local/addresses.env" "../contracts/.local/addresses.env" ".local/addresses.env"; do
  if [ -f "$candidate" ]; then
    ENV_FILE="$candidate"
    break
  fi
done

if [ -z "$ENV_FILE" ]; then
  echo "ERROR: 找不到 addresses.env"
  echo "       先在仓库根目录运行: bash scripts/dev-local.sh"
  exit 1
fi

set -a
. "$ENV_FILE"
set +a

export APP_RPC_URL="${RPC:-http://127.0.0.1:8545}"
export APP_TOKEN="${TOKEN:-}"
export APP_PAYEE_REGISTRY="${REGISTRY:-}"
export APP_INVOICE_ROUTER="${ROUTER:-}"

echo "----------------------------------------"
echo " RPC      = $APP_RPC_URL"
echo " ROUTER   = $APP_INVOICE_ROUTER"
echo " REGISTRY = $APP_PAYEE_REGISTRY"
echo " TOKEN    = $APP_TOKEN"
echo "----------------------------------------"

exec mvn -s settings.xml spring-boot:run

#!/usr/bin/env bash
#
# 启动后端，并自动载入本地部署的合约地址。
#
#   bash backend/run-local.sh
#
# 部署到 Aevum 测试网后同样用这个脚本启动，
# 它会读取 .local/addresses.env 里的 RPC 和合约地址。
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
  echo "       本地：bash scripts/dev-local.sh"
  echo "       测试网：bash scripts/deploy-aevum.sh"
  exit 1
fi

set -a
. "$ENV_FILE"
set +a

export APP_RPC_URL="${RPC:-http://127.0.0.1:8545}"
export APP_CHAIN_ID="${CHAIN_ID:-31337}"
export APP_GAS_PRICE_WEI="${GAS_PRICE_WEI:-0}"
export APP_MERCHANT_ADDRESS="${MERCHANT:-}"
export APP_TOKEN="${TOKEN:-}"
export APP_PAYEE_REGISTRY="${REGISTRY:-}"
export APP_INVOICE_ROUTER="${ROUTER:-}"

echo "----------------------------------------"
echo " RPC      = $APP_RPC_URL"
echo " CHAIN_ID = $APP_CHAIN_ID"
echo " GAS_PRICE= $APP_GAS_PRICE_WEI wei"
echo " ROUTER   = $APP_INVOICE_ROUTER"
echo " REGISTRY = $APP_PAYEE_REGISTRY"
echo " TOKEN    = $APP_TOKEN"
echo "----------------------------------------"

exec mvn -s settings.xml spring-boot:run

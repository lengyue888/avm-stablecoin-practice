#!/usr/bin/env bash
#
# 本地一键部署（anvil）
#
#   终端 A:  anvil
#   终端 B:  bash scripts/dev-local.sh
#
# 会自动完成：部署 MockTUSD8 / PayeeRegistry / InvoiceRouter，
# 给商户和付款方发币、授权，注册商户名称，
# 最后把地址写进 .local/addresses.env
#
set -euo pipefail

RPC="${RPC:-http://127.0.0.1:8545}"
CHAIN_ID=31337

# anvil 默认账户（公开测试私钥，只在本地链有效）
PK="${PK:-0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80}"
PK2="${PK2:-0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a}"
TREASURY="${TREASURY:-0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266}"   # anvil #0
MERCHANT="${MERCHANT:-0x70997970C51812dc3A010C7d01b50e0d17dc79C8}"   # anvil #1
PAYER="${PAYER:-0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC}"         # anvil #2

# 合约在 contracts/ 子目录里，必须切到那里再执行 forge
cd "$(dirname "$0")/../contracts"

if [ ! -f foundry.toml ]; then
  echo "ERROR: 当前目录没有 foundry.toml，脚本位置可能不对"
  echo "       pwd = $(pwd)"
  exit 1
fi

for f in src/mocks/MockTUSD8.sol src/PayeeRegistry.sol src/InvoiceRouter.sol; do
  if [ ! -f "$f" ]; then
    echo "ERROR: 缺少文件 $f"
    echo "       先确认 git pull 拉到最新代码"
    exit 1
  fi
done

extract() {
  sed -n 's/.*"deployedTo"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1
}

echo "==> 检查本地链 $RPC"
if ! cast chain-id --rpc-url "$RPC" >/dev/null 2>&1; then
  echo "ERROR: 连不上本地链。先在另一个终端执行: anvil"
  exit 1
fi
echo "    chainId = $(cast chain-id --rpc-url "$RPC")"

echo "==> 1/3 部署 MockTUSD8"
TOKEN=$(forge create src/mocks/MockTUSD8.sol:MockTUSD8 \
  --rpc-url "$RPC" --private-key "$PK" --broadcast --json | extract)
echo "    TOKEN = $TOKEN"

echo "==> 2/3 部署 PayeeRegistry"
REGISTRY=$(forge create src/PayeeRegistry.sol:PayeeRegistry \
  --rpc-url "$RPC" --private-key "$PK" --broadcast --json | extract)
echo "    REGISTRY = $REGISTRY"

echo "==> 3/3 部署 InvoiceRouter"
ROUTER=$(forge create src/InvoiceRouter.sol:InvoiceRouter \
  --rpc-url "$RPC" --private-key "$PK" --broadcast --json \
  --constructor-args "$TOKEN" "$TREASURY" 50 | extract)
echo "    ROUTER = $ROUTER"

echo "==> 发测试币"
cast send "$TOKEN" "mint(address,uint256)" "$MERCHANT" 1000000000000 \
  --rpc-url "$RPC" --private-key "$PK" >/dev/null
cast send "$TOKEN" "mint(address,uint256)" "$PAYER" 10000000000 \
  --rpc-url "$RPC" --private-key "$PK" >/dev/null
echo "    商户 1,000,000 tUSD8 / 付款方 10,000 tUSD8"

echo "==> 付款方授权 InvoiceRouter 扣款"
cast send "$TOKEN" "approve(address,uint256)" "$ROUTER" 1000000000000000 \
  --rpc-url "$RPC" --private-key "$PK2" >/dev/null
echo "    已授权"

echo "==> 注册商户名称（CoP 核验用）"
cast send "$REGISTRY" "register(address,string)" \
  "$MERCHANT" "深圳前海供应链有限公司" \
  --rpc-url "$RPC" --private-key "$PK" >/dev/null

mkdir -p ../.local
cat > ../.local/addresses.env <<EOF
RPC=$RPC
CHAIN_ID=$CHAIN_ID
TOKEN=$TOKEN
REGISTRY=$REGISTRY
ROUTER=$ROUTER
MERCHANT=$MERCHANT
PAYER=$PAYER
TREASURY=$TREASURY
EOF

echo ""
echo "================ 部署完成 ================"
cat ../.local/addresses.env
echo "=========================================="
echo "地址已写入 .local/addresses.env，后端可以读取。"

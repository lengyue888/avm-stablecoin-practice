#!/usr/bin/env bash
#
# 部署到 QDay Aevum 测试网（chainId 44005）
#
# 前置条件：
#   1. 部署钱包里有 tQDAY（gas）
#   2. 同一个钱包里有 tUSD8（演示支付用，至少 1 个）
#
# 用法：
#   export PK=0x你的私钥
#   export MERCHANT=0x收款商户地址
#   bash scripts/deploy-aevum.sh
#
# 可选：
#   export NAME="深圳前海供应链有限公司"
#   export TREASURY=0x手续费收款地址（默认=部署者）
#   export GAS_PRICE=1000        # wei。Aevum base fee 只有几 wei，别用节点建议价
#
set -euo pipefail

cd "$(dirname "$0")/../contracts"

RPC="${RPC:-https://rpc-test.qday.info}"
CHAIN_ID=44005
TUSD8="0x456569838f1d43009A91ebA4263147Afd7233483"   # Aevum 官方测试稳定币（6 位小数）
GAS_PRICE="${GAS_PRICE:-1000}"                        # wei，约等于免费

: "${PK:?请先 export PK=0x你的私钥}"
: "${MERCHANT:?请先 export MERCHANT=0x商户收款地址}"

NAME="${NAME:-深圳前海供应链有限公司}"
FEE_BPS="${FEE_BPS:-50}"

TREASURY="${TREASURY:-$(cast wallet address --private-key "$PK")}"
PAYER="$(cast wallet address --private-key "$PK")"

extract() {
  sed -n 's/.*"deployedTo"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1
}

echo "==> 检查网络"
GOT_CHAIN=$(cast chain-id --rpc-url "$RPC")
if [ "$GOT_CHAIN" != "$CHAIN_ID" ]; then
  echo "ERROR: chainId 不匹配，期望 $CHAIN_ID，实际 $GOT_CHAIN"
  exit 1
fi
echo "    chainId = $GOT_CHAIN"
echo "    base-fee = $(cast base-fee --rpc-url "$RPC") wei"
echo "    gas-price = $GAS_PRICE wei"

echo "==> 余额（部署者 $PAYER）"
cast balance "$PAYER" --rpc-url "$RPC" --ether

echo "==> 1/2 部署 PayeeRegistry"
REGISTRY=$(forge create src/PayeeRegistry.sol:PayeeRegistry \
  --rpc-url "$RPC" --private-key "$PK" --gas-price "$GAS_PRICE" --broadcast --json | extract)
echo "    REGISTRY = $REGISTRY"

echo "==> 2/2 部署 InvoiceRouter"
ROUTER=$(forge create src/InvoiceRouter.sol:InvoiceRouter \
  --rpc-url "$RPC" --private-key "$PK" --gas-price "$GAS_PRICE" --broadcast --json \
  --constructor-args "$TUSD8" "$TREASURY" "$FEE_BPS" | extract)
echo "    ROUTER   = $ROUTER"

echo "==> 登记商户收款方"
cast send "$REGISTRY" "register(address,string)" "$MERCHANT" "$NAME" \
  --rpc-url "$RPC" --private-key "$PK" --gas-price "$GAS_PRICE" >/dev/null
echo "    $MERCHANT -> $NAME"

echo "==> 付款方授权 InvoiceRouter 扣 tUSD8"
cast send "$TUSD8" "approve(address,uint256)" "$ROUTER" 1000000000000 \
  --rpc-url "$RPC" --private-key "$PK" --gas-price "$GAS_PRICE" >/dev/null
echo "    已授权"

mkdir -p ../.local
cat > ../.local/addresses.env <<EOF
RPC=$RPC
CHAIN_ID=$CHAIN_ID
GAS_PRICE_WEI=$GAS_PRICE
TOKEN=$TUSD8
REGISTRY=$REGISTRY
ROUTER=$ROUTER
MERCHANT=$MERCHANT
PAYER=$PAYER
TREASURY=$TREASURY
EOF

echo ""
echo "================ Aevum 部署完成 ================"
cat ../.local/addresses.env
echo "==============================================="
echo ""
echo "启动后端："
echo "  export APP_ADMIN_PRIVATE_KEY=\$PK"
echo "  export APP_PAYER_PRIVATE_KEY=\$PK"
echo "  bash backend/run-local.sh"

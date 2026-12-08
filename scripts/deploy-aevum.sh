#!/usr/bin/env bash
#
# 部署到 QDay Aevum 测试网（chainId 44005）
#
# 用法：
#   export PK=0x你的私钥
#   export MERCHANT=0x收款商户地址
#   bash scripts/deploy-aevum.sh
#
# 可选：
#   export NAME="深圳前海供应链有限公司"
#   export TREASURY=0x手续费收款地址（默认=部署者）
#
set -eo pipefail

cd "$(dirname "$0")/../contracts"

RPC="${RPC:-https://rpc-test.qday.info}"
CHAIN_ID=44005
TUSD8="0x456569838f1d43009A91ebA4263147Afd7233483"   # Aevum 官方测试稳定币（6 位小数）

if [ -z "${PK:-}" ]; then
  echo "ERROR: 请先 export PK=0x你的私钥"
  exit 1
fi

if [ -z "${MERCHANT:-}" ]; then
  echo "ERROR: 请先 export MERCHANT=0x商户收款地址"
  exit 1
fi

NAME="${NAME:-深圳前海供应链有限公司}"
FEE_BPS="${FEE_BPS:-50}"

# 显式推导地址，不放进嵌套的 ${...:-$(...)}，避开 bash 3.2 的解析问题
ADDR=$(cast wallet address --private-key "$PK")
if [ -z "$ADDR" ]; then
  echo "ERROR: 无法从私钥推导出地址，请检查 PK"
  exit 1
fi

PAYER="$ADDR"
if [ -z "${TREASURY:-}" ]; then
  TREASURY="$ADDR"
fi

extract() {
  sed -n 's/.*"deployedTo"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1
}

echo "==> 检查网络"
GOT_CHAIN=$(cast chain-id --rpc-url "$RPC")
if [ "$GOT_CHAIN" != "$CHAIN_ID" ]; then
  echo "ERROR: chainId 不匹配，期望 $CHAIN_ID，实际 $GOT_CHAIN"
  exit 1
fi
echo "    chainId  = $GOT_CHAIN"
echo "    base-fee = $(cast base-fee --rpc-url "$RPC") wei"

echo "==> 账户"
echo "    部署者 = $PAYER"
echo "    商户   = $MERCHANT"
echo "    余额   = $(cast balance "$PAYER" --rpc-url "$RPC" --ether) tQDAY"

echo "==> 1/2 部署 PayeeRegistry"
REGISTRY=$(forge create src/PayeeRegistry.sol:PayeeRegistry \
  --rpc-url "$RPC" --private-key "$PK" --broadcast --json | extract)
echo "    REGISTRY = $REGISTRY"

echo "==> 2/2 部署 InvoiceRouter"
ROUTER=$(forge create src/InvoiceRouter.sol:InvoiceRouter \
  --rpc-url "$RPC" --private-key "$PK" --broadcast --json \
  --constructor-args "$TUSD8" "$TREASURY" "$FEE_BPS" | extract)
echo "    ROUTER   = $ROUTER"

echo "==> 登记商户收款方"
cast send "$REGISTRY" "register(address,string)" "$MERCHANT" "$NAME" \
  --rpc-url "$RPC" --private-key "$PK" >/dev/null
echo "    $MERCHANT -> $NAME"

echo "==> 付款方授权 InvoiceRouter 扣 tUSD8"
cast send "$TUSD8" "approve(address,uint256)" "$ROUTER" 1000000000000 \
  --rpc-url "$RPC" --private-key "$PK" >/dev/null
echo "    已授权"

mkdir -p ../.local
cat > ../.local/addresses.env <<EOF
RPC=$RPC
CHAIN_ID=$CHAIN_ID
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

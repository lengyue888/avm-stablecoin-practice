#!/usr/bin/env bash
#
# 冒烟测试：把整条链路跑一遍
#   注册收款方 → CoP 核验 → 开票 → 支付 → 试算平衡
#
#   先启动后端（bash backend/run-local.sh），再执行：
#   bash scripts/smoke-test.sh
#
set -euo pipefail

cd "$(dirname "$0")/.."

for candidate in ".local/addresses.env" "contracts/.local/addresses.env"; do
  if [ -f "$candidate" ]; then
    set -a
    . "$candidate"
    set +a
    break
  fi
done

BASE="${BASE:-http://localhost:8080}"
M="${MERCHANT:-0x70997970C51812dc3A010C7d01b50e0d17dc79C8}"

echo "BASE = $BASE"
echo "MERCHANT = $M"
echo

echo "== 1. 注册收款方 =="
curl -s -X POST "$BASE/api/v1/payees" \
  -H 'Content-Type: application/json' \
  -d "{\"payout\":\"$M\",\"name\":\"深圳前海供应链有限公司\"}"
echo
echo

echo "== 2. CoP 核验：名称完全一致 =="
curl -s -X POST "$BASE/api/v1/payees/verify" \
  -H 'Content-Type: application/json' \
  -d "{\"address\":\"$M\",\"expectedName\":\"深圳前海供应链有限公司\"}"
echo
echo

echo "== 3. CoP 核验：一字之差（深圳 -> 深证）=="
curl -s -X POST "$BASE/api/v1/payees/verify" \
  -H 'Content-Type: application/json' \
  -d "{\"address\":\"$M\",\"expectedName\":\"深证前海供应链有限公司\"}"
echo
echo

echo "== 4. 开票（125.000000 tUSD8）=="
INVOICE_JSON=$(curl -s -X POST "$BASE/api/v1/invoices" \
  -H 'Content-Type: application/json' \
  -d "{\"merchantAddress\":\"$M\",\"amountDue\":125000000,\"memo\":\"服务器采购\"}")
echo "$INVOICE_JSON"
echo

INVOICE_ID=$(echo "$INVOICE_JSON" | sed -n 's/.*"invoiceId":"\([^"]*\)".*/\1/p')

if [ -z "$INVOICE_ID" ]; then
  echo "!! 没拿到 invoiceId，后面的支付跳过"
  exit 1
fi
echo

echo "== 5. 支付发票 $INVOICE_ID =="
curl -s -X POST "$BASE/api/v1/invoices/$INVOICE_ID/pay"
echo
echo

echo "== 6. 试算平衡 =="
curl -s "$BASE/api/v1/ledger/trial-balance"
echo
echo

echo "== 7. 账本分录 =="
curl -s "$BASE/api/v1/ledger/entries"
echo
echo

echo "== 8. 发票最终状态 =="
curl -s "$BASE/api/v1/invoices/$INVOICE_ID"
echo

echo "== 9. ���ˣ���ʱӦȫ��ƥ�䣬diff = 0��=="
curl -s -X POST "$BASE/api/v1/recon/run"
echo
echo

echo "== 10. ������죺ɾ�����һ���˱���¼������֧�����ڣ�=="
curl -s -X POST "$BASE/api/v1/demo/drop-last-ledger"
echo
echo

echo "== 11. �ٶ��ˣ�Ӧץ�� MISSING_IN_LEDGER��=="
curl -s -X POST "$BASE/api/v1/recon/run"
echo

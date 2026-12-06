#!/usr/bin/env bash
#
# 冒烟测试：把「注册收款方 → CoP 核验 → 开票」整条链路跑一遍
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
curl -s -X POST "$BASE/api/v1/invoices" \
  -H 'Content-Type: application/json' \
  -d "{\"merchantAddress\":\"$M\",\"amountDue\":125000000,\"memo\":\"服务器采购\"}"
echo
echo

echo "== 5. 发票列表 =="
curl -s "$BASE/api/v1/invoices"
echo

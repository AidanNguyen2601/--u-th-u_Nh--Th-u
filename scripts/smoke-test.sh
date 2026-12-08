#!/usr/bin/env bash
# Kiem thu nhanh API theo tung vai (can backend dang chay o $BASE). Can: curl, jq.
# Chay: bash scripts/smoke-test.sh
BASE=${BASE:-http://localhost:8080/api}
PW=${PW:-Siam@2026}
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); echo "  OK   $1"; }
bad()  { FAIL=$((FAIL+1)); echo "  FAIL $1"; }
check(){ if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (mong doi '$3', nhan '$2')"; fi; }

login() {  # $1 username -> in token
  local r t
  r=$(curl -s -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"username\":\"$1\",\"password\":\"$PW\"}")
  t=$(echo "$r" | jq -r '.mfaToken // empty')
  if [ -n "$t" ]; then
    r=$(curl -s -X POST "$BASE/auth/mfa/verify" -H 'Content-Type: application/json' -d "{\"mfaToken\":\"$t\",\"code\":\"123456\"}")
  fi
  echo "$r" | jq -r '.token'
}
get()  { curl -s "$BASE$2" -H "Authorization: Bearer $1"; }
code() { curl -s -o /dev/null -w '%{http_code}' "$BASE$2" -H "Authorization: Bearer $1"; }
post() { curl -s -X POST "$BASE$2" -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "$3"; }
postc(){ curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE$2" -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "$3"; }
put()  { curl -s -X PUT "$BASE$2" -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "$3"; }

Y=$(date +%Y)
echo "== Dang nhap"
NV=$(login nva); TB=$(login ttb); RD=$(login lvc); NM=$(login pvd); QC=$(login vtson); MH=$(login ptlan)
GD=$(login giamdoc); CT=$(login chutich); IT=$(login tcminh); HAI=$(login bdhai); HA=$(login dtha)
[ "$NV" != "null" ] && ok "NV dang nhap" || bad "NV dang nhap"
[ "$TB" != "null" ] && ok "Truong BDT dang nhap qua MFA" || bad "Truong BDT MFA"
check "Sai mat khau bi tu choi" "$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d '{"username":"nva","password":"sai"}')" "401"
check "Tai khoan bi khoa khong vao duoc" "$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/auth/login" -H 'Content-Type: application/json' -d "{\"username\":\"ntoanh\",\"password\":\"$PW\"}")" "401"

echo "== Lop 1: quyen theo chuc nang (menu, trang)"
check "Menu NV" "$(get $NV /auth/me | jq -c '.menu')" '["dashboard","tasks","bids","pr","library","reports"]'
check "Menu Quan tri IT" "$(get $IT /auth/me | jq -c '.menu')" '["tasks","admin"]'
check "IT khong vao danh sach goi" "$(code $IT /bids)" "403"
check "NV khong vao Quan tri" "$(code $NV /admin/users)" "403"
check "R&D khong vao Phe duyet" "$(code $RD /approvals)" "403"
check "IT vao Quan tri" "$(code $IT /admin/users)" "200"

echo "== Khu Gia / Hieu qua (nhay cam)"
B24="GT-$Y-024"
check "NV thay gia goi" "$(get $NV /bids/$B24 | jq -r '.price != null')" "true"
check "R&D khong thay gia (price an)" "$(get $RD /bids/$B24 | jq -r '.price == null and .estValue == null')" "true"
check "R&D: khu gia nam trong restricted" "$(get $RD /bids/$B24 | jq -r '.restricted | index("gdt3-gia") != null')" "true"
check "QA/QC khong sua duoc gia" "$(curl -s -o /dev/null -w '%{http_code}' -X PUT "$BASE/bids/$B24/price" -H "Authorization: Bearer $QC" -H 'Content-Type: application/json' -d '{"items":[]}')" "403"
check "NV (bdhai) thay hieu qua goi minh phu trach" "$(get $HAI /bids/$B24 | jq -r '.hq != null')" "true"
check "NV (nva) KHONG thay hieu qua goi nguoi khac (chi goi minh)" "$(get $NV /bids/$B24 | jq -r '.hq == null')" "true"
check "Giam doc thay hieu qua" "$(get $GD /bids/$B24 | jq -r '.hq.calc.levelLabel')" "Dưới ngưỡng"

echo "== Lop 2: vung du lieu"
ALL=$(get $NV /bids | jq 'length'); MINE=$(get $HAI /bids | jq 'length')
echo "  NV nva thay $ALL goi; bdhai (pham vi OWN) thay $MINE goi"
[ "$MINE" -lt "$ALL" ] && ok "Pham vi OWN thay it goi hon" || bad "Pham vi OWN"
check "bdhai khong mo duoc goi ngoai pham vi" "$(code $HAI /bids/GT-$Y-016)" "403"
HA_REG=$(get $HA /bids | jq -r '[.[].regionCode] | unique | join(",")')
echo "  Dang Thu Ha (loc vung A,B,C + goi minh tham gia) thay vung: $HA_REG"

echo "== Luong nghiep vu GĐT1 -> GĐT2"
NEW=$(post $NV /bids "{\"name\":\"Goi kiem thu tu dong\",\"productCode\":\"L44\",\"quantity\":10,\"investorCode\":\"CDT-A\",\"methodCode\":\"CHCT\",\"regionCode\":\"VN-A\",\"estValue\":800000000,\"submitDeadline\":\"$(date -d '+40 days' +%F)\"}")
NC=$(echo "$NEW" | jq -r '.code'); echo "  Tao goi $NC"
check "Goi moi o GĐT1, cho HSMT" "$(echo "$NEW" | jq -r '.subStatus')" "g1-moi"
check "Ke hoach sinh viec" "$(echo "$NEW" | jq -r '.plan.tasks | length > 20')" "true"
check "NV khong duoc quyet dinh tham gia" "$(echo "$NEW" | jq -r '[.actions[].code] | index("decide") == null')" "true"
post $NV /bids/$NC/actions/hsmt-received '{}' >/dev/null
R=$(post $NV /bids/$NC/actions/screening '{"answers":{"k1":true,"k2":true,"k3":true,"k4":true,"k5":true,"k6":true}}')
check "Danh gia so bo -> cho quyet dinh" "$(echo "$R" | jq -r '.subStatus')" "g1-quyet"
check "NV goi decide bi chan" "$(postc $NV /bids/$NC/actions/decide '{"participate":true}')" "403"
R=$(post $TB /bids/$NC/actions/decide '{"participate":true}')
check "Truong BDT quyet dinh tham gia -> GĐT2" "$(echo "$R" | jq -r '.stage')" "2"
post $NV /bids/$NC/actions/card-request '{"unit":"rd"}' >/dev/null
check "R&D thay viec cua minh" "$(get $RD /tasks/my | jq -r "[.turn[].bid.code] | index(\"$NC\") != null")" "true"
check "Nha may khong gui ket qua the R&D" "$(postc $NM /bids/$NC/actions/card-submit '{"unit":"rd","result":{"drawing":"x"}}')" "403"
R=$(post $RD /bids/$NC/actions/card-submit '{"unit":"rd","result":{"drawing":"BV-1","bom":[{"code":"A","name":"Ong","uom":"m","qty":10}]}}')
check "R&D gui ket qua -> cho chot" "$(echo "$R" | jq -r '.cards[0].status')" "CHO"

echo "== Duyet 4 cap"
B23="GT-$Y-023"
check "NV khong duyet duoc" "$(postc $NV /bids/$B23/actions/approve '{}')" "403"
R=$(post $GD /bids/$B23/actions/approve '{"comment":"Dong y"}')
check "Giam doc duyet cap 3 -> cho nop (goi 1-3 ty)" "$(echo "$R" | jq -r '.subStatus')" "g4-nop"
check "Chu tich thay goi cho duyet cap 4" "$(get $CT /approvals | jq -r "[.waiting[].bid.code] | index(\"$B24\") != null")" "true"

echo "== Lop 3: bao cao"
check "NV xem duoc Tong quan" "$(code $NV /reports/OVERVIEW)" "200"
check "NV khong xuat duoc (chi Xem)" "$(code $NV '/reports/OVERVIEW/export?format=xlsx')" "403"
check "R&D khong xem bao cao" "$(code $RD /reports/OVERVIEW)" "403"
check "Nha may xem Tai san xuat" "$(code $NM /reports/PRODUCTION_LOAD)" "200"
check "Mua hang xem PR_STATUS" "$(code $MH /reports/PR_STATUS)" "200"
check "QA/QC xem Ho so nang luc" "$(code $QC /reports/CAPABILITY_EXPIRY)" "200"
for F in xlsx pdf csv; do
  check "Giam doc xuat Chi tiet goi thau .$F" "$(code $GD "/reports/BID_GRID/export?format=$F")" "200"
done
check "Cot gia khong co trong luoi cua Nha may (khong lo ten)" "$(get $NM /reports/BID_GRID/columns 2>/dev/null | jq -r 'if type=="array" then ([.[].key] | index("bidPrice") == null) else "forbidden" end')" "forbidden"
# Bao cao chuan bo sung (V3)
for R in MONTHLY_ACTIVITY INVESTOR_SUMMARY REGION_PRODUCT DEADLINE_SCHEDULE; do
  for F in xlsx pdf csv; do
    check "Truong ban xuat $R .$F" "$(code $TB "/reports/$R/export?format=$F")" "200"
  done
done
check "NV xem Hoat dong theo thang" "$(code $NV /reports/MONTHLY_ACTIVITY)" "200"
check "NV khong xuat Hoat dong theo thang" "$(code $NV '/reports/MONTHLY_ACTIVITY/export?format=xlsx')" "403"
check "R&D xem Lich han nop" "$(code $RD /reports/DEADLINE_SCHEDULE)" "200"
check "R&D khong xem Tong hop chu dau tu" "$(code $RD /reports/INVESTOR_SUMMARY)" "403"
check "Nha may xem Vung nuoi, khong co cot gia tri" "$(get $NM /reports/REGION_PRODUCT | jq -r '[.sections[0].cols[].key] | index("value") == null')" "true"

echo "== Dashboard"
check "NV mo dashboard" "$(get $NV /dashboard | jq -r '.kpis.active | type')" "number"
check "Truong ban thay gia tri pipeline" "$(get $TB /dashboard | jq -r '.money and (.kpis.pipeline != null)')" "true"
check "Nha may khong thay so tien tren dashboard" "$(get $NM /dashboard | jq -r '.money == false and (.kpis | has("pipeline") | not)')" "true"
check "Dashboard co du 5 giai doan, 12 thang" "$(get $TB /dashboard | jq -r '"\(.byStage | length)/\(.monthly | length)"')" "5/12"
check "Quan tri IT khong mo dashboard" "$(code $IT /dashboard)" "403"

echo "== Quan tri: tao tai khoan, doi quyen"
U=$(post $IT /admin/users '{"username":"kt.test","fullName":"Kiem Thu","roleId":3,"departmentId":2}')
TMP=$(echo "$U" | jq -r '.temporaryPassword')
[ "$TMP" != "null" ] && ok "Tao tai khoan, co mat khau tam" || bad "Tao tai khoan: $U"
R=$(put $IT /admin/permissions '{"changes":[{"resource":"gdt3-gia","role":"rd","level":"VIEW"}]}')
check "Khong cap duoc quyen Gia cho R&D (o khoa)" "$(echo "$R" | jq -r '.status')" "400"
R=$(put $IT /admin/report-permissions '{"changes":[{"report":"WORKLOAD","role":"qc","level":"VIEW"}]}')
check "Cap quyen bao cao WORKLOAD cho QA/QC" "$(echo "$R" | jq -r '.changed')" "1"
check "QA/QC xem duoc WORKLOAD sau khi cap" "$(code $QC /reports/WORKLOAD)" "200"
check "Nhat ky ghi phan quyen" "$(get $IT '/admin/audit?kind=PERM' | jq -r '.total > 0')" "true"

echo
echo "Ket qua: $PASS dat, $FAIL loi"
[ $FAIL -eq 0 ]

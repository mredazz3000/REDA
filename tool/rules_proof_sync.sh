#!/usr/bin/env bash
# إثبات قواعد أمان Firestore على المشروع الحقيقي (reda-d71a6) بطلبات REST.
#
# بيجيب توكن مستخدمين مجهولين اتنين من Firebase Auth، وبعدين بيختبر:
#   - المستخدم يقرا ويكتب مستنده هو
#   - المستخدم التاني ياخد 403
#   - اللي مش مسجل ياخد 401
# كل سطر بيطبع العملية ورمز الحالة، والسكربت بيفشل لو أي حالة مش زي المتوقع.
set -u

API_KEY="${REDA_API_KEY:-AIzaSyDwQwOpO_qce_9XP2BWe6MY5yZPB93woJI}"
PROJECT="${REDA_PROJECT:-reda-d71a6}"
BASE="https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents"
FAILED=0

sign_up() {
  curl -s -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${API_KEY}" \
    -H 'Content-Type: application/json' -d '{"returnSecureToken":true}'
}

USER_A=$(sign_up)
USER_B=$(sign_up)
TOKEN_A=$(printf '%s' "$USER_A" | sed -n 's/.*"idToken": *"\([^"]*\)".*/\1/p')
TOKEN_B=$(printf '%s' "$USER_B" | sed -n 's/.*"idToken": *"\([^"]*\)".*/\1/p')
UID_A=$(printf '%s' "$USER_A" | sed -n 's/.*"localId": *"\([^"]*\)".*/\1/p')
UID_B=$(printf '%s' "$USER_B" | sed -n 's/.*"localId": *"\([^"]*\)".*/\1/p')

if [ -z "$TOKEN_A" ] || [ -z "$TOKEN_B" ]; then
  echo "FAIL: could not create the two anonymous test users"
  echo "$USER_A" | head -c 400
  exit 1
fi

check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    echo "PASS  $label -> $actual"
  else
    echo "FAIL  $label -> $actual (expected $expected)"
    FAILED=1
  fi
}

status_of() { echo "$1" | tail -n1; }

BODY_A='{"fields":{"lastRead":{"stringValue":"2:255"},"lastReadAt":{"integerValue":"1"},"uid":{"stringValue":"'"$UID_A"'"}}}'
BODY_B='{"fields":{"lastRead":{"stringValue":"18:10"},"lastReadAt":{"integerValue":"2"},"uid":{"stringValue":"'"$UID_B"'"}}}'

# 1) المستخدم أ بيكتب مستنده
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' -X PATCH \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}" \
  -H "Authorization: Bearer ${TOKEN_A}" -H 'Content-Type: application/json' -d "$BODY_A")
check "user A writes own sync doc" 200 "$CODE"

# 2) المستخدم أ بيقرا مستنده
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}" -H "Authorization: Bearer ${TOKEN_A}")
check "user A reads own sync doc" 200 "$CODE"

# 3) المستخدم ب بيقرا مستند أ
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}" -H "Authorization: Bearer ${TOKEN_B}")
check "user B reads user A's sync doc" 403 "$CODE"

# 4) المستخدم ب بيكتب في مستند أ
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' -X PATCH \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}" \
  -H "Authorization: Bearer ${TOKEN_B}" -H 'Content-Type: application/json' -d "$BODY_B")
check "user B writes user A's sync doc" 403 "$CODE"

# 5) المستخدم ب بيكتب في مستنده هو
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' -X PATCH \
  "${BASE}/users/${UID_B}/sync/quran?key=${API_KEY}" \
  -H "Authorization: Bearer ${TOKEN_B}" -H 'Content-Type: application/json' -d "$BODY_B")
check "user B writes own sync doc" 200 "$CODE"

# 6) المستخدم أ بيقرا مستند ب
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' \
  "${BASE}/users/${UID_B}/sync/quran?key=${API_KEY}" -H "Authorization: Bearer ${TOKEN_A}")
check "user A reads user B's sync doc" 403 "$CODE"

# 7) من غير تسجيل دخول
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}")
check "anonymous HTTP client reads a sync doc" 401 "$CODE"

# 8) اسم مستند مش في القايمة
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' -X PATCH \
  "${BASE}/users/${UID_A}/sync/passwords?key=${API_KEY}" \
  -H "Authorization: Bearer ${TOKEN_A}" -H 'Content-Type: application/json' -d "$BODY_A")
check "user A writes an unknown sync doc id" 403 "$CODE"

# 9) التنضيف: كل واحد بيمسح مستنده
CODE=$(curl -s -o /tmp/proof_body -w '%{http_code}' -X DELETE \
  "${BASE}/users/${UID_A}/sync/quran?key=${API_KEY}" -H "Authorization: Bearer ${TOKEN_A}")
check "user A deletes own sync doc" 200 "$CODE"

exit "$FAILED"

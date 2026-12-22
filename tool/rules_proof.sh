#!/usr/bin/env bash
# إثبات قواعد Firestore على المشروع الحقيقي، عن طريق REST مباشرة.
#
# ليه REST وليه مش اختبار عادي: القواعد بتتنفّذ على السيرفر، ومحاكاة محلية
# بتثبت إن الكود بيعمل إيه، مش إن السيرفر بيرفض. السكريبت ده بيسجّل ٣ مستخدمين
# مجهولين على المشروع الحقيقي (reda-d71a6) وبينفّذ العمليات فعلاً، وبيطبع
# كود الحالة الحقيقي لكل واحدة.
#
# التشغيل:  ./tool/rules_proof.sh
# الخروج بكود 1 لو أي فحص جه غير المتوقع.
#
# الأكواد المتوقعة: 200 = العملية تمت، 403 = القواعد رفضتها.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERVICES="$ROOT/android/app/google-services.json"
PROJECT="reda-d71a6"
BASE="https://firestore.googleapis.com/v1/projects/$PROJECT/databases/(default)/documents"

KEY=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['client'][0]['api_key'][0]['current_key'])" "$SERVICES")
RUN="rp$(date +%s)"
FAILED=0

pass() { printf '  \033[32mPASS\033[0m %-58s expected %s, got %s\n' "$1" "$2" "$3"; }
fail() {
  printf '  \033[31mFAIL\033[0m %-58s expected %s, got %s\n' "$1" "$2" "$3"
  FAILED=$((FAILED + 1))
  # جسم الرد بيقول السبب الحقيقي: رفض قواعد ولا طلب غلط.
  [ -s /tmp/rp_body.json ] && sed -n 's/^ *"message": *//p' /tmp/rp_body.json | head -1 | sed 's/^/       ↳ /'
  return 0
}

expect() { # name expected actual
  if [ "$2" = "$3" ]; then pass "$1" "$2" "$3"; else fail "$1" "$2" "$3"; fi
}

# مستخدم مجهول جديد، وبيرجع الـidToken بتاعه.
signup() {
  curl -s -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" \
    -H 'Content-Type: application/json' -d '{"returnSecureToken":true}' \
    | python3 -c 'import json,sys;print(json.load(sys.stdin)["idToken"])'
}

uid_of() {
  python3 -c 'import json,sys,base64
tok=sys.argv[1].split(".")[1]
tok+="="*(-len(tok)%4)
print(json.loads(base64.urlsafe_b64decode(tok))["user_id"])' "$1"
}

# طلب على مستند: method, path, token, [body] — بيطبع كود الحالة.
doc() {
  local method=$1 path=$2 token=$3 body=${4:-}
  if [ -n "$body" ]; then
    curl -s -o /tmp/rp_body.json -w '%{http_code}' -X "$method" "$BASE/$path" \
      -H "Authorization: Bearer $token" -H 'Content-Type: application/json' -d "{\"fields\":$body}"
  else
    curl -s -o /tmp/rp_body.json -w '%{http_code}' -X "$method" "$BASE/$path" \
      -H "Authorization: Bearer $token"
  fi
}

# إنشاء مستند بوقت سيرفر (زي FieldValue.serverTimestamp في التطبيق).
# القواعد بتشترط createdAt == request.time، والقيمة دي بتيجي من الـtransform بس.
commit_create() {
  local path=$1 token=$2 body=$3
  curl -s -o /tmp/rp_body.json -w '%{http_code}' -X POST "$BASE:commit" \
    -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
    -d "{\"writes\":[{\"update\":{\"name\":\"projects/$PROJECT/databases/(default)/documents/$path\",\"fields\":$body},\"currentDocument\":{\"exists\":false}},{\"transform\":{\"document\":\"projects/$PROJECT/databases/(default)/documents/$path\",\"fieldTransforms\":[{\"fieldPath\":\"createdAt\",\"setToServerValue\":\"REQUEST_TIME\"}]}}]}"
}

circle_body() { printf '{"name":{"stringValue":"%s"},"createdBy":{"stringValue":"%s"}}' "$1" "$2"; }
member_body() { printf '{"uid":{"stringValue":"%s"},"name":{"stringValue":"%s"},"code":{"stringValue":"%s"}}' "$1" "$2" "$3"; }
juz_body() { printf '{"number":{"integerValue":"%s"},"ownerUid":{"stringValue":"%s"},"ownerName":{"stringValue":"%s"},"state":{"stringValue":"reading"}}' "$1" "$2" "$3"; }
code_body() { printf '{"code":{"stringValue":"%s"},"circleId":{"stringValue":"%s"},"createdBy":{"stringValue":"%s"}}' "$1" "$2" "$3"; }
index_body() { printf '{"circleId":{"stringValue":"%s"},"name":{"stringValue":"%s"}}' "$1" "$2"; }

echo "قواعد Firestore على المشروع $PROJECT — دورة كاملة بـ REST"
echo

OWNER_TOKEN=$(signup); MEMBER_TOKEN=$(signup); OUTSIDER_TOKEN=$(signup)
OWNER=$(uid_of "$OWNER_TOKEN"); MEMBER=$(uid_of "$MEMBER_TOKEN"); OUTSIDER=$(uid_of "$OUTSIDER_TOKEN")
CIRCLE="c-$RUN"
# كود الدعوة لازم ٦ حروف من المجموعة المسموحة (من غير I وO و0 و1).
CODE=$(python3 -c "import random;print(''.join(random.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(6)))")

echo "الحلقة: $CIRCLE · كود الدعوة: $CODE"
echo

echo "١) التأسيس (المسموح في القواعد الحالية)"
expect "صاحب الحلقة ينشئ حلقة" 200 "$(commit_create "circles/$CIRCLE" "$OWNER_TOKEN" "$(circle_body "ختمة إثبات" "$OWNER")")"
expect "صاحب الحلقة ينشئ كود دعوة" 200 "$(doc PATCH "inviteCodes/$CODE" "$OWNER_TOKEN" "$(code_body "$CODE" "$CIRCLE" "$OWNER")")"
expect "صاحب الحلقة ينضم لحلقته" 200 "$(doc PATCH "circles/$CIRCLE/members/$OWNER" "$OWNER_TOKEN" "$(member_body "$OWNER" "صاحب الحلقة" "$CODE")")"
expect "عضو ينضم بكود الدعوة" 200 "$(doc PATCH "circles/$CIRCLE/members/$MEMBER" "$MEMBER_TOKEN" "$(member_body "$MEMBER" "عضو" "$CODE")")"
expect "العضو يحجز الجزء ٥" 200 "$(doc PATCH "circles/$CIRCLE/juz/5" "$MEMBER_TOKEN" "$(juz_body 5 "$MEMBER" "عضو")")"
expect "العضو يكتب سجله في حلقاتي" 200 "$(doc PATCH "users/$MEMBER/circles/$CIRCLE" "$MEMBER_TOKEN" "$(index_body "$CIRCLE" "ختمة إثبات")")"
expect "صاحب الحلقة يكتب سجله في حلقاتي" 200 "$(doc PATCH "users/$OWNER/circles/$CIRCLE" "$OWNER_TOKEN" "$(index_body "$CIRCLE" "ختمة إثبات")")"
echo

echo "٢) القراءة محصورة على الأعضاء"
expect "العضو يقرأ الحلقة" 200 "$(doc GET "circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "العضو يقرأ الجزء المحجوز" 200 "$(doc GET "circles/$CIRCLE/juz/5" "$MEMBER_TOKEN")"
expect "غريب يقرأ الحلقة" 403 "$(doc GET "circles/$CIRCLE" "$OUTSIDER_TOKEN")"
expect "غريب يقرأ الجزء" 403 "$(doc GET "circles/$CIRCLE/juz/5" "$OUTSIDER_TOKEN")"
expect "غريب يحجز جزء" 403 "$(doc PATCH "circles/$CIRCLE/juz/6" "$OUTSIDER_TOKEN" "$(juz_body 6 "$OUTSIDER" "غريب")")"
echo

echo "٣) الحذف: صاحب الحلقة بس"
expect "عضو عادي يحذف الحلقة" 403 "$(doc DELETE "circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "غريب يحذف الحلقة" 403 "$(doc DELETE "circles/$CIRCLE" "$OUTSIDER_TOKEN")"
expect "صاحب الحلقة يعدّل الحلقة" 403 "$(doc PATCH "circles/$CIRCLE" "$OWNER_TOKEN" "$(circle_body "اسم جديد" "$OWNER")")"
echo

echo "٤) شيل عضو: صاحب الحلقة بس، والمشيل بيفقد القراءة"
expect "عضو تاني ينضم" 200 "$(doc PATCH "circles/$CIRCLE/members/$OUTSIDER" "$OUTSIDER_TOKEN" "$(member_body "$OUTSIDER" "عضو تاني" "$CODE")")"
expect "العضو التاني يحجز الجزء ٧" 200 "$(doc PATCH "circles/$CIRCLE/juz/7" "$OUTSIDER_TOKEN" "$(juz_body 7 "$OUTSIDER" "عضو تاني")")"
expect "العضو التاني يقرأ الجزء ٧ قبل الشيل" 200 "$(doc GET "circles/$CIRCLE/juz/7" "$OUTSIDER_TOKEN")"
expect "عضو عادي يشيل عضو تاني" 403 "$(doc DELETE "circles/$CIRCLE/members/$OUTSIDER" "$MEMBER_TOKEN")"
expect "صاحب الحلقة يشيل حجز العضو التاني" 200 "$(doc DELETE "circles/$CIRCLE/juz/7" "$OWNER_TOKEN")"
expect "صاحب الحلقة يشيل سجل العضو التاني" 200 "$(doc DELETE "users/$OUTSIDER/circles/$CIRCLE" "$OWNER_TOKEN")"
expect "صاحب الحلقة يشيل عضوية العضو التاني" 200 "$(doc DELETE "circles/$CIRCLE/members/$OUTSIDER" "$OWNER_TOKEN")"
expect "المشيل يقرأ الجزء بعد الشيل" 403 "$(doc GET "circles/$CIRCLE/juz/7" "$OUTSIDER_TOKEN")"
expect "المشيل يقرأ الحلقة بعد الشيل" 403 "$(doc GET "circles/$CIRCLE" "$OUTSIDER_TOKEN")"
expect "المشيل يحجز جزء جديد بعد الشيل" 403 "$(doc PATCH "circles/$CIRCLE/juz/9" "$OUTSIDER_TOKEN" "$(juz_body 9 "$OUTSIDER" "عضو تاني")")"
echo

echo "٥) الخروج: العضو بنفسه"
expect "صاحب الحلقة يخرج من حلقته" 403 "$(doc DELETE "circles/$CIRCLE/members/$OWNER" "$OWNER_TOKEN")"
expect "غريب يشيل عضوية عضو" 403 "$(doc DELETE "circles/$CIRCLE/members/$MEMBER" "$OUTSIDER_TOKEN")"
expect "عضو عادي يشيل عضوية عضو تاني" 403 "$(doc DELETE "circles/$CIRCLE/members/$OWNER" "$MEMBER_TOKEN")"
expect "العضو يفك حجزه" 200 "$(doc DELETE "circles/$CIRCLE/juz/5" "$MEMBER_TOKEN")"
expect "العضو يشيل سجله من حلقاتي" 200 "$(doc DELETE "users/$MEMBER/circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "العضو يشيل عضويته (خروج)" 200 "$(doc DELETE "circles/$CIRCLE/members/$MEMBER" "$MEMBER_TOKEN")"
expect "اللي خرج يقرأ الحلقة" 403 "$(doc GET "circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "اللي خرج يشيل عضوية حد تاني" 403 "$(doc DELETE "circles/$CIRCLE/members/$OWNER" "$MEMBER_TOKEN")"
echo

echo "٦) كود الدعوة بيتشال مع الحلقة"
expect "عضو عادي يشيل كود الدعوة" 403 "$(doc DELETE "inviteCodes/$CODE" "$MEMBER_TOKEN")"
expect "صاحب الحلقة يشيل كود الدعوة" 200 "$(doc DELETE "inviteCodes/$CODE" "$OWNER_TOKEN")"
echo

echo "٧) حذف الحلقة بالكامل (صاحبها)"
expect "صاحب الحلقة يحذف حلقته" 200 "$(doc DELETE "circles/$CIRCLE" "$OWNER_TOKEN")"
expect "صاحب الحلقة يقرأ الحلقة بعد الحذف" 403 "$(doc GET "circles/$CIRCLE" "$OWNER_TOKEN")"

# لو أي فحص فشل قبل الحذف، المستندات بتفضل في المشروع باسم بيبدأ بـ c-rp.
# ده متوقع: مفيش مستخدم عنده صلاحية يمسح مستند مش بتاعه، وده بالظبط اللي بنثبته.
echo
if [ "$FAILED" -eq 0 ]; then
  echo "كل الفحوصات عدّت."
  exit 0
fi
echo "فيه $FAILED فحص جه غير المتوقع."
exit 1

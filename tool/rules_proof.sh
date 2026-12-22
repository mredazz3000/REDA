#!/usr/bin/env bash
# إثبات قواعد Firestore على المشروع الحقيقي، عن طريق REST مباشرة.
#
# ليه REST وليه مش اختبار عادي: القواعد بتتنفّذ على السيرفر، ومحاكاة محلية
# بتثبت إن الكود بيعمل إيه، مش إن السيرفر بيرفض. السكريبت ده بيسجّل مستخدمين
# مجهولين على المشروع الحقيقي (reda-d71a6) وبينفّذ العمليات فعلاً، وبيطبع
# كود الحالة الحقيقي لكل واحدة.
#
# التشغيل:  ./tool/rules_proof.sh
# الخروج بكود 1 لو أي فحص جه غير المتوقع.
#
# الأكواد المتوقعة: 200 = العملية تمت، 403 = القواعد رفضتها، 404 = المستند مش موجود.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERVICES="$ROOT/android/app/google-services.json"
PROJECT="reda-d71a6"
BASE="https://firestore.googleapis.com/v1/projects/$PROJECT/databases/(default)/documents"

KEY=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['client'][0]['api_key'][0]['current_key'])" "$SERVICES")
RUN="rp$(date +%s)"
FAILED=0

pass() { printf '  \033[32mPASS\033[0m %-62s expected %s, got %s\n' "$1" "$2" "$3"; }
fail() {
  printf '  \033[31mFAIL\033[0m %-62s expected %s, got %s\n' "$1" "$2" "$3"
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

docname() { echo "projects/$PROJECT/databases/(default)/documents/$1"; }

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
    -d "{\"writes\":[{\"update\":{\"name\":\"$(docname "$path")\",\"fields\":$body},\"currentDocument\":{\"exists\":false}},{\"transform\":{\"document\":\"$(docname "$path")\",\"fieldTransforms\":[{\"fieldPath\":\"createdAt\",\"setToServerValue\":\"REQUEST_TIME\"}]}}]}"
}

# دفعة كتابات (معاملة): token, writes-json
commit() {
  curl -s -o /tmp/rp_body.json -w '%{http_code}' -X POST "$BASE:commit" \
    -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "{\"writes\":$2}"
}

# تعديل جزئي: بس الحقول المذكورة، فالباقي بيفضل زي ما هو.
# updateMask بيتكتب جنب update في نفس الكتابة، مش جواه.
w_upd() { # path fieldsJson fieldPathsJson
  printf '{"update":{"name":"%s","fields":%s},"updateMask":{"fieldPaths":%s},"currentDocument":{"exists":true}}' \
    "$(docname "$1")" "$2" "$3"
}
w_new() { printf '{"update":{"name":"%s","fields":%s},"currentDocument":{"exists":false}}' "$(docname "$1")" "$2"; }
w_del() { printf '{"delete":"%s","currentDocument":{"exists":true}}' "$(docname "$1")"; }

circle_body() { printf '{"name":{"stringValue":"%s"},"createdBy":{"stringValue":"%s"},"visibility":{"stringValue":"%s"},"round":{"integerValue":"%s"},"khatmaCount":{"integerValue":"%s"},"doneCount":{"integerValue":"%s"}}' "$1" "$2" "$3" "$4" "$5" "$6"; }
open_body() { printf '{"circleId":{"stringValue":"%s"},"name":{"stringValue":"%s"},"visibility":{"stringValue":"public"},"round":{"integerValue":"%s"},"done":{"integerValue":"%s"},"khatmaCount":{"integerValue":"%s"}}' "$1" "$2" "$3" "$4" "$5"; }
member_body() { printf '{"uid":{"stringValue":"%s"},"name":{"stringValue":"%s"},"code":{"stringValue":"%s"}}' "$1" "$2" "$3"; }
member_open_body() { printf '{"uid":{"stringValue":"%s"},"name":{"stringValue":"%s"}}' "$1" "$2"; }
juz_body() { printf '{"number":{"integerValue":"%s"},"round":{"integerValue":"%s"},"ownerUid":{"stringValue":"%s"},"ownerName":{"stringValue":"%s"},"state":{"stringValue":"reading"}}' "$1" "$2" "$3" "$4"; }
code_body() { printf '{"code":{"stringValue":"%s"},"circleId":{"stringValue":"%s"},"createdBy":{"stringValue":"%s"}}' "$1" "$2" "$3"; }
index_body() { printf '{"circleId":{"stringValue":"%s"},"name":{"stringValue":"%s"}}' "$1" "$2"; }
counters_body() { printf '{"doneCount":{"integerValue":"%s"},"round":{"integerValue":"%s"},"khatmaCount":{"integerValue":"%s"},"lastJuz":{"stringValue":"%s"}}' "$1" "$2" "$3" "$4"; }
juz_done_body() { printf '{"state":{"stringValue":"done"}}'; }
done_mask='["state"]'
counters_mask='["doneCount","round","khatmaCount","lastJuz"]'

echo "قواعد Firestore على المشروع $PROJECT — دورة كاملة بـ REST"
echo

OWNER_TOKEN=$(signup); MEMBER_TOKEN=$(signup); OUTSIDER_TOKEN=$(signup)
STRANGER_TOKEN=$(signup)
OWNER=$(uid_of "$OWNER_TOKEN"); MEMBER=$(uid_of "$MEMBER_TOKEN")
OUTSIDER=$(uid_of "$OUTSIDER_TOKEN"); STRANGER=$(uid_of "$STRANGER_TOKEN")
CIRCLE="c-$RUN"; PUB="p-$RUN"
# كود الدعوة لازم ٦ حروف من المجموعة المسموحة (من غير I وO و0 و1).
CODE=$(python3 -c "import random;print(''.join(random.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(6)))")
CODE2=$(python3 -c "import random;print(''.join(random.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(6)))")

echo "الختمة الخاصة: $CIRCLE · كودها: $CODE"
echo "الختمة العامة: $PUB · كودها: $CODE2"
echo

echo "١) التأسيس"
expect "صاحب الختمة ينشئ ختمة خاصة" 200 "$(commit_create "circles/$CIRCLE" "$OWNER_TOKEN" "$(circle_body "ختمة إثبات" "$OWNER" private 1 0 0)")"
expect "صاحب الختمة ينشئ كود دعوة" 200 "$(doc PATCH "inviteCodes/$CODE" "$OWNER_TOKEN" "$(code_body "$CODE" "$CIRCLE" "$OWNER")")"
expect "صاحب الختمة ينضم لختمته" 200 "$(doc PATCH "circles/$CIRCLE/members/$OWNER" "$OWNER_TOKEN" "$(member_body "$OWNER" "صاحب الختمة" "$CODE")")"
expect "عضو ينضم بكود الدعوة" 200 "$(doc PATCH "circles/$CIRCLE/members/$MEMBER" "$MEMBER_TOKEN" "$(member_body "$MEMBER" "عضو" "$CODE")")"
expect "العضو يحجز الجزء ٥" 200 "$(doc PATCH "circles/$CIRCLE/juz/1-5" "$MEMBER_TOKEN" "$(juz_body 5 1 "$MEMBER" "عضو")")"
expect "العضو يكتب سجله في ختماتي" 200 "$(doc PATCH "users/$MEMBER/circles/$CIRCLE" "$MEMBER_TOKEN" "$(index_body "$CIRCLE" "ختمة إثبات")")"
expect "صاحب الختمة يكتب سجله في ختماتي" 200 "$(doc PATCH "users/$OWNER/circles/$CIRCLE" "$OWNER_TOKEN" "$(index_body "$CIRCLE" "ختمة إثبات")")"
echo

echo "٢) القراءة محصورة على الأعضاء — الختمة الخاصة مش ظاهرة لحد"
expect "العضو يقرأ الختمة" 200 "$(doc GET "circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "العضو يقرأ الجزء المحجوز" 200 "$(doc GET "circles/$CIRCLE/juz/1-5" "$MEMBER_TOKEN")"
expect "غريب يقرأ الختمة" 403 "$(doc GET "circles/$CIRCLE" "$OUTSIDER_TOKEN")"
expect "غريب يقرأ الجزء" 403 "$(doc GET "circles/$CIRCLE/juz/1-5" "$OUTSIDER_TOKEN")"
expect "غريب يحجز جزء" 403 "$(doc PATCH "circles/$CIRCLE/juz/1-6" "$OUTSIDER_TOKEN" "$(juz_body 6 1 "$OUTSIDER" "غريب")")"
expect "غريب يقرأ مستند الظهور بتاع ختمة خاصة" 403 "$(doc GET "publicCircles/$CIRCLE" "$OUTSIDER_TOKEN")"
expect "غريب ينضم لختمة خاصة من غير كود" 403 "$(doc PATCH "circles/$CIRCLE/members/$OUTSIDER" "$OUTSIDER_TOKEN" "$(member_open_body "$OUTSIDER" "غريب")")"
echo

echo "٣) الختمة العامة: الظهور للكل من غير بيانات الأعضاء"
expect "صاحب الختمة ينشئ ختمة عامة" 200 "$(commit_create "circles/$PUB" "$OWNER_TOKEN" "$(circle_body "ختمة عامة" "$OWNER" public 1 0 0)")"
expect "صاحب الختمة ينشئ كودها" 200 "$(doc PATCH "inviteCodes/$CODE2" "$OWNER_TOKEN" "$(code_body "$CODE2" "$PUB" "$OWNER")")"
expect "صاحب الختمة ينضم لختمته العامة" 200 "$(doc PATCH "circles/$PUB/members/$OWNER" "$OWNER_TOKEN" "$(member_body "$OWNER" "صاحب الختمة" "$CODE2")")"
expect "صاحب الختمة ينشر مستند الظهور" 200 "$(doc PATCH "publicCircles/$PUB" "$OWNER_TOKEN" "$(open_body "$PUB" "ختمة عامة" 1 0 0)")"
expect "غريب يقرأ مستند الظهور" 200 "$(doc GET "publicCircles/$PUB" "$OUTSIDER_TOKEN")"
if grep -q 'createdBy\|"members"\|code' /tmp/rp_body.json; then
  fail "مستند الظهور فيه بيانات زيادة (صاحب أو أعضاء أو كود)" "الحقول العامة بس" "فيه حقول زيادة"
else
  pass "مستند الظهور فيه الاسم والعدد والتقدّم بس" "الحقول العامة بس" "الحقول العامة بس"
fi
expect "غريب يقرأ الختمة نفسها" 403 "$(doc GET "circles/$PUB" "$OUTSIDER_TOKEN")"
expect "غريب يقرأ أعضاء الختمة العامة" 403 "$(doc GET "circles/$PUB/members/$OWNER" "$OUTSIDER_TOKEN")"
expect "غريب ينضم لختمة عامة من غير كود" 200 "$(doc PATCH "circles/$PUB/members/$OUTSIDER" "$OUTSIDER_TOKEN" "$(member_open_body "$OUTSIDER" "غريب")")"
expect "غريب يكتب سجله بعد الانضمام" 200 "$(doc PATCH "users/$OUTSIDER/circles/$PUB" "$OUTSIDER_TOKEN" "$(index_body "$PUB" "ختمة عامة")")"
expect "اللي مش عضو ينشر مستند ظهور" 403 "$(doc PATCH "publicCircles/$PUB" "$STRANGER_TOKEN" "$(open_body "$PUB" "ختمة عامة" 1 0 0)")"
echo

echo "٤) أرقام الظهور لازم تطابق الختمة — مفيش عدد ختمات كدب"
expect "عضو يكتب عدد ختمات مش حقيقي في الظهور" 403 "$(doc PATCH "publicCircles/$PUB" "$OUTSIDER_TOKEN" "$(open_body "$PUB" "ختمة عامة" 1 0 9)")"
expect "عضو يغيّر اسم الظهور" 403 "$(doc PATCH "publicCircles/$PUB" "$OUTSIDER_TOKEN" "$(open_body "$PUB" "اسم تاني" 1 0 0)")"
expect "عضو يعكس أرقام الختمة زي ما هي" 200 "$(doc PATCH "publicCircles/$PUB" "$OUTSIDER_TOKEN" "$(open_body "$PUB" "ختمة عامة" 1 0 0)")"
echo

echo "٥) عدد الختمات مربوط بالأجزاء الحقيقية"
expect "العضو يحجز الجزء ١ في الختمة العامة" 200 "$(doc PATCH "circles/$PUB/juz/1-1" "$OUTSIDER_TOKEN" "$(juz_body 1 1 "$OUTSIDER" "غريب")")"
expect "جزء يتعلّم مكتمل من غير ما عدّاد الختمة يتحرك" 403 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB/juz/1-1" "$(juz_done_body)" "$done_mask")]")"
expect "عدّاد يزيد من غير ما جزء يتعلّم مكتمل" 403 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB" "$(counters_body 1 1 0 1-1)" "$counters_mask")]")"
expect "جزء مكتمل وعدّاد يزيد معاه في نفس العملية" 200 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB/juz/1-1" "$(juz_done_body)" "$done_mask"),$(w_upd "circles/$PUB" "$(counters_body 1 1 0 1-1)" "$counters_mask"),$(w_upd "publicCircles/$PUB" '{"done":{"integerValue":"1"}}' '["done"]')]")"
expect "عدد ختمات يزيد من غير ما الـ٣٠ يخلصوا" 403 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB" '{"khatmaCount":{"integerValue":"1"},"doneCount":{"integerValue":"0"},"round":{"integerValue":"2"}}' '["khatmaCount","doneCount","round"]')]")"

for i in $(seq 2 29); do
  doc PATCH "circles/$PUB/juz/1-$i" "$OUTSIDER_TOKEN" "$(juz_body "$i" 1 "$OUTSIDER" "غريب")" >/dev/null
  commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB/juz/1-$i" "$(juz_done_body)" "$done_mask"),$(w_upd "circles/$PUB" "$(counters_body "$i" 1 0 "1-$i")" "$counters_mask"),$(w_upd "publicCircles/$PUB" "{\"done\":{\"integerValue\":\"$i\"}}" '["done"]')]" >/dev/null
done
expect "٢٩ جزء خلصوا: العدّاد ٢٩" 200 "$(doc GET "circles/$PUB" "$OUTSIDER_TOKEN")"
donecount=$(python3 -c 'import json;d=json.load(open("/tmp/rp_body.json"))["fields"];print(d["doneCount"]["integerValue"])')
expect "تقدّم الجولة الحالية ٢٩ من ٣٠" 29 "$donecount"

expect "العضو يحجز الجزء ٣٠" 200 "$(doc PATCH "circles/$PUB/juz/1-30" "$OUTSIDER_TOKEN" "$(juz_body 30 1 "$OUTSIDER" "غريب")")"
expect "الجزء ٣٠ يخلص: الختمة تتحسب وجولة جديدة تبدأ" 200 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB/juz/1-30" "$(juz_done_body)" "$done_mask"),$(w_upd "circles/$PUB" "$(counters_body 0 2 1 1-30)" "$counters_mask"),$(w_upd "publicCircles/$PUB" '{"done":{"integerValue":"0"},"round":{"integerValue":"2"},"khatmaCount":{"integerValue":"1"}}' '["done","round","khatmaCount"]')]")"
expect "الختمة نفسها: عدد الختمات ١" 200 "$(doc GET "circles/$PUB" "$OUTSIDER_TOKEN")"
khatmas=$(python3 -c 'import json;d=json.load(open("/tmp/rp_body.json"))["fields"];print(d["khatmaCount"]["integerValue"],d["round"]["integerValue"],d["doneCount"]["integerValue"])')
expect "الختمة نفسها: ختمة واحدة، جولة ٢، تقدّم صفر" "1 2 0" "$khatmas"
expect "مستند الظهور بيقول نفس الكلام" 200 "$(doc GET "publicCircles/$PUB" "$STRANGER_TOKEN")"
opencounts=$(python3 -c 'import json;d=json.load(open("/tmp/rp_body.json"))["fields"];print(d["khatmaCount"]["integerValue"],d["round"]["integerValue"],d["done"]["integerValue"])')
expect "الظهور: ختمة واحدة، جولة ٢، تقدّم صفر" "1 2 0" "$opencounts"
expect "جولة جديدة: حجز الجزء ١ بيتقبل" 200 "$(doc PATCH "circles/$PUB/juz/2-1" "$OUTSIDER_TOKEN" "$(juz_body 1 2 "$OUTSIDER" "غريب")")"
expect "حجز في جولة قديمة مرفوض" 403 "$(doc PATCH "circles/$PUB/juz/1-2" "$OUTSIDER_TOKEN" "$(juz_body 2 1 "$OUTSIDER" "غريب")")"
echo

echo "٦) الرؤية: القفل لازم يمسح الظهور، والفتح لازم ينشره"
expect "صاحب الختمة يقفلها من غير ما يمسح الظهور" 403 "$(commit "$OWNER_TOKEN" "[$(w_upd "circles/$PUB" '{"visibility":{"stringValue":"private"}}' '["visibility"]')]")"
expect "عضو عادي يفتح ختمة مش بتاعته" 403 "$(commit "$OUTSIDER_TOKEN" "[$(w_upd "circles/$PUB" '{"visibility":{"stringValue":"private"}}' '["visibility"]'),$(w_del "publicCircles/$PUB")]")"
expect "عضو عادي يمسح مستند الظهور" 403 "$(commit "$OUTSIDER_TOKEN" "[$(w_del "publicCircles/$PUB")]")"
expect "صاحب الختمة يقفلها ويمسح الظهور معاها" 200 "$(commit "$OWNER_TOKEN" "[$(w_upd "circles/$PUB" '{"visibility":{"stringValue":"private"}}' '["visibility"]'),$(w_del "publicCircles/$PUB")]")"
expect "بعد القفل: غريب يقرأ الظهور" 403 "$(doc GET "publicCircles/$PUB" "$STRANGER_TOKEN")"
expect "بعد القفل: غريب ينضم من غير كود" 403 "$(doc PATCH "circles/$PUB/members/$STRANGER" "$STRANGER_TOKEN" "$(member_open_body "$STRANGER" "غريب")")"
expect "صاحب الختمة يفتحها تاني وينشر الظهور" 200 "$(commit "$OWNER_TOKEN" "[$(w_upd "circles/$PUB" '{"visibility":{"stringValue":"public"}}' '["visibility"]'),$(w_new "publicCircles/$PUB" "$(open_body "$PUB" "ختمة عامة" 2 0 1)")]")"
expect "بعد الفتح: غريب يقرأ الظهور" 200 "$(doc GET "publicCircles/$PUB" "$STRANGER_TOKEN")"
expect "بعد الفتح: غريب ينضم من غير كود" 200 "$(doc PATCH "circles/$PUB/members/$STRANGER" "$STRANGER_TOKEN" "$(member_open_body "$STRANGER" "غريب")")"
echo

echo "٧) صاحب الختمة مش بيخرج، ومحدش بيشيله"
expect "صاحب الختمة يخرج من ختمته" 403 "$(doc DELETE "circles/$PUB/members/$OWNER" "$OWNER_TOKEN")"
expect "عضو يشيل صاحب الختمة" 403 "$(doc DELETE "circles/$PUB/members/$OWNER" "$OUTSIDER_TOKEN")"
expect "عضو يحذف الختمة" 403 "$(doc DELETE "circles/$PUB" "$OUTSIDER_TOKEN")"
echo

echo "٨) حذف ختمة عامة: الظهور بيتشال معاها، ومفيش مستند يتيم"
expect "صاحب الختمة يمسح الظهور" 200 "$(doc DELETE "publicCircles/$PUB" "$OWNER_TOKEN")"
expect "صاحب الختمة يحذف ختمته" 200 "$(doc DELETE "circles/$PUB" "$OWNER_TOKEN")"
expect "بعد الحذف: الظهور مش موجود" 403 "$(doc GET "publicCircles/$PUB" "$STRANGER_TOKEN")"
expect "بعد الحذف: العضو يقرأ الختمة" 404 "$(doc GET "circles/$PUB" "$OUTSIDER_TOKEN")"
echo

echo "٩) الختمة الخاصة: الخروج والحذف زي الأول"
expect "صاحب الختمة يخرج من ختمته الخاصة" 403 "$(doc DELETE "circles/$CIRCLE/members/$OWNER" "$OWNER_TOKEN")"
expect "عضو عادي يشيل عضوية عضو تاني" 403 "$(doc DELETE "circles/$CIRCLE/members/$MEMBER" "$OUTSIDER_TOKEN")"
expect "العضو يفك حجزه" 200 "$(doc DELETE "circles/$CIRCLE/juz/1-5" "$MEMBER_TOKEN")"
expect "العضو يشيل سجله من ختماتي" 200 "$(doc DELETE "users/$MEMBER/circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "العضو يشيل عضويته (خروج)" 200 "$(doc DELETE "circles/$CIRCLE/members/$MEMBER" "$MEMBER_TOKEN")"
expect "اللي خرج يقرأ الختمة" 403 "$(doc GET "circles/$CIRCLE" "$MEMBER_TOKEN")"
expect "عضو عادي يشيل كود الدعوة" 403 "$(doc DELETE "inviteCodes/$CODE" "$MEMBER_TOKEN")"
expect "صاحب الختمة يشيل كود الدعوة" 200 "$(doc DELETE "inviteCodes/$CODE" "$OWNER_TOKEN")"
expect "صاحب الختمة يحذف ختمته" 200 "$(doc DELETE "circles/$CIRCLE" "$OWNER_TOKEN")"
echo

echo "١٠) من غير تسجيل دخول"
expect "زائر يقرأ مستند ظهور" 403 "$(curl -s -o /tmp/rp_body.json -w '%{http_code}' "$BASE/publicCircles/$PUB")"
expect "زائر يقرأ ختمة" 403 "$(curl -s -o /tmp/rp_body.json -w '%{http_code}' "$BASE/circles/$CIRCLE")"

# لو أي فحص فشل قبل الحذف، المستندات بتفضل في المشروع باسم بيبدأ بـ c-rp أو p-rp.
# ده متوقع: مفيش مستخدم عنده صلاحية يمسح مستند مش بتاعه، وده بالظبط اللي بنثبته.
echo
if [ "$FAILED" -eq 0 ]; then
  echo "كل الفحوصات عدّت."
  exit 0
fi
echo "فيه $FAILED فحص جه غير المتوقع."
exit 1

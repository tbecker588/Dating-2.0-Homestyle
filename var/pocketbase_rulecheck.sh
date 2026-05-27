#!/usr/bin/env bash
set -euo pipefail

BASE='https://dating-api.tobede.com'
SUFFIX="$(date +%s)-$RANDOM"
EMAIL_A="copilot.rulecheck.a.${SUFFIX}@example.com"
EMAIL_B="copilot.rulecheck.b.${SUFFIX}@example.com"
PASSWORD='RuleCheck!2026'
PROFILE_A='11111111-1111-4111-8111-111111111111'
PROFILE_B='22222222-2222-4222-8222-222222222222'
RESULT_DIR="/tmp/pb-rulecheck-${SUFFIX}"
mkdir -p "$RESULT_DIR"

post_json() {
  local outfile="$1"
  local codefile="$2"
  shift 2
  curl -sS -o "$outfile" -w '%{http_code}' "$@" > "$codefile"
}

extract_json_field() {
  local file="$1"
  local expr="$2"
  ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); value = ARGV[1].split(".").reduce(data) { |acc, key| acc.is_a?(Hash) ? acc[key] : nil }; puts(value.to_s)' "$file" "$expr"
}

post_json "$RESULT_DIR/register-a.json" "$RESULT_DIR/register-a.code" \
  -X POST "$BASE/api/collections/users/records" \
  -H 'Content-Type: application/json' \
  --data "{\"email\":\"$EMAIL_A\",\"password\":\"$PASSWORD\",\"passwordConfirm\":\"$PASSWORD\",\"emailVisibility\":false}"
post_json "$RESULT_DIR/register-b.json" "$RESULT_DIR/register-b.code" \
  -X POST "$BASE/api/collections/users/records" \
  -H 'Content-Type: application/json' \
  --data "{\"email\":\"$EMAIL_B\",\"password\":\"$PASSWORD\",\"passwordConfirm\":\"$PASSWORD\",\"emailVisibility\":false}"

post_json "$RESULT_DIR/login-a.json" "$RESULT_DIR/login-a.code" \
  -X POST "$BASE/api/collections/users/auth-with-password" \
  -H 'Content-Type: application/json' \
  --data "{\"identity\":\"$EMAIL_A\",\"password\":\"$PASSWORD\"}"
post_json "$RESULT_DIR/login-b.json" "$RESULT_DIR/login-b.code" \
  -X POST "$BASE/api/collections/users/auth-with-password" \
  -H 'Content-Type: application/json' \
  --data "{\"identity\":\"$EMAIL_B\",\"password\":\"$PASSWORD\"}"

TOKEN_A="$(extract_json_field "$RESULT_DIR/login-a.json" token)"
TOKEN_B="$(extract_json_field "$RESULT_DIR/login-b.json" token)"
AUTH_ID_A="$(extract_json_field "$RESULT_DIR/login-a.json" record.id)"
AUTH_ID_B="$(extract_json_field "$RESULT_DIR/login-b.json" record.id)"
CONVERSATION_KEY="$(printf '%s\n%s\n' "$PROFILE_A" "$PROFILE_B" | tr '[:upper:]' '[:lower:]' | sort | paste -sd '__' -)"

PROFILE_PAYLOAD_A=$(cat <<JSON
{"authUserId":"$AUTH_ID_A","profileUUID":"$PROFILE_A","name":"Rulecheck A","firstName":"RulecheckA","age":31,"city":"Frickenhausen","gender":"male","seekingGender":"female","searchingFor":"Test","bio":"A","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"pending","distanceKm":0,"privatePreferredContact":"none","tokenBalance":0,"chatUnlockedProfileUUIDs":[],"unlockedContactProfileUUIDs":[],"pendingOutgoingContactProfileUUIDs":[],"pendingIncomingContactProfileUUIDs":[]}
JSON
)
PROFILE_PAYLOAD_B=$(cat <<JSON
{"authUserId":"$AUTH_ID_B","profileUUID":"$PROFILE_B","name":"Rulecheck B","firstName":"RulecheckB","age":32,"city":"Frickenhausen","gender":"female","seekingGender":"male","searchingFor":"Test","bio":"B","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"pending","distanceKm":0,"privatePreferredContact":"none","tokenBalance":0,"chatUnlockedProfileUUIDs":[],"unlockedContactProfileUUIDs":[],"pendingOutgoingContactProfileUUIDs":[],"pendingIncomingContactProfileUUIDs":[]}
JSON
)

post_json "$RESULT_DIR/profile-a-create.json" "$RESULT_DIR/profile-a-create.code" \
  -X POST "$BASE/api/collections/Dating2_0/records" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_A" \
  --data "$PROFILE_PAYLOAD_A"
post_json "$RESULT_DIR/profile-b-create.json" "$RESULT_DIR/profile-b-create.code" \
  -X POST "$BASE/api/collections/Dating2_0/records" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_B" \
  --data "$PROFILE_PAYLOAD_B"

RECORD_ID_A="$(extract_json_field "$RESULT_DIR/profile-a-create.json" id)"
RECORD_ID_B="$(extract_json_field "$RESULT_DIR/profile-b-create.json" id)"

post_json "$RESULT_DIR/profile-a-own-view.json" "$RESULT_DIR/profile-a-own-view.code" \
  -H "Authorization: Bearer $TOKEN_A" \
  "$BASE/api/collections/Dating2_0/records/$RECORD_ID_A"
post_json "$RESULT_DIR/profile-a-view-b.json" "$RESULT_DIR/profile-a-view-b.code" \
  -H "Authorization: Bearer $TOKEN_A" \
  "$BASE/api/collections/Dating2_0/records/$RECORD_ID_B"
post_json "$RESULT_DIR/profile-a-list.json" "$RESULT_DIR/profile-a-list.code" \
  -H "Authorization: Bearer $TOKEN_A" \
  "$BASE/api/collections/Dating2_0/records?perPage=10"
post_json "$RESULT_DIR/profile-a-update-own.json" "$RESULT_DIR/profile-a-update-own.code" \
  -X PATCH "$BASE/api/collections/Dating2_0/records/$RECORD_ID_A" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_A" \
  --data '{"city":"A-update"}'
post_json "$RESULT_DIR/profile-a-update-b.json" "$RESULT_DIR/profile-a-update-b.code" \
  -X PATCH "$BASE/api/collections/Dating2_0/records/$RECORD_ID_B" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_A" \
  --data '{"city":"forged-update"}'

CHAT_PAYLOAD_OK=$(cat <<JSON
{"conversationKey":"$CONVERSATION_KEY","senderProfileUUID":"$PROFILE_A","senderAuthUserId":"$AUTH_ID_A","receiverProfileUUID":"$PROFILE_B","receiverAuthUserId":"$AUTH_ID_B","text":"rulecheck hello"}
JSON
)
CHAT_PAYLOAD_FORGED=$(cat <<JSON
{"conversationKey":"$CONVERSATION_KEY","senderProfileUUID":"$PROFILE_A","senderAuthUserId":"$AUTH_ID_B","receiverProfileUUID":"$PROFILE_B","receiverAuthUserId":"$AUTH_ID_A","text":"forged sender"}
JSON
)

post_json "$RESULT_DIR/chat-create-ok.json" "$RESULT_DIR/chat-create-ok.code" \
  -X POST "$BASE/api/collections/chat_messages/records" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_A" \
  --data "$CHAT_PAYLOAD_OK"
post_json "$RESULT_DIR/chat-create-forged.json" "$RESULT_DIR/chat-create-forged.code" \
  -X POST "$BASE/api/collections/chat_messages/records" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN_A" \
  --data "$CHAT_PAYLOAD_FORGED"

CHAT_RECORD_ID="$(extract_json_field "$RESULT_DIR/chat-create-ok.json" id)"
post_json "$RESULT_DIR/chat-list-a.json" "$RESULT_DIR/chat-list-a.code" \
  -H "Authorization: Bearer $TOKEN_A" \
  "$BASE/api/collections/chat_messages/records?perPage=10"
post_json "$RESULT_DIR/chat-list-b.json" "$RESULT_DIR/chat-list-b.code" \
  -H "Authorization: Bearer $TOKEN_B" \
  "$BASE/api/collections/chat_messages/records?perPage=10"
post_json "$RESULT_DIR/chat-view-a.json" "$RESULT_DIR/chat-view-a.code" \
  -H "Authorization: Bearer $TOKEN_A" \
  "$BASE/api/collections/chat_messages/records/$CHAT_RECORD_ID"
post_json "$RESULT_DIR/chat-view-anon.json" "$RESULT_DIR/chat-view-anon.code" \
  "$BASE/api/collections/chat_messages/records/$CHAT_RECORD_ID"

ruby -rjson -e '
  dir = ARGV[0]
  def code(dir, name)
    File.read(File.join(dir, "#{name}.code")).strip
  end
  def json(dir, name)
    JSON.parse(File.read(File.join(dir, "#{name}.json")))
  rescue
    {}
  end
  list_a = json(dir, "profile-a-list")
  chat_list_a = json(dir, "chat-list-a")
  chat_list_b = json(dir, "chat-list-b")
  puts "REGISTER_A=#{code(dir, "register-a")}"
  puts "REGISTER_B=#{code(dir, "register-b")}"
  puts "LOGIN_A=#{code(dir, "login-a")}"
  puts "LOGIN_B=#{code(dir, "login-b")}"
  puts "PROFILE_CREATE_A=#{code(dir, "profile-a-create")}"
  puts "PROFILE_CREATE_B=#{code(dir, "profile-b-create")}"
  puts "PROFILE_VIEW_OWN=#{code(dir, "profile-a-own-view")}"
  puts "PROFILE_VIEW_OTHER=#{code(dir, "profile-a-view-b")}"
  puts "PROFILE_LIST_AUTH=#{code(dir, "profile-a-list")}:items=#{list_a.fetch("items", []).length}"
  puts "PROFILE_UPDATE_OWN=#{code(dir, "profile-a-update-own")}"
  puts "PROFILE_UPDATE_OTHER=#{code(dir, "profile-a-update-b")}"
  puts "CHAT_CREATE_OK=#{code(dir, "chat-create-ok")}"
  puts "CHAT_CREATE_FORGED=#{code(dir, "chat-create-forged")}"
  puts "CHAT_LIST_A=#{code(dir, "chat-list-a")}:items=#{chat_list_a.fetch("items", []).length}"
  puts "CHAT_LIST_B=#{code(dir, "chat-list-b")}:items=#{chat_list_b.fetch("items", []).length}"
  puts "CHAT_VIEW_A=#{code(dir, "chat-view-a")}"
  puts "CHAT_VIEW_ANON=#{code(dir, "chat-view-anon")}"
  puts "RESULT_DIR=#{dir}"
' "$RESULT_DIR"

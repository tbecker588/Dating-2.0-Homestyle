#!/usr/bin/env bash
set -euo pipefail

BASE='https://dating-api.tobede.com'
SUFFIX="$(date +%s)-$RANDOM"
EMAIL_A="copilot.cutover.a.${SUFFIX}@example.com"
EMAIL_B="copilot.cutover.b.${SUFFIX}@example.com"
PASSWORD='RuleCheck!2026'
PROFILE_A='11111111-1111-4111-8111-111111111111'
PROFILE_B='22222222-2222-4222-8222-222222222222'
RESULT_DIR="/tmp/pb-post-cutover-${SUFFIX}"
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

json_item_count() {
	local file="$1"
	ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); puts(Array(data["items"]).length)' "$file"
}

json_has_forbidden_public_fields() {
	local file="$1"
	ruby -rjson -e '
		forbidden = %w[
			privateEmail privatePhoneNumber privateBirthDate privateBirthPlace privatePostalCode
			privateStreetAndHouseNumber privatePreferredContact tokenBalance chatUnlockedProfileUUIDs
			unlockedContactProfileUUIDs pendingOutgoingContactProfileUUIDs pendingIncomingContactProfileUUIDs
			verificationFrontImage verificationBackImage verificationHologramImage verificationSelfieImage
			verificationPrecheckSummary verificationPrecheckDetails lastTokenPurchaseAt
			lastTokenPurchaseCaptureID lastTokenPurchaseOrderID
		]
		data = JSON.parse(File.read(ARGV[0]))
		items = Array(data["items"])
		hits = items.flat_map { |item| forbidden.select { |field| item.key?(field) } }.uniq
		puts(hits.join(","))
	' "$file"
}

cleanup() {
	local token_a="$1"
	local token_b="$2"
	local private_a="$3"
	local private_b="$4"
	local public_a="$5"
	local public_b="$6"
	local chat_id="$7"
	local user_a="$8"
	local user_b="$9"

	[[ -n "$chat_id" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/chat_messages/records/$chat_id" -H "Authorization: Bearer $token_a" || true
	[[ -n "$public_a" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/Dating2_0_public/records/$public_a" -H "Authorization: Bearer $token_a" || true
	[[ -n "$public_b" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/Dating2_0_public/records/$public_b" -H "Authorization: Bearer $token_b" || true
	[[ -n "$private_a" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/Dating2_0/records/$private_a" -H "Authorization: Bearer $token_a" || true
	[[ -n "$private_b" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/Dating2_0/records/$private_b" -H "Authorization: Bearer $token_b" || true
	[[ -n "$user_a" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/users/records/$user_a" -H "Authorization: Bearer $token_a" || true
	[[ -n "$user_b" ]] && curl -sS -o /dev/null -X DELETE "$BASE/api/collections/users/records/$user_b" -H "Authorization: Bearer $token_b" || true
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

PRIVATE_PAYLOAD_A=$(cat <<JSON
{"authUserId":"$AUTH_ID_A","profileUUID":"$PROFILE_A","name":"Cutover A","firstName":"CutoverA","privateEmail":"$EMAIL_A","privatePhoneNumber":"12345","age":31,"city":"Frickenhausen","gender":"male","seekingGender":"female","searchingFor":"Test","bio":"A","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"verified","distanceKm":0,"privatePreferredContact":"none","tokenBalance":2,"chatUnlockedProfileUUIDs":[],"unlockedContactProfileUUIDs":[],"pendingOutgoingContactProfileUUIDs":[],"pendingIncomingContactProfileUUIDs":[]}
JSON
)
PRIVATE_PAYLOAD_B=$(cat <<JSON
{"authUserId":"$AUTH_ID_B","profileUUID":"$PROFILE_B","name":"Cutover B","firstName":"CutoverB","privateEmail":"$EMAIL_B","privatePhoneNumber":"67890","age":32,"city":"Frickenhausen","gender":"female","seekingGender":"male","searchingFor":"Test","bio":"B","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"verified","distanceKm":0,"privatePreferredContact":"none","tokenBalance":2,"chatUnlockedProfileUUIDs":[],"unlockedContactProfileUUIDs":[],"pendingOutgoingContactProfileUUIDs":[],"pendingIncomingContactProfileUUIDs":[]}
JSON
)

PUBLIC_PAYLOAD_A=$(cat <<JSON
{"authUserId":"$AUTH_ID_A","profileUUID":"$PROFILE_A","accountStatus":"active","name":"Cutover A","firstName":"CutoverA","age":31,"city":"Frickenhausen","heightCm":180,"weightKg":80,"gender":"male","seekingGender":"female","searchingFor":"Test","bio":"A","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"verified","distanceKm":0}
JSON
)
PUBLIC_PAYLOAD_B=$(cat <<JSON
{"authUserId":"$AUTH_ID_B","profileUUID":"$PROFILE_B","accountStatus":"active","name":"Cutover B","firstName":"CutoverB","age":32,"city":"Frickenhausen","heightCm":170,"weightKg":70,"gender":"female","seekingGender":"male","searchingFor":"Test","bio":"B","interests":[],"hobbies":[],"personalityTraits":[],"occupation":"Test","photoSystemName":"person.crop.square.fill","localPhotoCount":0,"hasConfirmedNoAIImages":true,"verificationStatus":"verified","distanceKm":0}
JSON
)

post_json "$RESULT_DIR/private-a-create.json" "$RESULT_DIR/private-a-create.code" \
	-X POST "$BASE/api/collections/Dating2_0/records" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_A" \
	--data "$PRIVATE_PAYLOAD_A"
post_json "$RESULT_DIR/private-b-create.json" "$RESULT_DIR/private-b-create.code" \
	-X POST "$BASE/api/collections/Dating2_0/records" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_B" \
	--data "$PRIVATE_PAYLOAD_B"
post_json "$RESULT_DIR/public-a-create.json" "$RESULT_DIR/public-a-create.code" \
	-X POST "$BASE/api/collections/Dating2_0_public/records" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_A" \
	--data "$PUBLIC_PAYLOAD_A"
post_json "$RESULT_DIR/public-b-create.json" "$RESULT_DIR/public-b-create.code" \
	-X POST "$BASE/api/collections/Dating2_0_public/records" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_B" \
	--data "$PUBLIC_PAYLOAD_B"

PRIVATE_RECORD_ID_A="$(extract_json_field "$RESULT_DIR/private-a-create.json" id)"
PRIVATE_RECORD_ID_B="$(extract_json_field "$RESULT_DIR/private-b-create.json" id)"
PUBLIC_RECORD_ID_A="$(extract_json_field "$RESULT_DIR/public-a-create.json" id)"
PUBLIC_RECORD_ID_B="$(extract_json_field "$RESULT_DIR/public-b-create.json" id)"

trap 'cleanup "$TOKEN_A" "$TOKEN_B" "$PRIVATE_RECORD_ID_A" "$PRIVATE_RECORD_ID_B" "$PUBLIC_RECORD_ID_A" "$PUBLIC_RECORD_ID_B" "$CHAT_RECORD_ID" "$AUTH_ID_A" "$AUTH_ID_B"' EXIT

post_json "$RESULT_DIR/private-own-view.json" "$RESULT_DIR/private-own-view.code" \
	-H "Authorization: Bearer $TOKEN_A" \
	"$BASE/api/collections/Dating2_0/records/$PRIVATE_RECORD_ID_A"
post_json "$RESULT_DIR/private-other-view.json" "$RESULT_DIR/private-other-view.code" \
	-H "Authorization: Bearer $TOKEN_A" \
	"$BASE/api/collections/Dating2_0/records/$PRIVATE_RECORD_ID_B"
post_json "$RESULT_DIR/private-list.json" "$RESULT_DIR/private-list.code" \
	-H "Authorization: Bearer $TOKEN_A" \
	"$BASE/api/collections/Dating2_0/records?perPage=10"
post_json "$RESULT_DIR/private-update-own.json" "$RESULT_DIR/private-update-own.code" \
	-X PATCH "$BASE/api/collections/Dating2_0/records/$PRIVATE_RECORD_ID_A" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_A" \
	--data '{"city":"A-update"}'
post_json "$RESULT_DIR/private-update-other.json" "$RESULT_DIR/private-update-other.code" \
	-X PATCH "$BASE/api/collections/Dating2_0/records/$PRIVATE_RECORD_ID_B" \
	-H 'Content-Type: application/json' \
	-H "Authorization: Bearer $TOKEN_A" \
	--data '{"city":"forged-update"}'

post_json "$RESULT_DIR/public-list.json" "$RESULT_DIR/public-list.code" \
	-H "Authorization: Bearer $TOKEN_A" \
	"$BASE/api/collections/Dating2_0_public/records?perPage=10"
post_json "$RESULT_DIR/public-other-view.json" "$RESULT_DIR/public-other-view.code" \
	-H "Authorization: Bearer $TOKEN_A" \
	"$BASE/api/collections/Dating2_0_public/records/$PUBLIC_RECORD_ID_B"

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

PRIVATE_LIST_COUNT="$(json_item_count "$RESULT_DIR/private-list.json")"
PUBLIC_LIST_COUNT="$(json_item_count "$RESULT_DIR/public-list.json")"
FORBIDDEN_PUBLIC_FIELDS="$(json_has_forbidden_public_fields "$RESULT_DIR/public-list.json")"

printf 'REGISTER_A=%s\n' "$(cat "$RESULT_DIR/register-a.code")"
printf 'REGISTER_B=%s\n' "$(cat "$RESULT_DIR/register-b.code")"
printf 'LOGIN_A=%s\n' "$(cat "$RESULT_DIR/login-a.code")"
printf 'LOGIN_B=%s\n' "$(cat "$RESULT_DIR/login-b.code")"
printf 'PRIVATE_CREATE_A=%s\n' "$(cat "$RESULT_DIR/private-a-create.code")"
printf 'PRIVATE_CREATE_B=%s\n' "$(cat "$RESULT_DIR/private-b-create.code")"
printf 'PUBLIC_CREATE_A=%s\n' "$(cat "$RESULT_DIR/public-a-create.code")"
printf 'PUBLIC_CREATE_B=%s\n' "$(cat "$RESULT_DIR/public-b-create.code")"
printf 'PRIVATE_VIEW_OWN=%s\n' "$(cat "$RESULT_DIR/private-own-view.code")"
printf 'PRIVATE_VIEW_OTHER=%s\n' "$(cat "$RESULT_DIR/private-other-view.code")"
printf 'PRIVATE_LIST_AUTH=%s:items=%s\n' "$(cat "$RESULT_DIR/private-list.code")" "$PRIVATE_LIST_COUNT"
printf 'PRIVATE_UPDATE_OWN=%s\n' "$(cat "$RESULT_DIR/private-update-own.code")"
printf 'PRIVATE_UPDATE_OTHER=%s\n' "$(cat "$RESULT_DIR/private-update-other.code")"
printf 'PUBLIC_LIST_AUTH=%s:items=%s\n' "$(cat "$RESULT_DIR/public-list.code")" "$PUBLIC_LIST_COUNT"
printf 'PUBLIC_VIEW_OTHER=%s\n' "$(cat "$RESULT_DIR/public-other-view.code")"
printf 'PUBLIC_FORBIDDEN_FIELDS=%s\n' "${FORBIDDEN_PUBLIC_FIELDS:-none}"
printf 'CHAT_CREATE_OK=%s\n' "$(cat "$RESULT_DIR/chat-create-ok.code")"
printf 'CHAT_CREATE_FORGED=%s\n' "$(cat "$RESULT_DIR/chat-create-forged.code")"
printf 'CHAT_LIST_A=%s:items=%s\n' "$(cat "$RESULT_DIR/chat-list-a.code")" "$(json_item_count "$RESULT_DIR/chat-list-a.json")"
printf 'CHAT_LIST_B=%s:items=%s\n' "$(cat "$RESULT_DIR/chat-list-b.code")" "$(json_item_count "$RESULT_DIR/chat-list-b.json")"
printf 'CHAT_VIEW_A=%s\n' "$(cat "$RESULT_DIR/chat-view-a.code")"
printf 'CHAT_VIEW_ANON=%s\n' "$(cat "$RESULT_DIR/chat-view-anon.code")"
printf 'RESULT_DIR=%s\n' "$RESULT_DIR"

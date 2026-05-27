#!/usr/bin/env bash
set -euo pipefail

BASE="https://dating-api.tobede.com"
WORK_DIR="$(mktemp -d /tmp/pb-public-backfill-XXXXXX)"

cleanup() {
	rm -rf "$WORK_DIR"
}
trap cleanup EXIT

prompt_value() {
	local label="$1"
	local value
	read -r -p "$label: " value
	printf '%s' "$value"
}

prompt_secret() {
	local label="$1"
	local value
	read -r -s -p "$label: " value
	echo >&2
	printf '%s' "$value"
}

extract_json_field() {
	local file="$1"
	local expr="$2"
	ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); value = ARGV[1].split(".").reduce(data) { |acc, key| acc.is_a?(Hash) ? acc[key] : nil }; puts(value.to_s)' "$file" "$expr"
}

validate_superuser_token() {
	local token="$1"
	local outfile="$WORK_DIR/token-validate.json"
	local codefile="$WORK_DIR/token-validate.code"

	curl -sS -o "$outfile" -w '%{http_code}' \
		-H "Authorization: Bearer $token" \
		"$BASE/api/collections/Dating2_0/records?perPage=1" > "$codefile"

	if [[ "$(cat "$codefile")" == "200" ]]; then
		return 0
	fi

	echo "Superuser-Token ungueltig oder ohne ausreichende Rechte." >&2
	cat "$outfile" >&2
	return 1
}

auth_superuser() {
	local identity="$1"
	local password="$2"
	local auth_payload_identity
	local auth_payload_email
	local modern_json="$WORK_DIR/superuser-auth-modern-identity.json"
	local modern_code="$WORK_DIR/superuser-auth-modern-identity.code"
	local modern_email_json="$WORK_DIR/superuser-auth-modern-email.json"
	local modern_email_code="$WORK_DIR/superuser-auth-modern-email.code"
	local legacy_json="$WORK_DIR/superuser-auth-legacy-identity.json"
	local legacy_code="$WORK_DIR/superuser-auth-legacy-identity.code"
	local legacy_email_json="$WORK_DIR/superuser-auth-legacy-email.json"
	local legacy_email_code="$WORK_DIR/superuser-auth-legacy-email.code"
	auth_payload_identity="$(ruby -rjson -e 'puts JSON.generate({"identity" => ARGV[0], "password" => ARGV[1]})' "$identity" "$password")"
	auth_payload_email="$(ruby -rjson -e 'puts JSON.generate({"email" => ARGV[0], "password" => ARGV[1]})' "$identity" "$password")"

	curl -sS -o "$modern_json" -w '%{http_code}' \
		-X POST "$BASE/api/collections/_superusers/auth-with-password" \
		-H 'Content-Type: application/json' \
		--data "$auth_payload_identity" > "$modern_code"

	if [[ "$(cat "$modern_code")" == "200" ]]; then
		extract_json_field "$modern_json" token
		return 0
	fi

	curl -sS -o "$modern_email_json" -w '%{http_code}' \
		-X POST "$BASE/api/collections/_superusers/auth-with-password" \
		-H 'Content-Type: application/json' \
		--data "$auth_payload_email" > "$modern_email_code"

	if [[ "$(cat "$modern_email_code")" == "200" ]]; then
		extract_json_field "$modern_email_json" token
		return 0
	fi

	curl -sS -o "$legacy_json" -w '%{http_code}' \
		-X POST "$BASE/api/admins/auth-with-password" \
		-H 'Content-Type: application/json' \
		--data "$auth_payload_identity" > "$legacy_code"

	if [[ "$(cat "$legacy_code")" == "200" ]]; then
		extract_json_field "$legacy_json" token
		return 0
	fi

	curl -sS -o "$legacy_email_json" -w '%{http_code}' \
		-X POST "$BASE/api/admins/auth-with-password" \
		-H 'Content-Type: application/json' \
		--data "$auth_payload_email" > "$legacy_email_code"

	if [[ "$(cat "$legacy_email_code")" == "200" ]]; then
		extract_json_field "$legacy_email_json" token
		return 0
	fi

	echo "Superuser-Login fehlgeschlagen." >&2
	echo "Modern identity endpoint code: $(cat "$modern_code")" >&2
	if [[ -s "$modern_json" ]]; then
		echo "Modern identity endpoint body:" >&2
		cat "$modern_json" >&2
	fi
	echo "Modern email endpoint code: $(cat "$modern_email_code")" >&2
	if [[ -s "$modern_email_json" ]]; then
		echo "Modern email endpoint body:" >&2
		cat "$modern_email_json" >&2
	fi
	echo "Legacy identity endpoint code: $(cat "$legacy_code")" >&2
	if [[ -s "$legacy_json" ]]; then
		echo "Legacy identity endpoint body:" >&2
		cat "$legacy_json" >&2
	fi
	echo "Legacy email endpoint code: $(cat "$legacy_email_code")" >&2
	if [[ -s "$legacy_email_json" ]]; then
		echo "Legacy email endpoint body:" >&2
		cat "$legacy_email_json" >&2
	fi
	return 1
}

fetch_all_private_records() {
	local token="$1"
	local page=1
	local merged="$WORK_DIR/private-records.jsonl"
	: > "$merged"

	while true; do
		local outfile="$WORK_DIR/private-page-$page.json"
		local codefile="$WORK_DIR/private-page-$page.code"
		curl -sS -o "$outfile" -w '%{http_code}' \
			-H "Authorization: Bearer $token" \
			"$BASE/api/collections/Dating2_0/records?page=$page&perPage=200&sort=%2Bcreated" > "$codefile"

		if [[ "$(cat "$codefile")" != "200" ]]; then
			echo "Abruf von Dating2_0 fehlgeschlagen auf Seite $page." >&2
			cat "$outfile" >&2
			return 1
		fi

		ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); Array(data["items"]).each { |item| puts(JSON.generate(item)) }' "$outfile" >> "$merged"

		local total_pages
		total_pages="$(ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); puts(data["totalPages"].to_i)' "$outfile")"
		if (( page >= total_pages )); then
			break
		fi

		page=$((page + 1))
	done

	echo "$merged"
}

build_public_payload() {
	local private_record_json="$1"
	ruby -rjson -e '
		private_record = JSON.parse(ARGV[0])
		public_record = {
			"authUserId" => private_record["authUserId"].to_s,
			"profileUUID" => private_record["profileUUID"].to_s,
			"accountStatus" => private_record["accountStatus"].to_s.empty? ? "active" : private_record["accountStatus"],
			"name" => private_record["name"].to_s,
			"firstName" => private_record["firstName"].to_s,
			"age" => private_record["age"],
			"city" => private_record["city"].to_s,
			"heightCm" => private_record["heightCm"],
			"weightKg" => private_record["weightKg"],
			"gender" => private_record["gender"].to_s,
			"seekingGender" => private_record["seekingGender"].to_s,
			"searchingFor" => private_record["searchingFor"].to_s,
			"bio" => private_record["bio"].to_s,
			"interests" => private_record["interests"] || [],
			"hobbies" => private_record["hobbies"] || [],
			"personalityTraits" => private_record["personalityTraits"] || [],
			"occupation" => private_record["occupation"].to_s,
			"photoSystemName" => private_record["photoSystemName"].to_s,
			"localPhotoCount" => private_record["localPhotoCount"] || 0,
			"hasConfirmedNoAIImages" => !!private_record["hasConfirmedNoAIImages"],
			"verificationStatus" => private_record["verificationStatus"].to_s.empty? ? "pending" : private_record["verificationStatus"],
			"distanceKm" => private_record["distanceKm"] || 0,
			"locationLatitude" => private_record["locationLatitude"],
			"locationLongitude" => private_record["locationLongitude"]
		}
		puts(JSON.generate(public_record))
	' "$private_record_json"
}

find_existing_public_record() {
	local token="$1"
	local auth_user_id="$2"
	local outfile="$WORK_DIR/public-find-$auth_user_id.json"
	local codefile="$WORK_DIR/public-find-$auth_user_id.code"
	local filter
	filter="authUserId=\"$auth_user_id\""

	curl -sS -o "$outfile" -w '%{http_code}' \
		-H "Authorization: Bearer $token" \
		"$BASE/api/collections/Dating2_0_public/records?perPage=1&filter=$(ruby -ruri -e 'puts URI.encode_www_form_component(ARGV[0])' "$filter")" > "$codefile"

	if [[ "$(cat "$codefile")" != "200" ]]; then
		echo "" 
		return 0
	fi

	ruby -rjson -e 'data = JSON.parse(File.read(ARGV[0])); item = Array(data["items"]).first; puts(item ? item["id"].to_s : "")' "$outfile"
}

upsert_public_record() {
	local token="$1"
	local auth_user_id="$2"
	local payload="$3"
	local existing_id
	existing_id="$(find_existing_public_record "$token" "$auth_user_id")"
	local outfile="$WORK_DIR/public-upsert-$auth_user_id.json"
	local codefile="$WORK_DIR/public-upsert-$auth_user_id.code"

	if [[ -n "$existing_id" ]]; then
		curl -sS -o "$outfile" -w '%{http_code}' \
			-X PATCH "$BASE/api/collections/Dating2_0_public/records/$existing_id" \
			-H 'Content-Type: application/json' \
			-H "Authorization: Bearer $token" \
			--data "$payload" > "$codefile"
	else
		curl -sS -o "$outfile" -w '%{http_code}' \
			-X POST "$BASE/api/collections/Dating2_0_public/records" \
			-H 'Content-Type: application/json' \
			-H "Authorization: Bearer $token" \
			--data "$payload" > "$codefile"
	fi

	if [[ "$(cat "$codefile")" != "200" ]]; then
		echo "Public upsert fehlgeschlagen fuer authUserId=$auth_user_id" >&2
		cat "$outfile" >&2
		return 1
	fi

	extract_json_field "$outfile" id
}

first_file_name() {
	local private_record_json="$1"
	local field_name="$2"
	ruby -rjson -e '
		item = JSON.parse(ARGV[0])
		value = item[ARGV[1]]
		if value.is_a?(Array)
			puts(value.find { |entry| !entry.to_s.empty? }.to_s)
		else
			puts(value.to_s)
		end
	' "$private_record_json" "$field_name"
}

copy_file_field() {
	local token="$1"
	local private_record_json="$2"
	local private_record_id="$3"
	local public_record_id="$4"
	local field_name="$5"
	local file_name
	file_name="$(first_file_name "$private_record_json" "$field_name")"

	if [[ -z "$file_name" ]]; then
		return 0
	fi

	local download_path="$WORK_DIR/$public_record_id-$field_name.bin"
	local download_code="$WORK_DIR/$public_record_id-$field_name.download.code"
	local upload_out="$WORK_DIR/$public_record_id-$field_name.upload.json"
	local upload_code="$WORK_DIR/$public_record_id-$field_name.upload.code"

	curl -sS -o "$download_path" -w '%{http_code}' \
		-H "Authorization: Bearer $token" \
		"$BASE/api/files/Dating2_0/$private_record_id/$file_name" > "$download_code"

	if [[ "$(cat "$download_code")" != "200" ]]; then
		echo "Dateidownload fehlgeschlagen fuer $field_name von Record $private_record_id" >&2
		return 1
	fi

	curl -sS -o "$upload_out" -w '%{http_code}' \
		-X PATCH "$BASE/api/collections/Dating2_0_public/records/$public_record_id" \
		-H "Authorization: Bearer $token" \
		-F "$field_name=@$download_path;filename=$file_name" > "$upload_code"

	if [[ "$(cat "$upload_code")" != "200" ]]; then
		echo "Dateiupload fehlgeschlagen fuer $field_name nach Public-Record $public_record_id" >&2
		cat "$upload_out" >&2
		return 1
	fi
}

main() {
	echo "PocketBase Public-Profile Backfill"
	local admin_email
	local admin_token
	local admin_password
	local password_length
	admin_email="$(prompt_value 'Superuser email')"
	echo "Eingelesene E-Mail: $admin_email"

	local token
	admin_token="$(prompt_secret 'Vorhandener Superuser token (optional, Enter fuer Passwort-Login)')"

	if [[ -n "$admin_token" ]]; then
		validate_superuser_token "$admin_token"
		token="$admin_token"
		echo "Superuser-Token akzeptiert."
	else
		admin_password="$(prompt_secret 'Superuser password')"
		password_length="${#admin_password}"
		echo "Eingelesene Passwortlaenge: $password_length Zeichen"
		token="$(auth_superuser "$admin_email" "$admin_password")"
		echo "Superuser-Login erfolgreich."
	fi

	local records_file
	records_file="$(fetch_all_private_records "$token")"
	local total
	total="$(wc -l < "$records_file" | tr -d ' ')"
	echo "Gefundene private Dating2_0-Records: $total"

	local processed=0
	while IFS= read -r private_record_json; do
		[[ -z "$private_record_json" ]] && continue
		local auth_user_id
		auth_user_id="$(ruby -rjson -e 'item = JSON.parse(ARGV[0]); puts(item["authUserId"].to_s)' "$private_record_json")"
		local private_record_id
		private_record_id="$(ruby -rjson -e 'item = JSON.parse(ARGV[0]); puts(item["id"].to_s)' "$private_record_json")"

		if [[ -z "$auth_user_id" || -z "$private_record_id" ]]; then
			echo "Uebersprungen: Record ohne authUserId oder id" >&2
			continue
		fi

		local payload
		payload="$(build_public_payload "$private_record_json")"
		local public_record_id
		public_record_id="$(upsert_public_record "$token" "$auth_user_id" "$payload")"

		copy_file_field "$token" "$private_record_json" "$private_record_id" "$public_record_id" "publicProfileImage"
		copy_file_field "$token" "$private_record_json" "$private_record_id" "$public_record_id" "avatarImage"

		processed=$((processed + 1))
		echo "[$processed/$total] Public-Record synchronisiert fuer authUserId=$auth_user_id"
	done < "$records_file"

	echo "Backfill abgeschlossen."
	echo "Naechster Schritt: bash var/pocketbase_post_cutover_check.sh"
}

main "$@"
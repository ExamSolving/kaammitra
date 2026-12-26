#!/usr/bin/env bash
# Creates the key that signs the app for Google Play. Run it once.
#   bash scripts/create_upload_key.sh
# The key is kept outside the project, in ~/kaammitra-keys.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail() { printf '\nError: %s\n' "$1" >&2; exit 1; }

FOLDER="$HOME/kaammitra-keys"
KEY="$FOLDER/upload.jks"
SETTINGS="apps/mobile/android/key.properties"
[[ ! -e "$KEY" ]] || fail "There is already a key at $KEY. Never replace it without a reason."
[[ ! -e "$SETTINGS" ]] || fail "$SETTINGS exists already."

KEYTOOL="$(command -v keytool || true)"
for home in "/Applications/Android Studio.app/Contents/jbr/Contents/Home" "${JAVA_HOME:-/none}"; do
  if [[ -x "$home/bin/keytool" ]]; then KEYTOOL="$home/bin/keytool"; break; fi
done
[[ -n "$KEYTOOL" ]] || fail "keytool was not found. Install Android Studio."

echo "Choose a password with at least 12 letters and digits. Save it in your"
echo "password manager first. Nothing appears here while you type."
read -r -s -p "Password: " PASSWORD; echo
read -r -s -p "The same again: " AGAIN; echo
[[ "$PASSWORD" == "$AGAIN" ]] || fail "The two passwords differ."
[[ "$PASSWORD" =~ ^[A-Za-z0-9]{12,}$ ]] || fail "Use at least 12 characters, only letters (a-z) and digits."
export KAAMMITRA_KEY_PASSWORD="$PASSWORD"

mkdir -p "$FOLDER"
chmod 700 "$FOLDER"
"$KEYTOOL" -genkeypair -keystore "$KEY" -storetype PKCS12 -alias upload \
  -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=KaamMitra, C=IN" \
  -storepass:env KAAMMITRA_KEY_PASSWORD
chmod 600 "$KEY"

(umask 077; cat > "$SETTINGS" <<TEXT
storeFile=$KEY
storePassword=$PASSWORD
keyAlias=upload
keyPassword=$PASSWORD
TEXT
)

echo
echo "The key is ready. Add both fingerprints in the Firebase console under"
echo "Project settings > Your apps > KaamMitra > Add fingerprint:"
"$KEYTOOL" -list -v -keystore "$KEY" -alias upload -storepass:env KAAMMITRA_KEY_PASSWORD |
  grep -E '^[[:space:]]*SHA(1|256):'
cat <<TEXT

Now make two copies of $KEY in different places, for example a
USB stick at home and your private cloud storage. This is important if this
computer belongs to somebody else. The password belongs in the password manager.
TEXT

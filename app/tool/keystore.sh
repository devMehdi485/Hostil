#!/usr/bin/env bash
# Crée la clé d'envoi du Play Store : android/upload-keystore.jks et android/key.properties.
# Les deux restent hors du dépôt. Garde-en une copie en lieu sûr.
set -euo pipefail
cd "$(dirname "$0")/../android"

if [[ -e upload-keystore.jks || -e key.properties ]]; then
  echo "Une clé existe déjà dans android/. Rien n'a été modifié." >&2
  exit 1
fi

password="$(openssl rand -hex 20)"
umask 077
keytool -genkeypair -keystore upload-keystore.jks -storetype PKCS12 -alias upload \
  -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Hostil" \
  -storepass "$password" -keypass "$password"
cat > key.properties <<EOF
storeFile=upload-keystore.jks
storePassword=$password
keyAlias=upload
keyPassword=$password
EOF
echo "Clé créée. Sauvegarde android/upload-keystore.jks et android/key.properties."

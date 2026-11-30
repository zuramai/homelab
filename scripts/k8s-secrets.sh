#!/usr/bin/env bash
# Guide section 11.4 — create the one-shot cluster secrets.
# GHCR packages are public, so no imagePullSecret/ghcr secret is created.
# Run once after Argo CD bootstrap. Values needed later are saved to secrets/k8s-bootstrap.env.
set -euo pipefail

for ns in databases nulis siti immich opencloud couchdb; do
  if kubectl get namespace "$ns" >/dev/null 2>&1; then
    echo "namespace $ns already exists — 11.4 already ran; refusing to regenerate passwords" >&2
    exit 1
  fi
done

read -r  -p 'Infisical client ID (homelab-k8s): ' INFISICAL_CLIENT_ID
read -r -s -p 'Infisical client secret: ' INFISICAL_CLIENT_SECRET
echo

umask 077
OUT="$HOME/homelab/secrets/k8s-bootstrap.env"
mkdir -p "$(dirname "$OUT")"

PG_ADMIN_PW="$(openssl rand -hex 24)"
MONGO_ROOT_PW="$(openssl rand -hex 24)"
NULIS_DB_PW="$(openssl rand -hex 16)"
SITI_DB_PW="$(openssl rand -hex 16)"
IMMICH_DB_PW="$(openssl rand -hex 24)"
OPENCLOUD_ADMIN_PW="$(openssl rand -hex 16)"
COUCHDB_ADMIN_PW="$(openssl rand -hex 24)"
NUXT_SESSION_PASSWORD="$(openssl rand -hex 24)"
NUXT_ENCRYPTION_KEY="$(openssl rand -hex 24)"
NUXT_MONGODB_URI="mongodb://nulis:${NULIS_DB_PW}@mongo.databases.svc.cluster.local:27017/nulis"
DATABASE_URL="postgres://siti:${SITI_DB_PW}@postgres.databases.svc.cluster.local:5432/siti"

# Save before creating anything: a failure halfway must not lose these.
{
  printf 'PG_ADMIN_PW=%q\n'              "$PG_ADMIN_PW"
  printf 'MONGO_ROOT_PW=%q\n'            "$MONGO_ROOT_PW"
  printf 'NULIS_DB_PW=%q\n'              "$NULIS_DB_PW"
  printf 'SITI_DB_PW=%q\n'               "$SITI_DB_PW"
  printf 'IMMICH_DB_PW=%q\n'             "$IMMICH_DB_PW"
  printf 'OPENCLOUD_ADMIN_PW=%q\n'       "$OPENCLOUD_ADMIN_PW"
  printf 'COUCHDB_ADMIN_PW=%q\n'          "$COUCHDB_ADMIN_PW"
  printf 'NUXT_MONGODB_URI=%q\n'         "$NUXT_MONGODB_URI"
  printf 'NUXT_SESSION_PASSWORD=%q\n'    "$NUXT_SESSION_PASSWORD"
  printf 'NUXT_ENCRYPTION_KEY=%q\n'      "$NUXT_ENCRYPTION_KEY"
  printf 'DATABASE_URL=%q\n'             "$DATABASE_URL"
  printf 'INFISICAL_CLIENT_ID=%q\n'      "$INFISICAL_CLIENT_ID"
  printf 'INFISICAL_CLIENT_SECRET=%q\n'  "$INFISICAL_CLIENT_SECRET"
} > "$OUT"
chmod 600 "$OUT"

for ns in databases nulis siti immich opencloud couchdb; do kubectl create namespace "$ns"; done
kubectl -n databases create secret generic postgres-admin --from-literal=password="$PG_ADMIN_PW"
kubectl -n databases create secret generic mongo-admin    --from-literal=password="$MONGO_ROOT_PW"
kubectl -n immich    create secret generic immich-db      --from-literal=password="$IMMICH_DB_PW"
kubectl -n opencloud create secret generic opencloud-admin --from-literal=password="$OPENCLOUD_ADMIN_PW"
kubectl -n couchdb   create secret generic couchdb-admin   --from-literal=password="$COUCHDB_ADMIN_PW"

for ns in nulis siti; do
  kubectl -n "$ns" create secret generic infisical-auth \
    --from-literal=clientId="$INFISICAL_CLIENT_ID" \
    --from-literal=clientSecret="$INFISICAL_CLIENT_SECRET"
done

echo
echo "saved values: $OUT (0600)"
echo "couchdb admin password: COUCHDB_ADMIN_PW (Obsidian LiveSync, tailnet only)"
echo "Infisical prod env: nulis <- NUXT_MONGODB_URI, NUXT_SESSION_PASSWORD, NUXT_ENCRYPTION_KEY"
echo "                    siti  <- DATABASE_URL"
echo "before 11.5:        source $OUT"

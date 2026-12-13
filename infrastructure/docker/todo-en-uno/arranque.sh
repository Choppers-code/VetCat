#!/bin/bash
# Arranca todo VetCat dentro del contenedor, en orden. Si un servicio muere, el
# contenedor termina.
#
# VETCAT_HOST: dirección de la computadora en la red (la que se escribe en la
# app del teléfono). Queda en el `iss` de los tokens de Keycloak, así que la
# API y la app tienen que usar exactamente la misma.
set -euo pipefail

cd /opt/vetcat
host="${VETCAT_HOST:-localhost}"
datos=/var/lib/vetcat
export PGDATA="$datos/postgres"
rm -f /tmp/listo

# Los valores locales del equipo (.env.example), sin secretos reales.
set -a
. ./base.env
set +a

aviso() { echo "[vetcat] $*"; }
como() { local usuario=$1; shift; gosu "$usuario" "$@"; }

esperar_puerto() {
  local puerto=$1 nombre=$2
  for _ in $(seq 1 600); do
    (exec 3<>"/dev/tcp/127.0.0.1/$puerto") 2>/dev/null && return 0
    sleep 1
  done
  aviso "$nombre no arrancó en 10 minutos"
  exit 1
}

detener() {
  aviso 'deteniendo'
  trap - TERM INT
  kill $(jobs -p) 2>/dev/null || true
  como postgres pg_ctl -D "$PGDATA" -m fast stop >/dev/null 2>&1 || true
  exit "${1:-0}"
}
trap 'detener 0' TERM INT

# Keycloak manda el correo a `mailpit`, que aquí es este mismo contenedor.
grep -q ' mailpit$' /etc/hosts || echo '127.0.0.1 mailpit' >> /etc/hosts

mkdir -p "$datos"
# Sin la marca, la base quedó a medias: se carga de nuevo.
if [ ! -f "$datos/cargado" ]; then
  aviso 'primer arranque: cargando la base de demostración'
  rm -rf "$PGDATA"
  mkdir -p "$PGDATA" && chown postgres "$PGDATA"
  como postgres initdb -D "$PGDATA" -U postgres --encoding=UTF8 --locale=C.UTF-8 \
    --auth-local=trust --auth-host=scram-sha-256 >/dev/null
fi
como postgres pg_ctl -D "$PGDATA" -w -l /tmp/postgres.log \
  -o "-c listen_addresses=127.0.0.1" start >/dev/null
if [ ! -f "$datos/cargado" ]; then
  psql_admin() { como postgres psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }
  psql_admin -d postgres -f init.sql \
    -v vetcat_user="$VETCAT_DB_USER" -v vetcat_password="$VETCAT_DB_PASSWORD" -v vetcat_db="$VETCAT_DB" \
    -v keycloak_user="$KEYCLOAK_DB_USER" -v keycloak_password="$KEYCLOAK_DB_PASSWORD" -v keycloak_db="$KEYCLOAK_DB" >/dev/null
  psql_admin -d "$VETCAT_DB" -f datos/vetcat.sql >/dev/null
  psql_admin -d "$KEYCLOAK_DB" -f datos/keycloak.sql >/dev/null
  date > "$datos/cargado"
fi

como vetcat mailpit --listen 0.0.0.0:8025 --smtp 127.0.0.1:1025 --quiet &

aviso 'arrancando el inicio de sesión (Keycloak)'
como vetcat env KC_DB_URL="jdbc:postgresql://127.0.0.1:5432/$KEYCLOAK_DB" \
  KC_DB_USERNAME="$KEYCLOAK_DB_USER" KC_DB_PASSWORD="$KEYCLOAK_DB_PASSWORD" \
  /opt/keycloak/bin/kc.sh start --optimized --http-enabled=true \
  --hostname="http://$host:8080" &
esperar_puerto 9000 Keycloak

# Los secretos no viajan en la imagen: se generan en cada arranque.
kc() { como vetcat /opt/keycloak/bin/kcadm.sh "$@" --config /tmp/kcadm.config; }
for _ in $(seq 1 60); do
  kc config credentials --server http://127.0.0.1:8080 --realm master \
    --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null 2>&1 && break
  sleep 3
done
bff=$(kc get clients -r vetcat -q clientId=vetcat-bff --fields id --format csv --noquotes)
kc create "clients/$bff/client-secret" -r vetcat >/dev/null
VETCAT_BFF_CLIENTE_SECRETO=$(kc get "clients/$bff/client-secret" -r vetcat --fields value --format csv --noquotes)
[ -f "$datos/clave" ] || head -c 48 /dev/urandom | base64 > "$datos/clave"

export VETCAT_BFF_CLIENTE_SECRETO
export VETCAT_TOKEN_CLAVE="$(cat "$datos/clave")"
export SERVER_PORT=8090
export VETCAT_DB_URL="jdbc:postgresql://127.0.0.1:5432/$VETCAT_DB"
export VETCAT_KEYCLOAK_URL=http://127.0.0.1:8080
export VETCAT_KEYCLOAK_EMISOR="http://$host:8080/realms/vetcat"
export VETCAT_KEYCLOAK_JWKS=http://127.0.0.1:8080/realms/vetcat/protocol/openid-connect/certs
export VETCAT_SMTP_HOST=127.0.0.1
export VETCAT_MIGRACIONES_TENANT=filesystem:/opt/vetcat/database/migrations/tenant

aviso 'arrancando la API'
como vetcat java -jar app.jar &
esperar_puerto 8090 'La API'

como vetcat nginx -c /opt/vetcat/nginx.conf -g 'daemon off;' &
esperar_puerto 8081 'La consola'

touch /tmp/listo
aviso '------------------------------------------------------------'
aviso 'VetCat listo'
aviso "  Consola web (en esta computadora): http://localhost:8081"
aviso "  En la app del teléfono escribe:     $host"
aviso "  Correo de pruebas:                  http://localhost:8025"
aviso '------------------------------------------------------------'

wait -n
aviso 'un servicio se detuvo'
detener 1

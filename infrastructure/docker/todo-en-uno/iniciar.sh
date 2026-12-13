#!/bin/bash
# Arranca VetCat en Mac o Linux:  bash iniciar.sh   (o  bash iniciar.sh 192.168.1.20)
set -e
cd "$(dirname "$0")"

if ! docker info >/dev/null 2>&1; then
  echo 'Abre Docker Desktop, espera a que termine de arrancar y repite.'
  exit 1
fi

case "$(docker info --format '{{.Architecture}}')" in
  aarch64 | arm64) arq=arm64 ;;
  *) arq=amd64 ;;
esac

ip="$1"
if [ -z "$ip" ]; then
  if command -v ipconfig >/dev/null 2>&1; then
    ip=$(ipconfig getifaddr "$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')" 2>/dev/null || true)
  else
    ip=$(hostname -I 2>/dev/null | awk '{print $1}')
  fi
fi
ip=${ip:-localhost}

if ! docker image inspect "vetcat:1.0-$arq" >/dev/null 2>&1; then
  echo "Cargando la imagen (unos minutos, solo la primera vez)..."
  docker load -i "vetcat-$arq.tar"
fi

docker rm -f vetcat >/dev/null 2>&1 || true
docker run -d --name vetcat -e VETCAT_HOST="$ip" \
  -p 8080:8080 -p 8081:8081 -p 8090:8090 -p 8025:8025 \
  -v vetcat-datos:/var/lib/vetcat "vetcat:1.0-$arq" >/dev/null

echo 'Arrancando VetCat (1 a 3 minutos)...'
until docker exec vetcat test -f /tmp/listo 2>/dev/null; do
  if [ "$(docker inspect -f '{{.State.Running}}' vetcat)" != true ]; then
    docker logs --tail 40 vetcat
    exit 1
  fi
  sleep 3
done

echo
echo 'VetCat listo'
echo '  Consola web:                     http://localhost:8081'
echo "  En la app del teléfono escribe:  $ip"
command -v open >/dev/null 2>&1 && open http://localhost:8081 || true

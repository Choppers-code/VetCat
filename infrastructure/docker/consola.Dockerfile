# syntax=docker/dockerfile:1
# Imagen de la consola web: Flutter Web empaquetada en Nginx.
#
# El artefacto se compila antes, con la misma versión de Flutter del CI
# (3.47.2), porque las --dart-define de Keycloak y de la API dependen del
# entorno y no hay imagen de Flutter fijada en esa versión:
#
#   cd frontend/apps/vetcat_admin
#   flutter build web --release \
#     --dart-define=KEYCLOAK_EMISOR=https://kc.ejemplo/realms/vetcat \
#     --dart-define=API_BASE_URL=https://api.ejemplo/api/v1
#   docker build -f infrastructure/docker/consola.Dockerfile -t vetcat-consola .
#
# El compose local reutiliza este mismo Dockerfile con
# `--build-arg WEB_DIR=entrega/consola-web` para servir el build de la entrega
# sin exigir Flutter en el host.
#
# .github/workflows/publicar-imagenes.yml hace esos dos pasos y publica el
# resultado en GHCR con el SHA como etiqueta.
#
# La imagen base va fijada por digest; cómo actualizarla está en
# backend.Dockerfile.
FROM nginx:1.29-alpine@sha256:5616878291a2eed594aee8db4dade5878cf7edcb475e59193904b198d9b830de

# Corre sin root, como el backend (Despliegue_y_operacion.md §10). Sin root,
# Nginx no puede abrir puertos menores a 1024, así que escucha en el 8080 del
# contenedor; quien la publique elige el puerto de fuera (-p 8081:8080).
# Se quita la directiva `user` (solo sirve si arranca como root), el pid pasa
# a /tmp y /var/cache/nginx queda del usuario nginx (uid 101) de la imagen base.
RUN sed -i -e '/^user /d' -e 's#^pid .*#pid /tmp/nginx.pid;#' /etc/nginx/nginx.conf \
 && chown -R nginx:nginx /var/cache/nginx

# La consola usa URLs con ruta (/admin/callback): sin el respaldo a
# index.html, recargar en una de esas rutas devuelve 404.
RUN cat > /etc/nginx/conf.d/default.conf <<'EOF'
server {
    listen 8080;
    server_name _;
    root /usr/share/nginx/html;
    index index.html;

    location / {
        try_files $uri $uri/ /index.html;
    }
}
EOF

# Por defecto, el build que produce `flutter build web` en el CI. El compose
# local pasa `WEB_DIR=entrega/consola-web`.
ARG WEB_DIR=build/web
COPY ${WEB_DIR} /usr/share/nginx/html
USER nginx
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1

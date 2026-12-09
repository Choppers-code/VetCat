# Imagen de la API (Spring Boot).
#
# Se construye con la raíz del repositorio como contexto, porque la imagen
# lleva las migraciones de tenant que MigradorTenant aplica al dar de alta una
# clínica:
#   docker build -f infrastructure/docker/backend.Dockerfile -t vetcat-backend .
#
# La publica .github/workflows/publicar-imagenes.yml en GHCR con el SHA como
# etiqueta. La configuración (base, Keycloak, token) no va dentro: llega por
# variables de entorno al arrancar (docs/Despliegue_y_operacion.md §4).
#
# Las imágenes base van fijadas por digest (Despliegue_y_operacion.md §10): la
# etiqueta solo dice qué versión es, el digest decide qué se descarga. Para
# actualizarlas, tomar el digest del índice multi-arquitectura en Docker Hub
# (hub.docker.com/v2/repositories/library/<imagen>/tags/<etiqueta>, campo
# "digest") o con `docker buildx imagetools inspect <imagen>:<etiqueta>`.
FROM eclipse-temurin:25-jdk@sha256:52caa0722fa695e3a66e032aaae9d3aac46662fdb8b63dfa81456050226eed75 AS build
WORKDIR /app

# Primero el wrapper y los archivos de build; las dependencias se resuelven en
# su propia capa y solo se repiten si cambian esos archivos.
COPY backend/gradlew backend/settings.gradle.kts backend/build.gradle.kts ./
COPY backend/gradle ./gradle
RUN chmod +x gradlew && ./gradlew --no-daemon dependencies
COPY backend/src ./src
RUN ./gradlew --no-daemon bootJar

FROM eclipse-temurin:25-jre@sha256:dfc3c9a1ed9f76349636383b3d207457dbf79738a392d6318a02a4f893931658
RUN useradd --system --uid 10001 --home-dir /app --shell /usr/sbin/nologin vetcat
WORKDIR /app
COPY --from=build /app/build/libs/*.jar app.jar
# MigradorTenant lee por defecto filesystem:database/migrations/tenant,
# relativo al directorio de trabajo: con WORKDIR /app tienen que estar en
# /app/database/migrations/tenant. Flyway no falla si la ruta no existe y
# dejaría el esquema de la clínica nueva marcado como aplicado pero vacío.
# Otra ruta se configura con VETCAT_MIGRACIONES_TENANT (Despliegue_y_operacion.md §4).
COPY database/migrations/tenant ./database/migrations/tenant
USER vetcat
# Puerto por defecto de Spring Boot. Se cambia con SERVER_PORT: en local los
# scripts usan 8090 porque Keycloak ocupa el 8080.
EXPOSE 8080
# Salud real (Despliegue_y_operacion.md §10): /actuator/health/liveness dice si
# el proceso responde. La imagen JRE no garantiza curl ni wget, así que la
# petición va con bash y /dev/tcp; se exige HTTP 200 (no solo que el puerto
# abra) y el cuerpo UP. start-period cubre el arranque de Spring y Flyway;
# respeta SERVER_PORT si se cambia.
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD ["bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/${SERVER_PORT:-8080} || exit 1; printf 'GET /actuator/health/liveness HTTP/1.0\\r\\nHost: localhost\\r\\nConnection: close\\r\\n\\r\\n' >&3; read -r linea <&3; case \"$linea\" in HTTP/*\" 200\"*) ;; *) exit 1;; esac; case \"$(cat <&3)\" in *'\"status\":\"UP\"'*) exit 0;; *) exit 1;; esac"]
ENTRYPOINT ["java", "-jar", "/app/app.jar"]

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
FROM eclipse-temurin:25-jdk AS build
WORKDIR /app

# Primero el wrapper y los archivos de build; las dependencias se resuelven en
# su propia capa y solo se repiten si cambian esos archivos.
COPY backend/gradlew backend/settings.gradle.kts backend/build.gradle.kts ./
COPY backend/gradle ./gradle
RUN chmod +x gradlew && ./gradlew --no-daemon dependencies
COPY backend/src ./src
RUN ./gradlew --no-daemon bootJar

FROM eclipse-temurin:25-jre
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
ENTRYPOINT ["java", "-jar", "/app/app.jar"]

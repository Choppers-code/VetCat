# Imagen de la API (Spring Boot).
#
# Se construye con el backend como contexto:
#   docker build -f infrastructure/docker/backend.Dockerfile -t vetcat-backend backend
#
# La publica .github/workflows/publicar-imagenes.yml en GHCR con el SHA como
# etiqueta. La configuración (base, Keycloak, token) no va dentro: llega por
# variables de entorno al arrancar (docs/Despliegue_y_operacion.md §4).
FROM eclipse-temurin:25-jdk AS build
WORKDIR /app

# Primero el wrapper y los archivos de build; el código va después para que
# cambiar una clase no invalide la capa de dependencias.
COPY gradlew settings.gradle.kts build.gradle.kts ./
COPY gradle ./gradle
RUN chmod +x gradlew
COPY src ./src
RUN ./gradlew --no-daemon bootJar

FROM eclipse-temurin:25-jre
RUN useradd --system --uid 10001 --home-dir /app --shell /usr/sbin/nologin vetcat
WORKDIR /app
COPY --from=build /app/build/libs/*.jar app.jar
USER vetcat
# Puerto por defecto de Spring Boot. Se cambia con SERVER_PORT: en local los
# scripts usan 8090 porque Keycloak ocupa el 8080.
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]

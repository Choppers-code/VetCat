# Imagen única de la ENTREGA LOCAL: PostgreSQL, Keycloak, Mailpit, la API y la
# consola en un solo contenedor, con los datos de demo. No es la forma de
# desplegar VetCat (para eso están el compose y las imágenes por servicio).
#
# No se construye a mano: `construir.ps1` arma el contexto (consola compilada y
# volcados de la demo) y saca una imagen por arquitectura.
#
# Lo que es Java (la API y la optimización de Keycloak) se compila en la
# arquitectura de quien construye: así la imagen para Mac con chip Apple no
# depende de emular una JVM al construirla.

FROM --platform=$BUILDPLATFORM eclipse-temurin:25-jdk@sha256:52caa0722fa695e3a66e032aaae9d3aac46662fdb8b63dfa81456050226eed75 AS api
WORKDIR /app
COPY backend/gradlew backend/settings.gradle.kts backend/build.gradle.kts ./
COPY backend/gradle ./gradle
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && ./gradlew --no-daemon dependencies
COPY backend/src ./src
RUN ./gradlew --no-daemon bootJar

FROM --platform=$BUILDPLATFORM quay.io/keycloak/keycloak:26.8.2 AS keycloak
RUN /opt/keycloak/bin/kc.sh build --db=postgres --cache=local --health-enabled=true

FROM eclipse-temurin:25-jre@sha256:dfc3c9a1ed9f76349636383b3d207457dbf79738a392d6318a02a4f893931658 AS java
FROM axllent/mailpit:v1.33.1 AS mailpit

FROM postgres:17.11
RUN apt-get update \
 && apt-get install -y --no-install-recommends nginx-light \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 --home-dir /opt/vetcat --shell /usr/sbin/nologin vetcat

ENV JAVA_HOME=/opt/java
ENV PATH=/opt/java/bin:$PATH
COPY --from=java /opt/java/openjdk /opt/java
COPY --from=mailpit /mailpit /usr/local/bin/mailpit
COPY --from=keycloak --chown=10001 /opt/keycloak /opt/keycloak
COPY --chown=10001 keycloak-themes/vetcat /opt/keycloak/themes/vetcat

WORKDIR /opt/vetcat
COPY --from=api /app/build/libs/*.jar app.jar
# MigradorTenant las aplica al dar de alta una clínica nueva.
COPY database/migrations/tenant ./database/migrations/tenant
COPY consola ./consola
COPY datos ./datos
COPY init.sql base.env nginx.conf arranque.sh ./
# El contexto puede salir de Windows: los scripts tienen que ir con fin de línea LF.
RUN sed -i 's/\r$//' arranque.sh base.env nginx.conf init.sql

VOLUME /var/lib/vetcat
EXPOSE 8080 8081 8090 8025
HEALTHCHECK --interval=15s --timeout=5s --start-period=180s --retries=5 \
  CMD ["bash", "-c", "test -f /tmp/listo && exec 3<>/dev/tcp/127.0.0.1/8090"]
ENTRYPOINT ["bash", "/opt/vetcat/arranque.sh"]

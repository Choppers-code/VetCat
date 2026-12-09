plugins {
    java
    id("org.springframework.boot") version "4.1.0"
    id("io.spring.dependency-management") version "1.1.7"
    id("com.diffplug.spotless") version "7.2.1"
}

group = "com.vetcat"
version = "0.1.0"

java {
    // La versión de Java no depende de la máquina de cada quien (ADR-0002).
    toolchain {
        languageVersion = JavaLanguageVersion.of(25)
    }
}

repositories {
    mavenCentral()
}

dependencies {
    implementation("org.springframework.boot:spring-boot-starter")
    implementation("org.springframework.boot:spring-boot-starter-web")
    implementation("org.springframework.boot:spring-boot-starter-validation")
    implementation("org.springframework.boot:spring-boot-starter-data-jpa")
    implementation("org.springframework.boot:spring-boot-starter-security")
    // Solo /actuator/health, para el HEALTHCHECK de la imagen y el balanceador (#12).
    implementation("org.springframework.boot:spring-boot-starter-actuator")
    // Correo saliente de las invitaciones al portal (#529).
    implementation("org.springframework.boot:spring-boot-starter-mail")
    implementation("org.springframework.boot:spring-boot-starter-oauth2-resource-server")
    implementation("com.zaxxer:HikariCP")
    implementation("org.flywaydb:flyway-core")
    // PDF de recetas y comprobantes, generado al vuelo (ADR-0012).
    implementation("com.github.librepdf:openpdf:3.0.5")
    runtimeOnly("org.flywaydb:flyway-database-postgresql")
    runtimeOnly("org.postgresql:postgresql")

    testImplementation("org.springframework.boot:spring-boot-starter-test")
    testImplementation("org.springframework.boot:spring-boot-starter-webmvc-test")
    testImplementation("com.tngtech.archunit:archunit:1.4.1")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
    testImplementation("org.testcontainers:testcontainers-junit-jupiter:2.0.5")
    testImplementation("org.testcontainers:testcontainers-postgresql:2.0.5")
}

spotless {
    java {
        target("src/**/*.java")
        googleJavaFormat("1.28.0")
    }
    kotlinGradle {
        target("*.gradle.kts")
        ktlint()
    }
}

tasks.withType<Test> {
    useJUnitPlatform()
    // Varias clases @SpringBootTest con Testcontainers acumulan contextos; el heap
    // por defecto del proceso de pruebas se agota (issue #429).
    maxHeapSize = "2g"
    // En el CI no hay reporte HTML que abrir: la causa completa de cada fallo va a la consola.
    testLogging {
        events("failed")
        exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL
    }
}

# Stage 1: Build with Maven & JDK 21 (discarded from final image)
FROM maven:3.9.9-eclipse-temurin-21-alpine AS builder
WORKDIR /build

# Copy pom.xml first to leverage Docker layer caching for Maven dependencies
COPY pom.xml checkstyle.xml ./
RUN mvn -B dependency:go-offline

COPY src ./src
RUN mvn -B clean package -DskipTests

# Stage 2: Minimal, hardened JRE-only runtime image (non-root)
FROM eclipse-temurin:21-jre-alpine AS runtime

# Patch Alpine OS packages at build time to minimize CVE surface
RUN apk update && apk upgrade --no-cache \
    && addgroup -g 10001 -S appgroup \
    && adduser -u 10001 -S appuser -G appgroup

WORKDIR /app
COPY --from=builder --chown=10001:10001 /build/target/app.jar /app/app.jar

# Enforce non-root execution (matches K8s runAsNonRoot: true, runAsUser: 10001)
USER 10001:10001
EXPOSE 8080

# Container-aware JVM flags + exec form so PID 1 receives SIGTERM for graceful shutdown
ENTRYPOINT ["java", \
  "-XX:MaxRAMPercentage=75.0", \
  "-XX:+ExitOnOutOfMemoryError", \
  "-Djava.security.egd=file:/dev/./urandom", \
  "-jar", "/app/app.jar"]

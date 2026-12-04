FROM gradle:8.11.1-jdk21-alpine AS builder
WORKDIR /app

COPY settings.gradle.kts build.gradle.kts ./
RUN gradle dependencies --no-daemon || true

COPY src ./src
RUN gradle test bootJar --no-daemon

FROM eclipse-temurin:21-jre-alpine
RUN apk add --no-cache curl
WORKDIR /app
COPY --from=builder /app/build/libs/*.jar app.jar
EXPOSE 8099
ENV HTTP_PORT=8099
ENTRYPOINT ["java", "-jar", "app.jar"]

FROM gradle:8.11.1-jdk21-alpine AS builder
WORKDIR /app
ENV GRADLE_USER_HOME=/home/gradle/.gradle

COPY settings.gradle.kts build.gradle.kts ./
RUN --mount=type=cache,target=/home/gradle/.gradle,sharing=locked,mode=0777 \
    gradle dependencies --no-daemon --parallel || true

COPY src ./src
RUN --mount=type=cache,target=/home/gradle/.gradle,sharing=locked,mode=0777 \
    gradle test bootJar --no-daemon --parallel --build-cache

FROM eclipse-temurin:21-jre-alpine
RUN apk add --no-cache curl
WORKDIR /app
COPY --from=builder /app/build/libs/*.jar app.jar
EXPOSE 8099
ENV HTTP_PORT=8099
ENTRYPOINT ["java", "-jar", "app.jar"]

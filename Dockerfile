## build stage ##
FROM maven:3.5.3-jdk-8-alpine AS build

WORKDIR /app

COPY pom.xml .
RUN mvn -B -q dependency:go-offline

COPY src ./src

RUN mvn -B -q package -DskipTests=true

## run stage ##
FROM alpine:3.24.4

RUN apk add --no-cache openjdk8-jre \
    && adduser -D shoeshop

WORKDIR /run
COPY --from=build /app/target/shoe-ShoppingCart-0.0.1-SNAPSHOT.jar /run/app.jar
RUN chown -R shoeshop:shoeshop /run

USER shoeshop

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=3 \
    CMD wget -q -O /dev/null http://localhost:8080/ || exit 1

ENTRYPOINT ["java", "-jar", "/run/app.jar"]

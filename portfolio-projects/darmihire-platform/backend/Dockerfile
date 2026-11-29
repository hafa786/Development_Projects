# =========================================================
# BUILD STAGE
# =========================================================

FROM eclipse-temurin:21-jdk-alpine AS builder

WORKDIR /app

COPY .mvn/ .mvn/
COPY mvnw pom.xml ./

RUN chmod +x mvnw

# Download dependencies separately for better Docker caching
RUN ./mvnw dependency:go-offline -B

COPY src ./src

RUN ./mvnw clean package -DskipTests


# =========================================================
# RUNTIME STAGE
# =========================================================

FROM eclipse-temurin:21-jre-alpine

WORKDIR /app

# Run the application as a non-root user
RUN addgroup -S darmihire \
    && adduser -S darmihire -G darmihire

COPY --from=builder /app/target/*.jar app.jar

RUN chown darmihire:darmihire /app/app.jar

USER darmihire

EXPOSE 8080

ENV JAVA_OPTS=""

ENTRYPOINT ["sh", "-c", "java $JAVA_OPTS -jar /app/app.jar"]
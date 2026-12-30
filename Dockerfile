FROM maven:3.9-eclipse-temurin-21
WORKDIR /app
COPY . .
RUN mvn -q clean package
CMD ["sh","-c","mkdir -p data && java -Dserver.port=${PORT:-8080} -jar target/bharat-trust-log-1.0.0.jar"]

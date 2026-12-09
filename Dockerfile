## build stage ##
FROM maven:3.5.3-jdk-8-alpine AS build

WORKDIR /app

# Copy pom.xml TRƯỚC và tải dependency riêng:
# nếu chỉ sửa code trong src/ thì layer này được cache -> build nhanh hơn nhiều.
COPY pom.xml .
RUN mvn -B -q dependency:go-offline

COPY src ./src
# "package" là đủ để tạo jar; "install" còn copy jar vào ~/.m2 (không cần thiết)
RUN mvn -B -q package -DskipTests=true

## run stage ##
FROM alpine:3.24.4

# Chỉ cài JRE (chạy app không cần JDK) -> image nhỏ hơn
RUN apk add --no-cache openjdk8-jre \
    && adduser -D shoeshop

WORKDIR /run
COPY --from=build /app/target/shoe-ShoppingCart-0.0.1-SNAPSHOT.jar /run/app.jar
RUN chown -R shoeshop:shoeshop /run

# Không chạy bằng root
USER shoeshop

EXPOSE 8080

# Trang chủ "/" có truy vấn DB, nên trả 200 nghĩa là cả app lẫn kết nối DB đều sống.
# start-period: chờ Spring Boot khởi động, trong thời gian này lần fail chưa bị tính.
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=3 \
    CMD wget -q -O /dev/null http://localhost:8080/ || exit 1

# Dạng exec (mảng JSON): java là tiến trình chính (PID 1), nhận được SIGTERM khi
# `docker stop` -> tắt app gọn gàng. Dạng shell (không có []) thì KHÔNG được như vậy.
ENTRYPOINT ["java", "-jar", "/run/app.jar"]

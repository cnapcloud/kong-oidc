-- 사용자 생성
CREATE USER keycloak WITH PASSWORD 'password';
CREATE USER kong WITH PASSWORD 'password';

-- 데이터베이스 생성
CREATE DATABASE kong OWNER kong;
CREATE DATABASE keycloak OWNER keycloak;

-- 권한 설정 (필요 시)
GRANT ALL PRIVILEGES ON DATABASE kong TO kong;
GRANT ALL PRIVILEGES ON DATABASE keycloak TO keycloak;
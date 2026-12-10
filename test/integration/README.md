# Integration test

## 1. 환경 구성

```shell
# build image to kong_oidc:latest
make build

# create containers for kong oidc service
cd test/integration
docker-compose up postgres_db redis -d
docker-compose run --rm kong kong migrations bootstrap
docker-compose up -d

# Keycloak이 뜬 뒤(http://localhost:8080) master realm의 HTTPS 요구를 끈다.
# http://localhost:8080로 container port mapping에 접근해도 출발지 주소 144.202.100.225로
# 생겨나 keycloak이 external 접근으로 인식하여 HTTPS 요구는 문제 해결
docker-compose exec keycloak sh -c '/opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" && /opt/keycloak/bin/kcadm.sh update realms/master -s sslRequired=NONE'

python3 -m venv .venv

# setup keycloak configuration: client id, secret
source .venv/bin/activate
pip install -r requirements.txt
# host_ip to access keycloak in a container
export IP=192.168.0.75
python3 setup.py
```

- OIDC test: <http://localhost:8000/httpbin> (Keycloak login: `admin` / `password`)
- Kong Manager: <http://localhost:8002>

## 2. OIDC 플러그인 등록

### 2.1 Keycloak 관련 변수

```shell
KEYCLOAK_HOST="192.168.0.75"
KEYCLOAK_PORT="8080"
KEYCLOAK_REALM="internal"
CLIENT_ID="kong"
CLIENT_SECRET="<client-secret>"   # setup.py가 Keycloak에 만든 client의 secret
USERNAME="admin"
PASSWORD="password"

DISCOVERY_URL="http://${KEYCLOAK_HOST}:${KEYCLOAK_PORT}/realms/${KEYCLOAK_REALM}/.well-known/openid-configuration"
TOKEN_ENDPOINT="http://${KEYCLOAK_HOST}:${KEYCLOAK_PORT}/realms/${KEYCLOAK_REALM}/protocol/openid-connect/token"
INTROSPECT_ENDPOINT="${TOKEN_ENDPOINT}/introspect"
```

### 2.2 OIDC Plugin (browser)

```shell
curl -s -X POST http://127.0.0.1:8001/services/httpbin/plugins \
  -d name=oidc \
  -d config.client_id=$CLIENT_ID \
  -d config.client_secret=$CLIENT_SECRET \
  -d config.discovery=$DISCOVERY_URL \
  | jq
```

### 2.3 OIDC Plugin (bearer-only)

```shell
curl -s -X POST http://127.0.0.1:8001/services/httpbin_bo/plugins \
  -d name=oidc \
  -d config.client_id=$CLIENT_ID \
  -d config.client_secret=$CLIENT_SECRET \
  -d config.discovery=$DISCOVERY_URL \
  -d config.bearer_only=yes \
  -d config.introspection_endpoint=$INTROSPECT_ENDPOINT \
  | jq
```

### 2.4 토큰 발급

```shell
export access_token=$(curl -s -X POST "$TOKEN_ENDPOINT" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode 'grant_type=password' \
  --data-urlencode "client_id=$CLIENT_ID" \
  --data-urlencode "client_secret=$CLIENT_SECRET" \
  --data-urlencode 'username='$USERNAME \
  --data-urlencode 'password='$PASSWORD \
  --data-urlencode 'scope=openid' \
  | jq -r .access_token)
```

### 2.5 토큰 검사

```shell
curl -X POST "$INTROSPECT_ENDPOINT" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -u "$CLIENT_ID:$CLIENT_SECRET" \
  -d "token=${access_token}" \
  | jq
```

### 2.6 API 호출

```shell
curl http://127.0.0.1:8000/bo \
  --header "Authorization: Bearer ${access_token}"
```

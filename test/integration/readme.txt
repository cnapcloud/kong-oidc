1. integration test
# build image to kong_oidc:latest
make build

# create containers for kong oidc service
cd test/integration
docker-compose up postgres_db redis -d
docker-compose run --rm kong kong migrations bootstrap
docker-compose up -d
python3 -m venv .venv

# setup keycloak configuration: client id, secret
source .venv/bin/activate
pip install -r requirements.txt
export IP=192.168.0.75 # host_ip to access keycloak in a container
python3 setup.py

# oidc test
http://localhost:8000/httpbin
keycloak login: admin/password

# kong configuration ui 
http://localhost:8002 (kong manager)


2. oidc plugin 등록

2.1 Keycloak 관련 변수
KEYCLOAK_HOST="192.168.0.75"
KEYCLOAK_PORT="8080"
KEYCLOAK_REALM="internal"
CLIENT_ID="kong"
CLIENT_SECRET="DupwanfOEok1Vm0799STduVAvZm8B8TQ"
USERNAME="admin"
PASSWORD="password"

DISCOVERY_URL="http://${KEYCLOAK_HOST}:${KEYCLOAK_PORT}/realms/${KEYCLOAK_REALM}/.well-known/openid-configuration"
TOKEN_ENDPOINT="http://${KEYCLOAK_HOST}:${KEYCLOAK_PORT}/realms/${KEYCLOAK_REALM}/protocol/openid-connect/token"
INTROSPECT_ENDPOINT="${TOKEN_ENDPOINT}/introspect"

2.2 OIDC Plugin (browser)
curl -s -X POST http://127.0.0.1:8001/services/httpbin/plugins \
  -d name=oidc \
  -d config.client_id=$CLIENT_ID \
  -d config.client_secret=$CLIENT_SECRET \
  -d config.discovery=$DISCOVERY_URL \
  | jq

2.3 OIDC Plugin (bearer-only)
curl -s -X POST http://127.0.0.1:8001/services/httpbin_bo/plugins \
  -d name=oidc \
  -d config.client_id=$CLIENT_ID \
  -d config.client_secret=$CLIENT_SECRET \
  -d config.discovery=$DISCOVERY_URL \
  -d config.bearer_only=yes \
  -d config.introspection_endpoint=$INTROSPECT_ENDPOINT \
  | jq

2.4 토큰 발급
export access_token=$(curl -s -X POST "$TOKEN_ENDPOINT" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode 'grant_type=password' \
  --data-urlencode "client_id=$CLIENT_ID" \
  --data-urlencode "client_secret=$CLIENT_SECRET" \
  --data-urlencode 'username='$USERNAME \
  --data-urlencode 'password='$PASSWORD \
  --data-urlencode 'scope=openid' \
  | jq -r .access_token)

2.5 토큰 검사
curl -X POST "$INTROSPECT_ENDPOINT" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -u "$CLIENT_ID:$CLIENT_SECRET" \
  -d "token=${access_token}" \
  | jq

2.6 API 호출
curl http://127.0.0.1:8000/bo \
  --header "Authorization: Bearer ${access_token}"


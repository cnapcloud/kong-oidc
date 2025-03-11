# Notes
This repository contains a customized version of the OIDC and cookie-to-header plugins for Kong 3.9, developed by modifying and extending the following public repositories:

- [revomatico/kong-oidc](https://github.com/revomatico/kong-oidc)
- [revomatico/docker-kong-oidc](https://github.com/revomatico/docker-kong-oidc)
- [zmartzone/lua-resty-openidc](https://github.com/zmartzone/lua-resty-openidc)

## Overview
This project customizes and extends the revomatico OIDC plugin to ensure compatibility and enhanced functionality with Kong 3.9. The plugin enables OpenID Connect (OIDC) authentication for Kong, making it possible to integrate with identity providers (IdPs) such as Keycloak, Auth0, or any OIDC-compliant provider.

## Features
- OIDC authentication support
- Cookie to header support
- Built and tested for Kong 3.9
- Docker image build

# What is Kong OIDC plugin

**kong-oidc** is a plugin for [Kong](https://github.com/Mashape/kong) implementing the
[OpenID Connect](http://openid.net/specs/openid-connect-core-1_0.html) Relying Party (RP) functionality.

It authenticates users against an OpenID Connect Provider using
[OpenID Connect Discovery](http://openid.net/specs/openid-connect-discovery-1_0.html)
and the Basic Client Profile (i.e. the Authorization Code flow).

It maintains sessions for authenticated users by leveraging `lua-resty-openidc` thus offering
a configurable choice between storing the session state in a client-side browser cookie or use
in of the server-side storage mechanisms `shared-memory|memcache|redis`.

> **Note:** at the moment, there is an issue using memcached/redis, probably due to session locking: the sessions freeze. Help to debug this is appreciated. I am currently using shared memory to store sessions.

It supports server-wide caching of resolved Discovery documents and validated Access Tokens.

It can be used as a reverse proxy terminating OAuth/OpenID Connect in front of an origin server so that
the origin server/services can be protected with the relevant standards without implementing those on
the server itself.

The introspection functionality adds capability for already authenticated users and/or applications that
already possess access token to go through kong. The actual token verification is then done by Resource Server.

## How does it work

The diagram below shows the message exchange between the involved parties.

![alt Kong OIDC flow](docs/kong_oidc_flow.png)

The `X-Userinfo` header contains the payload from the Userinfo Endpoint

```json
X-Userinfo: {"preferred_username":"alice","id":"60f65308-3510-40ca-83f0-e9c0151cc680","sub":"60f65308-3510-40ca-83f0-e9c0151cc680"}
```

The plugin also sets the `ngx.ctx.authenticated_credential` variable, which can be using in other Kong plugins:

```lua
ngx.ctx.authenticated_credential = {
    id = "60f65308-3510-40ca-83f0-e9c0151cc680",   -- sub field from Userinfo
    username = "alice"                             -- preferred_username from Userinfo
}
```

For successfully authenticated request, possible (anonymous) consumer identity set by higher priority plugin is cleared as part of setting the credentials.

The plugin will try to retrieve the user's groups from a field in the token (default `groups`) and set `kong.ctx.shared.authenticated_groups` so that Kong authorization plugins can make decisions based on the user's group membership.

## Dependencies

**kong-oidc** depends on the following package:

- [`lua-resty-openidc`](https://github.com/zmartzone/lua-resty-openidc/)

## Build image
To build, test, and push the customized Kong image with the OIDC plugin, use the following commands:

```
IMAGE_ORG= 
IMAGE_REPOSITORY=${IMAGE_ORG}/kong-oidc
IMAGE_VERSION=3.9
make image
make test
make push
```

## Usage

Here is an example of how to run the customized Kong image with Docker Compose:

```
 kong:
    image: kong_oidc${KONG_TAG}
    ports:
      - 8000:8000
      - 8443:8443
      - 8001:8001
      - 8002:8002
      - 8444:8444
    environment:
      KONG_LOG_LEVEL: info
      KONG_PLUGINS: bundled,oidc,cookies-to-headers
      KONG_X_SESSION_COMPRESSOR: zlib
      KONG_NGINX_LARGE_CLIENT_HEADER_BUFFERS: "4 16k"
      KONG_X_SESSION_STORAGE: redis
      KONG_X_SESSION_REDIS_HOST: redis
      KONG_X_SESSION_REDIS_PASSWORD: redis
      KONG_DB_UPDATE_FREQUENCY: "5"
      KONG_DB_UPDATE_PROPAGATION: "0"
      KONG_DB_CACHE_TTL: "3600"
      KONG_DATABASE:    postgres
      KONG_PG_HOST:     postgres_db
      KONG_PG_DATABASE: ${KONG_DB_NAME}
      KONG_PG_USER:     ${KONG_DB_USER}
      KONG_PG_PASSWORD: ${KONG_DB_PW}
      KONG_ADMIN_LISTEN: 0.0.0.0:${KONG_HTTP_ADMIN_PORT}
      KONG_PROXY_LISTEN: 0.0.0.0:${KONG_HTTP_PROXY_PORT}
      KONG_PROXY_ACCESS_LOG: /dev/stdout
      KONG_ADMIN_ACCESS_LOG: /dev/stdout
      KONG_PROXY_ERROR_LOG:  /dev/stderr
      KONG_ADMIN_ERROR_LOG:  /dev/stderr
    depends_on:
      - postgres_db
      - redis
```
This configuration runs Kong with the oidc and cookies-to-headers plugins, and connects to Redis for session storage and PostgreSQL for the database.

> For a full working example and more detailed configuration, refer to the test/integration/docker-compose.yaml file in this repository.


### Parameters

| Parameter                                   | Default                                    | Required | description                                                                                                                                                                             |
| ------------------------------------------- | ------------------------------------------ | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`                                      |                                            | true     | plugin name, has to be `oidc`                                                                                                                                                           |
| `config.client_id`                          |                                            | true     | OIDC Client ID                                                                                                                                                                          |
| `config.client_secret`                      |                                            | true     | OIDC Client secret                                                                                                                                                                      |
| `config.discovery`                          | <https://.well-known/openid-configuration> | false    | OIDC Discovery Endpoint (`/.well-known/openid-configuration`)                                                                                                                           |
| `config.scope`                              | openid                                     | false    | OAuth2 Token scope. To use OIDC it has to contains the `openid` scope                                                                                                                   |
| `config.ssl_verify`                         | false                                      | false    | Enable SSL verification to OIDC Provider                                                                                                                                                |
| `config.session_secret`                     |                                            | false    | Additional parameter, which is used to encrypt the session cookie. Needs to be random                                                                                                   |
| `config.introspection_endpoint`             |                                            | false    | Token introspection endpoint                                                                                                                                                            |
| `config.timeout`                            |                                            | false    | OIDC endpoint calls timeout                                                                                                                                                             |
| `config.introspection_endpoint_auth_method` | client_secret_basic                        | false    | Token introspection authentication method. `resty-openidc` supports `client_secret_(basic\|post)`                                                                                       |
| `config.bearer_only`                        | no                                         | false    | Only introspect tokens without redirecting                                                                                                                                              |
| `config.realm`                              | kong                                       | false    | Realm used in WWW-Authenticate response header                                                                                                                                          |
| `config.logout_path`                        | /logout                                    | false    | Absolute path used to logout from the OIDC RP                                                                                                                                           |
| `config.unauth_action`                      | auth                                       | false    | What action to take when unauthenticated <br> - `auth` to redirect to the login page and attempt (re)authenticatation,<br> - `deny` to stop with 401                                    |
| `config.recovery_page_path`                 |                                            | false    | Path of a recovery page to redirect the user when error occurs (except 401). To not show any error, you can use '/' to redirect immediately home. The error will be logged server side. |
| `config.ignore_auth_filters`                |                                            | false    | A comma-separated list of endpoints to bypass authentication for                                                                                                                        |
| `config.redirect_uri`                       |                                            | false    | A relative or absolute URI the OP will redirect to after successful authentication                                                                                                      |
| `config.userinfo_header_name`               | `X-Userinfo`                               | false    | The name of the HTTP header to use when passing the UserInfo to the upstream server                                                                                                     |
| `config.id_token_header_name`               | `X-ID-Token`                               | false    | The name of the HTTP header to use when passing the ID Token to the upstream server                                                                                                     |
| `config.access_token_header_name`           | `X-Access-Token`                           | false    | The name of the HTTP header to use when passing the Access Token to the upstream server                                                                                                 |
| `config.access_token_as_bearer`             | no                                         | false    | Whether or not the access token should be passed as a Bearer token                                                                                                                      |
| `config.disable_userinfo_header`            | no                                         | false    | Disable passing the Userinfo to the upstream server                                                                                                                                     |
| `config.disable_id_token_header`            | no                                         | false    | Disable passing the ID Token to the upstream server                                                                                                                                     |
| `config.disable_access_token_header`        | no                                         | false    | Disable passing the Access Token to the upstream server                                                                                                                                 |
| `config.groups_claim`                       | groups                                     | false    | Name of the claim in the token to get groups from                                                                                                                                       |
| `config.skip_already_auth_requests`         | no                                         | false    | Ignore requests where credentials have already been set by a higher priority plugin such as basic-auth                                                                                  |
| `config.bearer_jwt_auth_enable`             | no                                         | false    | Authenticate based on JWT (ID) token provided in Authorization (Bearer) header. Checks iss, sub, aud, exp, iat (as in ID token). `config.discovery` must be defined to discover JWKS    |
| `config.bearer_jwt_auth_allowed_auds`       |                                            | false    | List of JWT token `aud` values allowed when validating JWT token in Authorization header. If not provided, uses value from `config.client_id`                                           |
| `config.bearer_jwt_auth_signing_algs`       | [ 'RS256' ]                                | false    | List of allowed signing algorithms for Authorization header JWT token validation. Must match to OIDC provider and `resty-openidc` supported algorithms                                  |
| `config.header_names`                       |                                            | false    | List of custom upstream HTTP headers to be added based on claims. Must have same number of elements as `config.header_claims`. Example: `[ 'x-oidc-email', 'x-oidc-email-verified' ]`   |
| `config.header_claims`                      |                                            | false    | List of claims to be used as source for custom upstream headers. Claims are sourced from Userinfo, ID Token, Bearer JWT, Introspection, depending on auth method.  Use only claims containing simple string values. Example: `[ 'email', 'email_verified'` |
| `config.http_proxy` || false | http proxy url |
| `config.https_proxy` || false | https proxy url (only supports url format __http__://proxy and not __https__://proxy) |

### Enabling kong-oidc

To enable the plugin only for one API:

```http
POST /services/<service_id>/plugins/ HTTP/1.1
Host: localhost:8001
Content-Type: application/x-www-form-urlencoded
Cache-Control: no-cache

name=oidc&config.client_id=kong-oidc&config.client_secret=29d98bf7-168c-4874-b8e9-9ba5e7382fa0&config.discovery=https%3A%2F%2F<oidc_provider>%2F.well-known%2Fopenid-configuration
```

To enable the plugin globally:

```http
POST /plugins HTTP/1.1
Host: localhost:8001
Content-Type: application/x-www-form-urlencoded
Cache-Control: no-cache

name=oidc&config.client_id=kong-oidc&config.client_secret=29d98bf7-168c-4874-b8e9-9ba5e7382fa0&config.discovery=https%3A%2F%2F<oidc_provider>%2F.well-known%2Fopenid-configuration
```

A successful response:

```http
HTTP/1.1 201 Created
Date: Tue, 24 Oct 2017 19:37:38 GMT
Content-Type: application/json; charset=utf-8
Transfer-Encoding: chunked
Connection: keep-alive
Access-Control-Allow-Origin: *
Server: kong/0.11.0

{
    "created_at": 1508871239797,
    "config": {
        "response_type": "code",
        "client_id": "kong-oidc",
        "discovery": "https://<oidc_provider>/.well-known/openid-configuration",
        "scope": "openid",
        "ssl_verify": "no",
        "client_secret": "29d98bf7-168c-4874-b8e9-9ba5e7382fa0",
        "token_endpoint_auth_method": "client_secret_post"
    },
    "id": "58cc119b-e5d0-4908-8929-7d6ed73cb7de",
    "enabled": true,
    "name": "oidc",
    "api_id": "32625081-c712-4c46-b16a-5d6d9081f85f"
}
```

### Upstream API request

For successfully authenticated request, the plugin will set upstream header `X-Credential-Identifier` to contain `sub` claim from user info, ID token or introspection result. Header `X-Anonymous-Consumer` is cleared.

The plugin adds a additional `X-Userinfo`, `X-Access-Token` and `X-Id-Token` headers to the upstream request, which can be consumer by upstream server. All of them are base64 encoded:

```http
GET / HTTP/1.1
Host: netcat:9000
Connection: keep-alive
X-Forwarded-For: 172.19.0.1
X-Forwarded-Proto: http
X-Forwarded-Host: localhost
X-Forwarded-Port: 8000
X-Real-IP: 172.19.0.1
Cache-Control: max-age=0
User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/61.0.3163.100 Safari/537.36
Upgrade-Insecure-Requests: 1
Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,image/apng,*/*;q=0.8
Accept-Encoding: gzip, deflate
Accept-Language: pl-PL,pl;q=0.8,en-US;q=0.6,en;q=0.4
Cookie: session=KOn1am4mhQLKazlCA.....
X-Userinfo: eyJnaXZlbl9uYW1lIjoixITEmMWaw5PFgcW7xbnEhiIsInN1YiI6ImM4NThiYzAxLTBiM2ItNDQzNy1hMGVlLWE1ZTY0ODkwMDE5ZCIsInByZWZlcnJlZF91c2VybmFtZSI6ImFkbWluIiwibmFtZSI6IsSExJjFmsOTxYHFu8W5xIYiLCJ1c2VybmFtZSI6ImFkbWluIiwiaWQiOiJjODU4YmMwMS0wYjNiLTQ0MzctYTBlZS1hNWU2NDg5MDAxOWQifQ==
X-Access-Token: eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJGenFSY0N1Ry13dzlrQUJBVng1ZG9sT2ZwTFhBNWZiRGFlVDRiemtnSzZRIn0.eyJqdGkiOiIxYjhmYzlkMC1jMjlmLTQwY2ItYWM4OC1kNzMyY2FkODcxY2IiLCJleHAiOjE1NDg1MTA4MjksIm5iZiI6MCwiaWF0IjoxNTQ4NTEwNzY5LCJpc3MiOiJodHRwOi8vMTkyLjE2OC4wLjk6ODA4MC9hdXRoL3JlYWxtcy9tYXN0ZXIiLCJhdWQiOlsibWFzdGVyLXJlYWxtIiwiYWNjb3VudCJdLCJzdWIiOiJhNmE3OGQ5MS01NDk0LTRjZTMtOTU1NS04NzhhMTg1Y2E0YjkiLCJ0eXAiOiJCZWFyZXIiLCJhenAiOiJrb25nIiwibm9uY2UiOiJmNGRkNDU2YzBjZTY4ZmFmYWJmNGY4ZDA3YjQ0YWE4NiIsImF1dGhfdGltZSI6…IiwibWFuYWdlLWFjY291bnQtbGlua3MiLCJ2aWV3LXByb2ZpbGUiXX19LCJzY29wZSI6Im9wZW5pZCBwcm9maWxlIGVtYWlsIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJwcmVmZXJyZWRfdXNlcm5hbWUiOiJhZG1pbiJ9.GWuguFjSEDGxw_vbD04UMKxtai15BE2lwBO0YkSzp-NKZ2SxAzl0nyhZxpP0VTzk712nQ8f_If5-mQBf_rqEVnOraDmX5NOXP0B8AoaS1jsdq4EomrhZGqlWmuaV71Cnqrw66iaouBR_6Q0s8bgc1FpCPyACM4VWs57CBdTrAZ2iv8dau5ODkbEvSgIgoLgBbUvjRKz1H0KyeBcXlVSgHJ_2zB9q2HvidBsQEIwTP8sWc6er-5AltLbV8ceBg5OaZ4xHoramMoz2xW-ttjIujS382QQn3iekNByb62O2cssTP3UYC747ehXReCrNZmDA6ecdnv8vOfIem3xNEnEmQw
X-Id-Token: eyJuYmYiOjAsImF6cCI6ImtvbmciLCJpYXQiOjE1NDg1MTA3NjksImlzcyI6Imh0dHA6XC9cLzE5Mi4xNjguMC45OjgwODBcL2F1dGhcL3JlYWxtc1wvbWFzdGVyIiwiYXVkIjoia29uZyIsIm5vbmNlIjoiZjRkZDQ1NmMwY2U2OGZhZmFiZjRmOGQwN2I0NGFhODYiLCJwcmVmZXJyZWRfdXNlcm5hbWUiOiJhZG1pbiIsImF1dGhfdGltZSI6MTU0ODUxMDY5NywiYWNyIjoiMSIsInNlc3Npb25fc3RhdGUiOiJiNDZmODU2Ny0zODA3LTQ0YmMtYmU1Mi1iMTNiNWQzODI5MTQiLCJleHAiOjE1NDg1MTA4MjksImVtYWlsX3ZlcmlmaWVkIjpmYWxzZSwianRpIjoiMjI1ZDRhNDItM2Y3ZC00Y2I2LTkxMmMtOGNkYzM0Y2JiNTk2Iiwic3ViIjoiYTZhNzhkOTEtNTQ5NC00Y2UzLTk1NTUtODc4YTE4NWNhNGI5IiwidHlwIjoiSUQifQ==
```

### Standard OpenID Connect Scopes and Claims

The OpenID Connect Core 1.0 profile specifies the following standard scopes and claims:

| Scope     | Claim(s)                                                                                                                               |
| --------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| `openid`  | `sub`. In an ID Token, `iss`, `aud`, `exp`, `iat` will also be provided.                                                               |
| `profile` | Typically claims like `name`, `family_name`, `given_name`, `middle_name`, `preferred_username`, `nickname`, `picture` and `updated_at` |
| `email`   | `email` and `email_verified` (_boolean_) indicating if the email address has been verified by the user                                 |

_Note that the `openid` scope is a mandatory designator scope._

#### Description of the standard claims

| Claim                | Type           | Description                                                                                                                                                 |
| -------------------- | -------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `iss`                | URI            | The Uniform Resource Identifier uniquely identifying the OpenID Connect Provider (_OP_)                                                                     |
| `aud`                | string / array | The intended audiences. For ID tokens, the identity token is one or more clients. For Access tokens, the audience is typically one or more Resource Servers |
| `nbf`                | integer        | _Not before_ timestamp in Unix Epoch time\*. May be omitted or set to 0 to indicate that the audience can disregard the claim                               |
| `exp`                | integer        | _Expires_ timestamp in Unix Epoch time\*                                                                                                                    |
| `name`               | string         | Preferred display name. Ex. `John Doe`                                                                                                                      |
| `family_name`        | string         | Last name. Ex. `Doe`                                                                                                                                        |
| `given_name`         | string         | First name. Ex. `John`                                                                                                                                      |
| `middle_name`        | string         | Middle name. Ex. `Donald`                                                                                                                                   |
| `nickname`           | string         | Nick name. Ex. `Johnny`                                                                                                                                     |
| `preferred_username` | string         | Preferred user name. Ex. `johdoe`                                                                                                                           |
| `picture`            | base64         | A Base-64 encoded picture (typically PNG or JPEG) of the subject                                                                                            |
| `updated_at`         | integer        | A timestamp in Unix Epoch time\*                                                                                                                            |

`*` (Seconds since January 1st 1970).

### Passing the Access token as a normal Bearer token

To pass the access token to the upstream server as a normal Bearer token, configure the plugin as follows:

| Key                                    | Value           |
| -------------------------------------- | --------------- |
| `config.access_token_header_name`      | `Authorization` |
| `config.access_token_as_bearer`        | `yes`           |

## Development

### Running Unit Tests

To run unit tests, run the following command:

```shell
./bin/run-unit-tests.sh
```

This may take a while for the first run, as the docker image will need to be built, but subsequent runs will be quick.

### Building the Integration Test Environment

To build the integration environment (Kong with the oidc plugin enabled, and Keycloak as the OIDC Provider), you will first need to buid kong-oidc image, and assign find your computer's IP to the environment variable `IP`. Finally, you will run the `./bin/build-env.sh` command. Here's an example:

```shell
# build image
make build

# run kong oidc test environment 
export IP=192.168.0.1
./bin/build-env.sh

# oidc test
http://localhost:8000/httpbin
keycloak login: admin/password

# kong configuration ui 
http://localhost:8002 (kong manager)
```

To tear the environment down:

```shell
./bin/teardown-env.sh
```


## 개선사항
keyclock 25.4와 연계 테스트를 하면서 oidc 관련 오픈 소스에서 발견된 버그 개선과 신규 기능 추가 사항입니다.

### Logout 지원 
 - Logout을 위해 store_enc_id_token = true 옵션을 추가 util.lua에 추가
 - Revoke Tokens On Logout 옵션의 default=yes로 변경
 - Logout Path, Redirect After Logout Uri 옵션을 required=true로 변경
 - Refresh Token 취소 후, Access Token 취소를 또 요청하면서 Keycloak에서 경고 발생
   Access Token 취소는 제거함

### Session 설정 시간 추가
- Session Name을 설정되는 서비스별로 다르게 설정하도록 변경: session_name = route_id .. "_" .. plugin_name .. "_session"
- session 설정 옵션 추가
  idletime = config.idletime or 900,    -- 기본 15분
  lifetime = config.lifetime or 3600,   -- 기본 1시간, 세션이 만들어진 후 1시간이 지나면 무조건 만료됨.
  renew    = config.renew or 600

### ID TOKEN 변경
- 브라우저 로그인 후, ID TOKEN에 시그니처를 포함하여 서비스 호출 시 전달하도록 변경

### Open Resty 모듈 개선
- Odic에 Dependencies에 있는 Open Resty 모듈을 소스 트리에 추가
- Keyclocker Endpoint Discovery 후에  Json 파싱 실패로 opts 반영이 안되는 문제 해결
- Logout에서 redirect_after_logout_with_id_token_hint 설정 시, Logout Endpoint가 Redirect URI로 설정되는 오류 개선
  이제 이 옵션은 무시하고 opts.discovery.end_session_endpoint이 존재하면 SSO 로그아웃 처리
- 서비스별로 lua-openresty-session 쿠기 세션이름을  설정, oidc 플러그인이 라우터별로 설정되더라도 세션 이름은 서비스 단위로 관리
  (Kong(Nginx) 서버는 ngx.req.get_headers()["Cookie"]에 포함된 쿠키에서 지정된 세션 이름을 찾아 세션 ID를 조회합니다.)

### 이미지 빌드 개선 
- 신속한 테스트를 위해 소스 변경 후, 바로 이미지가 빌드되도록 Dockerfile-quick 추가(make build-quick)
- Intergration test에서 docker-compose로 이 이미지를 가지고 테스트하도록 변경

### 스토리지 설정 추가
- Nginx Conf에서 세션 스토리지 설정할 수 있도록 kong/templates/nginx_kong.lua에 세션 변수 추가
- 이 정보를 oidc 플러그인은 OpenResty에서 세션정보를 해당 스토리지에 저장하도록 전달함

---
[기존 오픈소스 docker-kong-oidc의 이미지 빌드와 관련된 노트]
## Notes
- Overriding numeric values like ports via env vars: due to a limitation in the lua templating engine in openresty, they must be quoted twice: `KONG_X_VAR="'1234'"`.
- Dockerfile will patch `nginx_kong.lua` template at build time, to include `set $session_secret "$KONG_X_SESSION_SECRET";`
  - This is needed for the kong-oidc plugin to set a session secret that will later override the template string
  - See: <https://github.com/nokia/kong-oidc/issues/1>
- A common default session_secret must be defined by setting env `KONG_X_SESSION_SECRET` to a string
- To enable the plugins, set the env variable for the container with comma separated plugin values:
  - `KONG_PLUGINS=bundled,oidc`
- Default: `KONG_X_SESSION_NAME=oidc_session`

## Session: Cookie

- This is the default, but not recommended. I would recommend **shm** for a single instance, lightweight deployment.
- If you have too much information in the session (claims, etc), you may need to [increase the nginx header size](https://github.com/bungle/lua-resty-session#cookie-storage-adapter):
  - `KONG_NGINX_LARGE_CLIENT_HEADER_BUFFERS='4 16k'`
- You can also enable [session compression](https://github.com/bungle/lua-resty-session#pluggable-compressors) to reduce cookie size:
  - `KONG_X_SESSION_COMPRESSOR=zlib`

## Session: Memcached

> Instead of actual memcached, Hazelcast (that is Kubernetes aware), with memcache protocol enabled should be used.
> See <https://docs.hazelcast.org/docs/latest-dev/manual/html-single/#memcache-client>.

- Reference: <https://github.com/bungle/lua-resty-session#memcache-storage-adapter>
- To replace the default sesion storage: **cookie**, set
  - `KONG_X_SESSION_STORAGE=memcache`
- Memcached hostname is by default **memcached** (in my case installed via helm in a Kubernetes cluster)
  - Set `KONG_X_SESSION_MEMCACHE_HOST=mynewhost`
  - Alternatively, set up DNS entry for **memcached** to be resolved from within the container
- Memcached port is by default **11211**, override by setting:
  - `KONG_X_SESSION_MEMCACHE_PORT="'12345'"`
- KONG_X_SESSION_MEMCACHE_USELOCKING, default: off
- KONG_X_SESSION_MEMCACHE_SPINLOCKWAIT, default: 150
- KONG_X_SESSION_MEMCACHE_MAXLOCKWAIT, default: 30
- KONG_X_SESSION_MEMCACHE_POOL_TIMEOUT, default: 10
- KONG_X_SESSION_MEMCACHE_POOL_SIZE, default: 10
- KONG_X_SESSION_MEMCACHE_CONNECT_TIMEOUT, default 1000 (milliseconds)
- KONG_X_SESSION_MEMCACHE_SEND_TIMEOUT, default 1000 (milliseconds)
- KONG_X_SESSION_MEMCACHE_READ_TIMEOUT, default 1000 (milliseconds)

## Session: DSHM (Hazelcast + Vertex)

> This lua-resty-session implementation depends on [grrolland/ngx-distributed-shm](https://github.com/grrolland/ngx-distributed-shm) dshm.lua library.
> Recommended: Hazelcast with memcache protocol enabled (see above).

- Reference: <https://github.com/bungle/lua-resty-session#dshm-storage-adapter>
- To replace the default sesion storage: **cookie**, set
  - `KONG_X_SESSION_STORAGE=dshm`
- X_SESSION_DSHM_REGION, default: oidc_sessions
- X_SESSION_DSHM_CONNECT_TIMEOUT, default: 1000
- X_SESSION_DSHM_SEND_TIMEOUT, default: 1000
- X_SESSION_DSHM_READ_TIMEOUT, default: 1000
- X_SESSION_DSHM_HOST, default: hazelcast
- X_SESSION_DSHM_PORT, default: 4321
- X_SESSION_DSHM_POOL_NAME, default: oidc_sessions
- X_SESSION_DSHM_POOL_TIMEOUT, default: 1000
- X_SESSION_DSHM_POOL_SIZE, default: 10
- X_SESSION_DSMM_POOL_BACKLOG, default: 10

## Session: SHM

> Good for single instance. No additional software is required.

- Reference: <https://github.com/bungle/lua-resty-session#shared-dictionary-storage-adapter>
- To replace the default sesion storage: **cookie** with **shm**, set
  - `KONG_X_SESSION_STORAGE=shm`
- KONG_X_SESSION_SHM_STORE, default: oidc_sessions
- KONG_X_SESSION_SHM_STORE_SIZE, default: 5m
- KONG_X_SESSION_SHM_USELOCKING, default: no
- KONG_X_SESSION_SHM_LOCK_EXPTIME, default: 30
- KONG_X_SESSION_SHM_LOCK_TIMEOUT, default: 5
- KONG_X_SESSION_SHM_LOCK_STEP, default: 0.001
- KONG_X_SESSION_SHM_LOCK_RATIO, default: 2
- KONG_X_SESSION_SHM_LOCK_MAX_STEP, default: 0.5

## Exclude IPs from access_log

- `KONG_X_NOLOG_LIST_FILE` could be set to a file path, e.g. `/tmp/nolog.txt`
- File format is `ip 0;`. To exclude for example requests from the kubernetes probes:

    ```
    127.0.0.1 0;
    ```

## Release notes
- 2025-05-24 [3.9.0-1]
  - Bump kong to 3.9.0 and lua-resty-oidc to 1.8.0
  - Updated unit testcases and ingtegration
  - Added Makefile and Dockerfile to build image


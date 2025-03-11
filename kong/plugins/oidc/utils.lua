local cjson = require("cjson")
local constants = require "kong.constants"

local M = {}

local function parseFilters(csvFilters)
  local filters = {}
  if (not (csvFilters == nil)) and (not (csvFilters == ",")) then
    for pattern in string.gmatch(csvFilters, "[^,]+") do
      table.insert(filters, pattern)
    end
  end
  return filters
end

local function formatAsBearerToken(token)
  return "Bearer " .. token
end

function M.get_redirect_uri(ngx)
  local function drop_query()
    local uri = ngx.var.request_uri
    local x = uri:find("?")
    if x then
      return uri:sub(1, x - 1)
    else
      return uri
    end
  end

  local function tackle_slash(path)
    local args = ngx.req.get_uri_args()
    if args and args.code then
      return path
    elseif path == "/" then
      return "/cb"
    elseif path:sub(-1) == "/" then
      return path:sub(1, -2)
    else
      return path .. "/"
    end
  end

  return tackle_slash(drop_query())
end

function M.get_options(config, ngx)
  local service = kong.router.get_service()
  local service_id = service and service.id or "default_service"
  local plugin_name = config.plugin_name or "oidc"
  local session_name = service_id .. "_" .. plugin_name .. "_session"
  kong.log.info("openresty session_name: " .. session_name)

  return {
    client_id = config.client_id,
    client_secret = config.client_secret,
    discovery = config.discovery,
    introspection_endpoint = config.introspection_endpoint,
    introspection_endpoint_auth_method = config.introspection_endpoint_auth_method,
    introspection_cache_ignore = config.introspection_cache_ignore,
    timeout = config.timeout,
    bearer_only = config.bearer_only,
    realm = config.realm,
    redirect_uri = config.redirect_uri or M.get_redirect_uri(ngx),
    scope = config.scope,
    validate_scope = config.validate_scope,
    response_type = config.response_type,
    ssl_verify = config.ssl_verify,
    use_jwks = config.use_jwks,
    token_endpoint_auth_method = config.token_endpoint_auth_method,
    recovery_page_path = config.recovery_page_path,
    filters = parseFilters((config.filters or "") .. "," .. (config.ignore_auth_filters or "")),
    logout_path = config.logout_path,
    revoke_tokens_on_logout = config.revoke_tokens_on_logout == "yes",
    redirect_after_logout_uri = config.redirect_after_logout_uri,
    redirect_after_logout_with_id_token_hint = config.redirect_after_logout_with_id_token_hint == "yes",
    post_logout_redirect_uri = config.post_logout_redirect_uri,
    unauth_action = config.unauth_action,
    userinfo_header_name = config.userinfo_header_name,
    id_token_header_name = config.id_token_header_name,
    access_token_header_name = config.access_token_header_name,
    access_token_as_bearer = config.access_token_as_bearer == "yes",
    disable_userinfo_header = config.disable_userinfo_header == "yes",
    disable_id_token_header = config.disable_id_token_header == "yes",
    disable_access_token_header = config.disable_access_token_header == "yes",
    groups_claim = config.groups_claim,
    skip_already_auth_requests = config.skip_already_auth_requests == "yes",
    bearer_jwt_auth_enable = config.bearer_jwt_auth_enable == "yes",
    bearer_jwt_auth_allowed_auds = config.bearer_jwt_auth_allowed_auds,
    bearer_jwt_auth_signing_algs = config.bearer_jwt_auth_signing_algs,
    header_names = config.header_names or {},
    header_claims = config.header_claims or {},
    proxy_opts = {
      http_proxy  = config.http_proxy,
      https_proxy = config.https_proxy
    },
    discovery_cache_size = os.getenv("KONG_X_OIDC_CACHE_DISCOVERY_SIZE") or "128k",
    jwks_cache_size = os.getenv("KONG_X_OIDC_CACHE_JWKS_SIZE") or "128k",
    introspection_cache_size = os.getenv("KONG_X_OIDC_CACHE_INTROSPECTION_SIZE") or "128k",
    persist_id_token = true,
    store_enc_id_token = true,
    session = {
      cookie_name = session_name,                   -- 세션 쿠키 이름
      idling_timeout = config.idletime or 900,      -- 비활성 세션 시간 (초)
      rolling_timeout = config.lifetime or 3600,    -- 갱신 시간 (초)
      absolute_timeout = config.absolute or 86400,  -- 절대 만료 시간 (초)
    },
    lifecycle = {
          on_logout = function(session)
              return nil
          end
      }, 
  }
end

-- Function set_consumer is derived from the following kong auth plugins:
-- https://github.com/Kong/kong/blob/3.0.0/kong/plugins/ldap-auth/access.lua
-- https://github.com/Kong/kong/blob/3.0.0/kong/plugins/oauth2/access.lua
-- Copyright 2016-2022 Kong Inc. Licensed under the Apache License, Version 2.0
-- https://github.com/Kong/kong/blob/3.0.0/LICENSE
local function set_consumer(consumer, credential)
  kong.client.authenticate(consumer, credential)

  local set_header = kong.service.request.set_header
  local clear_header = kong.service.request.clear_header

  if consumer and consumer.id then
    set_header(constants.HEADERS.CONSUMER_ID, consumer.id)
  else
    clear_header(constants.HEADERS.CONSUMER_ID)
  end

  if consumer and consumer.custom_id then
    set_header(constants.HEADERS.CONSUMER_CUSTOM_ID, consumer.custom_id)
  else
    clear_header(constants.HEADERS.CONSUMER_CUSTOM_ID)
  end

  if consumer and consumer.username then
    set_header(constants.HEADERS.CONSUMER_USERNAME, consumer.username)
  else
    clear_header(constants.HEADERS.CONSUMER_USERNAME)
  end

  if credential and credential.username then
    set_header(constants.HEADERS.CREDENTIAL_IDENTIFIER, credential.username)
  else
    clear_header(constants.HEADERS.CREDENTIAL_IDENTIFIER)
  end

  if credential then
    clear_header(constants.HEADERS.ANONYMOUS)
  else
    set_header(constants.HEADERS.ANONYMOUS, true)
  end
end

function M.injectAccessToken(accessToken, headerName, bearerToken)
  ngx.log(ngx.DEBUG, "Injecting " .. headerName)
  local token = accessToken
  if (bearerToken) then
    token = formatAsBearerToken(token)
  end
  kong.service.request.set_header(headerName, token)
end

function M.injectIDToken(IdToken, headerName)
    ngx.log(ngx.DEBUG, "Injecting " .. headerName)
    local token = type(IdToken) == "table" and ngx.encode_base64(cjson.encode(IdToken)) or IdToken
    kong.service.request.set_header(headerName, token)
end

function M.setCredentials(user)
  local tmp_user = user
  tmp_user.id = user.sub
  tmp_user.username = user.preferred_username
  set_consumer(nil, tmp_user)
end

function M.injectUser(user, headerName)
  ngx.log(ngx.DEBUG, "Injecting " .. headerName)
  local userinfo = cjson.encode(user)
  kong.service.request.set_header(headerName, ngx.encode_base64(userinfo))
end

function M.injectGroups(user, claim)
  if user[claim] ~= nil then
    kong.ctx.shared.authenticated_groups = user[claim]
  end
end

function M.injectHeaders(header_names, header_claims, sources)
  if #header_names ~= #header_claims then
    kong.log.err('Different number of elements provided in header_names and header_claims. Headers will not be added.')
    return
  end
  for i = 1, #header_names do
    local header, claim
    header = header_names[i]
    claim = header_claims[i] 
    kong.service.request.clear_header(header)
    for j = 1, #sources do
      local source, claim_value
      source = sources[j]
      claim_value = source[claim]
      -- Convert table to string if claim is a table
      if type(claim_value) == "table" then
        claim_value = table.concat(claim_value, ", ")
      end
      if (source and source[claim]) then
        kong.service.request.set_header(header, claim_value)
        break
      end
    end
  end
end

function M.has_bearer_access_token()
  local header = ngx.req.get_headers()['Authorization']
  if header and header:find(" ") then
    local divider = header:find(' ')
    if string.lower(header:sub(0, divider-1)) == string.lower("Bearer") then
      return true
    end
  end
  return false
end

-- verify if tables t1 and t2 have at least one common string item
-- instead of table, also string can be provided as t1 or t2
function M.has_common_item(t1, t2)
  if t1 == nil or t2 == nil then
    return false
  end
  if type(t1) == "string" then
    t1 = { t1 }
  end
  if type(t2) == "string" then
    t2 = { t2 }
  end
  local i1, i2
  for _, i1 in pairs(t1) do
    for _, i2 in pairs(t2) do
      if type(i1) == "string" and type(i2) == "string" and i1 == i2 then
        return true
      end
    end
  end
  return false
end

function M.resty_session_config()
  local storage_type = ngx.var.session_storage or "cookie"

  local config = {
    audience = "kong",
    storage = storage_type,
    name = ngx.var.session_name or "oidc_session",
    compressor = ngx.var.session_compressor or "none",
    secret = ngx.var.session_secret or "",
  }

  local storage_configs = {
    redis = function()
      return {
        redis = {
          host = ngx.var.session_redis_host or "localhost",
          port = tonumber(ngx.var.session_redis_port) or 6379,
          database = tonumber(ngx.var.session_redis_database) or 0,
          password = ngx.var.session_redis_password or "password",
          prefix = ngx.var.session_redis_prefix or "kong_sessions",
          uselocking = (ngx.var.session_redis_uselocking or "false") == "true",
          connect_timeout = tonumber(ngx.var.session_redis_connect_timeout) or 3000,
          send_timeout = tonumber(ngx.var.session_redis_send_timeout) or 3000,
          read_timeout = tonumber(ngx.var.session_redis_read_timeout) or 3000,
          pool_size = tonumber(ngx.var.session_redis_pool_size) or 30,
          pool_timeout = tonumber(ngx.var.session_redis_pool_timeout) or 3000,
        }
      }
    end,

    shm = function()
      return {
        shm = {
          store = ngx.var.session_shm_store or "oidc_sessions",
          uselocking = (ngx.var.session_shm_uselocking or "off") == "true",
          lock_exptime = tonumber(ngx.var.session_shm_lock_exptime) or 30,
          lock_timeout = tonumber(ngx.var.session_shm_lock_timeout) or 5,
          lock_step = tonumber(ngx.var.session_shm_lock_step) or 0.001,
          lock_ratio = tonumber(ngx.var.session_shm_lock_ratio) or 2,
          lock_max_step = tonumber(ngx.var.session_shm_lock_max_step) or 0.5,
          store_size = ngx.var.session_shm_store_size or "5m",
        }
      }
    end,

    memcache = function()
      return {
        memcache = {
          host = ngx.var.session_memcache_host or "memcached",
          port = tonumber(ngx.var.session_memcache_port) or 11211,
          connect_timeout = tonumber(ngx.var.session_memcache_connect_timeout) or 1000,
          send_timeout = tonumber(ngx.var.session_memcache_send_timeout) or 1000,
          read_timeout = tonumber(ngx.var.session_memcache_read_timeout) or 1000,
          prefix = ngx.var.session_memcache_prefix or "oidc_sessions",
          uselocking = (ngx.var.session_memcache_uselocking or "off") == "true",
          spinlockwait = tonumber(ngx.var.session_memcache_spinlockwait) or 150,
          maxlockwait = tonumber(ngx.var.session_memcache_maxlockwait) or 30,
          pool_timeout = tonumber(ngx.var.session_memcache_pool_timeout) or 1000,
          pool_size = tonumber(ngx.var.session_memcache_pool_size) or 10,
        }
      }
    end,

    dshm = function()
      return {
        dshm = {
          region = ngx.var.session_dshm_region or "oidc_sessions",
          connect_timeout = tonumber(ngx.var.session_dshm_connect_timeout) or 1000,
          send_timeout = tonumber(ngx.var.session_dshm_send_timeout) or 1000,
          read_timeout = tonumber(ngx.var.session_dshm_read_timeout) or 1000,
          host = ngx.var.session_dshm_host or "hazelcast",
          port = tonumber(ngx.var.session_dshm_port) or 4321,
          pool_name = ngx.var.session_dshm_pool_name or "oidc_sessions",
          pool_timeout = tonumber(ngx.var.session_dshm_pool_timeout) or 1000,
          pool_size = tonumber(ngx.var.session_dshm_pool_size) or 10,
          pool_backlog = tonumber(ngx.var.session_dshm_pool_backlog) or 10,
        }
      }
    end,
  }

  local specific_config_fn = storage_configs[storage_type]
  if specific_config_fn then
    local specific_config = specific_config_fn()
    for k, v in pairs(specific_config) do
      config[k] = v
    end
  end

  return config
end


return M

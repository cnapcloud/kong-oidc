local lu = require("luaunit")

TestToken = require("test.unit.mockable_case"):extend()

function TestToken:setUp()
  TestToken.super:setUp()
  _G.ngx = _G.ngx or {}
  _G.ngx.req = _G.ngx.req or {}
  _G.ngx.req.get_headers = function() return {} end 
end

function TestToken:tearDown()
  TestToken.super:tearDown()
end

function TestToken:test_access_token_authorization_missing()
  local utils = require("kong.plugins.oidc.utils")
  lu.assertFalse(utils.has_bearer_access_token())
end

function TestToken:test_access_token_bearer_missing()
  _G.ngx = {req = {
    get_headers = function() return {"Authorization"} end }
  }
  local utils = require("kong.plugins.oidc.utils")
  lu.assertFalse(utils.has_bearer_access_token())
end

function TestToken:test_access_token_bearer_exists()
  _G.ngx = {req = {
    get_headers = function() return {Authorization = "Bearer xxx"} end }
  }
  local utils = require("kong.plugins.oidc.utils")
  lu.assertTrue(utils.has_bearer_access_token())
end


lu.run()

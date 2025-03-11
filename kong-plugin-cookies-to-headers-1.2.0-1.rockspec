package = "kong-plugin-cookies-to-headers"
version = "1.2.0-1"
local pluginName = "cookies-to-headers"
source = {
    url = "file://./kong-oidc-plugin.tar.gz",
    dir = "."
}
description = {
  summary = "A Kong plugin that will convert cookies into headers",
  license = "Apache 2.0"
}
dependencies = {
  "lua ~> 5.1",
  "lua-resty-cookie ~> 0.1.0"
}
build = {
  type = "builtin",
  modules = {
    ["kong.plugins.cookies-to-headers.handler"] = "kong/plugins/cookie-to-header/handler.lua",
    ["kong.plugins.cookies-to-headers.schema"]  = "kong/plugins/cookie-to-header/schema.lua"
  }
}

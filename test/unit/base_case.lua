package.path = package.path .. ";test/unit/?.lua;;" -- kong & co

local Object = require "classic"
local BaseCase = Object:extend()


function BaseCase:setUp()
end

function BaseCase:tearDown()
end


return BaseCase

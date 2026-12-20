-- Persisted aliases cannot shadow a newly introduced client or game command, even in upper case.
local typed, handlers = nil, {}
storage = { character = { aliases = { old = "/echo old", cure = "/echo shadow" } }, save = function() end }
settings = { get = function() return true end }
commands = { register = function(n, f) handlers[n] = f end, is_game = function(n) return n == "cure" end }
filters = { typed = function(f) typed = f end }
events = { on = function() end }
chat = { add = function() end }
load(TEST.source("init.lua"), "@init.lua")()
assert(typed("/cure") == nil and typed("//CURE") == nil, "protected command cannot be shadowed")
assert(typed("/OLD") == "/echo old", "unreserved alias still runs")
handlers.alias("CURE", "/echo new")
assert(storage.character.aliases.cure == "/echo shadow", "protected alias cannot be reassigned")

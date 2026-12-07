--[[
    Freedom loader — Sniper Arena. This is the only file that goes public.

    The repo carries this loader, nothing else. The real code comes from
    the server after the key is validated, so copying the loadstring
    copies a door, not the script.

    Publish this exact text:

        loadstring(game:HttpGet("https://freedom-licence.fadehost.app/keys/loader.lua?name=sniper"))()
]]

local SERVER = "https://freedom-licence.fadehost.app/keys"   -- FILL: your key server
local SCRIPT = "sniper"                     -- file name on the server: scripts/sniper.lua

local Gate = loadstring(game:HttpGet(SERVER .. "/guard.lua"))()
Gate.server = SERVER
Gate.script = SCRIPT                        -- gate page shows "Freedom — Sniper Arena"

Gate.start(function()
    Gate.run(SCRIPT)
end)

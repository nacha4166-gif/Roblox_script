--[[
    Freedom loader — this is the only file that goes public.

    The repo carries this loader, nothing else. The real code comes from
    the server after the key is validated, so copying the loadstring
    copies a door, not the script.

    Publish this exact text:

        loadstring(game:HttpGet("https://freedom-licence.fadehost.app/keys/loader.lua"))()
]]

local SERVER = "https://freedom-licence.fadehost.app/keys"   -- FILL: your key server
local SCRIPT = "adoptme"                    -- file name on the server: scripts/adoptme.lua

local Gate = loadstring(game:HttpGet(SERVER .. "/guard.lua"))()
Gate.server = SERVER

Gate.start(function()
    Gate.run(SCRIPT)
end)

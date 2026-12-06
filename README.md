# Freedom scripts

One folder per game. Paste the loadstring in your executor (Xeno, Solara, Wave, Velocity) and execute.

Always load the raw link, not the GitHub page.

---

## Sniper Arena

`snipar.lua` — ESP, aim assist, respawn handling, tabbed menu with saved config.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nacha4166-gif/sniper-arena/main/sniper.lua"))()
```

File: [`sniper.lua`](sniper.lua)

---

## Adopt Me

`adoptme/freedom-adoptme.lua` — auto tasks, auto money bags, anti AFK, noclip, fly, player ESP, zone teleports.

Adopt Me pays for a world gesture, not a remote call: the script teleports you onto the right object and fires its real ProximityPrompt, or parks you inside a building for location needs. No remote names are guessed, nothing breaks silently on a rename.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nacha4166-gif/sniper-arena/main/adoptme/freedom-adoptme.lua"))()
```

File: [`adoptme/freedom-adoptme.lua`](adoptme/freedom-adoptme.lua)

RightShift opens and closes the panel. The **Discord** button in the title bar copies the invite and opens it in the browser — it works from the collapsed panel too.

---

## Notes

- Both scripts are client side only. They read what the game already sends to your client and act through normal player input.
- Update a script by editing its file. The raw link never changes, so nobody has to re-copy anything.

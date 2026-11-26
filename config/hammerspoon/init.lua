if not hs.fs.attributes(hs.configdir .. "/Spoons/EmmyLua.spoon/init.lua") then
    hs.execute("curl -fsSL https://raw.githubusercontent.com/Hammerspoon/Spoons/HEAD/Spoons/EmmyLua.spoon.zip -o /tmp/EmmyLua.spoon.zip && unzip -o /tmp/EmmyLua.spoon.zip -d " .. hs.configdir .. "/Spoons/ && rm /tmp/EmmyLua.spoon.zip")
end
hs.loadSpoon("EmmyLua")

require("hs.ipc")
require("keymaps")

HsConfigWatcher = hs.pathwatcher.new(hs.configdir, function(files, flags)
    for i, f in ipairs(files) do
        local flag = flags[i] -- ignore cp reflinking files
        if flag and f:sub(-4) == ".lua" and (flag.itemModified or flag.itemCreated or flag.itemRenamed or flag.itemRemoved) then return hs.reload() end
    end
end):start()
hs.alert.show("Hammerspoon config loaded")

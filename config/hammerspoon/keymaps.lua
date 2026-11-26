local CUSTOM_MARK = 0xC0DE -- random hardcoded value to avoid recursive triggering

local function send(key, mods)
    for _, isDown in ipairs({ true, false }) do
        local e = hs.eventtap.event.newKeyEvent(mods, key, isDown)
        e:setProperty(hs.eventtap.event.properties.eventSourceUserData, CUSTOM_MARK)
        e:post()
    end
    return true
end

local keycodeToName = {}
for name, code in pairs(hs.keycodes.map) do if type(code) == "number" and keycodeToName[code] == nil then keycodeToName[code] = name end end

local function flagsToMods(flags)
    local m = {}
    if flags.cmd then m[#m + 1] = "cmd" end
    if flags.alt then m[#m + 1] = "alt" end
    if flags.ctrl then m[#m + 1] = "ctrl" end
    if flags.shift then m[#m + 1] = "shift" end
    if flags.fn then m[#m + 1] = "fn" end
    return m
end

local hyperHeld, tapHold
local CYGNUS_SHIFT_KEYS = { [hs.keycodes.map.f19] = "v", [hs.keycodes.map.f20] = "m" } -- coming from Karabiner. Karabiner cannot do shift layout because it cancels v/m on the next quick overlay keypress with no buffer and replay

local function withShift(mods) return hs.fnutils.concat(mods, { "shift" }) end

local function holdShift()
    tapHold.held = true
    for _, k in ipairs(tapHold.buffer) do send(k[1], withShift(k[2])) end
    tapHold.buffer = {}
end

local function keyHandler(e)
    if e:getProperty(hs.eventtap.event.properties.eventSourceUserData) == CUSTOM_MARK then return false end
    local type, code, flags = e:getType(), e:getKeyCode(), e:getFlags()
    local name = keycodeToName[code]
    local cygnusKey = CYGNUS_SHIFT_KEYS[code]
    if cygnusKey then name = cygnusKey end

    if tapHold and code == tapHold.code then
        if type == hs.eventtap.event.types.keyUp then
            if not tapHold.held then
                send(tapHold.name, tapHold.mods)
                for _, k in ipairs(tapHold.buffer) do send(k[1], k[2]) end
            end
            tapHold = nil
        end
        return true
    end

    if code == hs.keycodes.map.f18 then -- hyper key
        hyperHeld = type == hs.eventtap.event.types.keyDown
        return false
    end

    if tapHold then
        if name and type == hs.eventtap.event.types.keyDown then
            if tapHold.held or hs.timer.secondsSinceEpoch() - tapHold.downAt >= 0.15 then
                if not tapHold.held then holdShift() end
                return send(name, withShift(flagsToMods(flags)))
            end
            if e:getProperty(hs.eventtap.event.properties.keyboardEventAutorepeat) ~= 1 then
                table.insert(tapHold.buffer, { name, flagsToMods(flags) })
            end
            return true
        end
        if type == hs.eventtap.event.types.keyUp and not tapHold.held -- A second key released before V/M confirms a chord, even within 150 ms.
            and hs.fnutils.some(tapHold.buffer, function(k) return k[1] == name end) then
            holdShift()
            return true
        end
    elseif cygnusKey and type == hs.eventtap.event.types.keyDown and not hyperHeld and not flags.cmd and not flags.alt and not flags.ctrl then
        tapHold = { code = code, name = name, mods = flagsToMods(flags), downAt = hs.timer.secondsSinceEpoch(), buffer = {} }
        return true
    end

    if type ~= hs.eventtap.event.types.keyDown then return cygnusKey ~= nil end
    if cygnusKey then return send(name, flagsToMods(flags)) end -- Handle modifiers pressed after Karabiner has already mapped the key.
    return false
end

local function mouseHandler(e)
    if not tapHold then return false end
    if not tapHold.held then holdShift() end
    local flags = e:getFlags()
    flags.shift = true
    e:setFlags(flags)
    return false
end

HsKeyTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown, hs.eventtap.event.types.keyUp }, keyHandler):start()
HsMouseTap = hs.eventtap.new({ hs.eventtap.event.types.leftMouseDown, hs.eventtap.event.types.leftMouseUp, hs.eventtap.event.types.leftMouseDragged, hs.eventtap.event.types.rightMouseDown, hs.eventtap.event.types.rightMouseUp, hs.eventtap.event.types.otherMouseDown, hs.eventtap.event.types.otherMouseUp, hs.eventtap.event.types.scrollWheel }, mouseHandler):start()

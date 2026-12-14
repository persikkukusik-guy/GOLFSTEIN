function GatherAssets()
    local files = love.filesystem.getDirectoryItems("assets")

    for _, file in ipairs(files) do
        -- Check if the file is a .png picture
        if file:match("%.png$") then
            -- Remove the ".png" part to use as a simple key (like "pawn")
            local key = file:match("(.+)%..+")

            Images[key] = love.graphics.newImage("assets/" .. file)
        end
        if file:match("%.lua$") then
            local key = file:match("(.+)%..+")

            Instructions[key] = require("assets." .. key)
            
        end
        if file:match("%.ttf$") then
            local key = file:match("(.+)%..+")

            Fonts[key] = love.graphics.newFont("assets/" .. key .. ".ttf", 32)
        end
        if file:match("%.ogg$") then
            local key = file:match("(.+)%..+")

            Sounds[key] = "assets/" .. key .. ".ogg"
        end
        if file:match("%.wav$") then
            local key = file:match("(.+)%..+")

            Sounds[key] = "assets/" .. key .. ".wav"
        end
        if file:match("%.mp3$") then
            local key = file:match("(.+)%..+")

            Sounds[key] = "assets/" .. key .. ".mp3"
        end
    end
end

-- NOTE: The quad gets calculated each time this function is called, gotta just pre-make the quad for every single sprite when launching the game to avoid lag.
-- NOTE: FIXED!!! YAAAY!!!

local frameCounts = {}

local function getFrameCount(filename, animation)
    local perFile = frameCounts[filename]
    if not perFile then
        perFile = {}
        frameCounts[filename] = perFile
    end

    local count = perFile[animation]
    if not count then
        count = 0
        if not Instructions[filename] then return 1 end
        for name in pairs(Instructions[filename]) do
            if string.match(name, "^" .. animation .. "_%d") then
                count = count + 1
            end
        end
        perFile[animation] = count
    end
    return count
end

local quadCache = {}
local cropQuad = love.graphics.newQuad(0, 0, 1, 1, 1, 1)
function DrawSprite(filename,animation,frame,x,y,sx,sy,r,crop) -- piece is just the size of a piece of that sprite but the position is random by default = {sx,sy}
    local spritesheet
    local quad
    local ox,oy
    if animation ~= nil then

        spritesheet = Images[filename]
        local sheetW, sheetH = spritesheet:getDimensions() -- get dimensions of the spritesheet


        local data
        if frame ~= nil then

            local frames = getFrameCount(filename,animation)
            frame = ((frame-1)%(frames-1))+1
            
            data = Instructions[filename][string.format(animation .. "_%02d",frame)] --get the clipping Instructions for this exact sprite
        else
            data = Instructions[filename][animation]
            frame = 0
        end
        if crop then
            cropQuad:setViewport(
                data.x + crop.x,
                data.y + crop.y,
                crop.w, crop.h,
                sheetW, sheetH
            )
            quad = cropQuad
        else
            local key = filename .."|".. animation .. "|" .. frame
            quad = quadCache[key]
            if not quad then   
                quad = love.graphics.newQuad(data.x, data.y, data.w, data.h, sheetW, sheetH)
                quadCache[key] = quad
            end
            
        end

        local rotate

        

        -- if the function call didn't provide any rotation (happens most of the time) then just set it to 0 yourself
        if r == nil then
            r = 0
        end
        local rot = 0
        local dsx,dsy
        if data.oW and data.oH and data.oX and data.oY then
            local cx = data.oW / 2 - data.oX
            local cy = data.oH / 2 - data.oY

            if data.r then
                ox, oy = data.w - cy, cx
                rot = r - math.rad(90)
                dsx, dsy = sy, sx
            else
                ox, oy = cx, cy
                rot = r
                dsx, dsy = sx, sy
            end
        else
            if data.r then
                rot = r - math.rad(90)
                dsx,dsy = sy,sx
            else
                rot = r
                dsx, dsy = sx,sy
            end
            ox = data.w/2
            oy = data.h/2
        end
        r = rot
        sx = dsx
        sy = dsy
        if crop then
            ox = crop.w/2
            oy = crop.h/2
        end
    else
        spritesheet = Images[filename]
        local sheetW, sheetH = spritesheet:getDimensions()
        if crop then
            local w = crop.w or (sheetW - 4)
            local h = crop.h or sheetH
            cropQuad:setViewport(
                crop.x or 2,
                crop.y or 0,
                w,
                h,
                sheetW,
                sheetH
            )
            quad = cropQuad
            ox = w/2          -- origin = center of the CROP, not of the whole image
            oy = h/2
        else
            local key = filename
            quad = quadCache[key]
            if not quad then
                quad = love.graphics.newQuad(0, 0, sheetW, sheetH, sheetW, sheetH)
                quadCache[key] = quad
            end
            ox = sheetW/2
            oy = sheetH/2
        end
    end
    if not sx and not sy then
        sx = 1
        sy = 1
    end
    love.graphics.draw(
        spritesheet,
        quad,
        math.floor(x),-- flooring the position for sprites to be pixel-perfect.
        math.floor(y),
        r, --rotate
        sx, --x size (offset incase if the sprite is rotated)
        sy, --y 
        ox, -- x origin offset 
        oy) -- y 

end

local activeSounds = {}

function PlaySound(sound, volume, pitch, pan, pauseimmunity)
    local data = LoadMono(Sounds[sound])
    local source = love.audio.newSource(data)
    pitch = pitch or 1.0
    if not pauseimmunity then
        pitch = pitch * GAME.TIMESCALE.current*GAME.TIMESCALE.offset
    end
    if volume then source:setVolume(volume) end
    if pitch then source:setPitch(math.clamp(pitch,0.1,200)) end
    if pan then source:setPosition(pan, 0, 1) end

    local entry = { source = source, ignorePause = pauseimmunity, held = false }
    

    if GAME.paused and not pauseimmunity then
        entry.held = true
    else
        source:play()
    end

    table.insert(activeSounds, entry)
    return source
end

function LoadMono(path)
    local data = love.sound.newSoundData(path)
    if data:getChannelCount() == 1 then return data end

    local count = data:getSampleCount()
    local mono = love.sound.newSoundData(count, data:getSampleRate(), data:getBitDepth(), 1)

    for i = 0, count - 1 do
        mono:setSample(i, (data:getSample(i, 1) + data:getSample(i, 2)) / 2)
    end
    return mono
end



function UpdateSounds()
    for i = #activeSounds, 1, -1 do
        local source = activeSounds[i]
        local shouldPause = GAME.paused and not source.ignorePause

        if source.held then
            if not shouldPause then
                source.source:play()  -- resumes where it left off
                source.held = false
            end
        elseif not source.source:isPlaying() then
            table.remove(activeSounds, i)  -- finished
        elseif shouldPause then
            source.source:pause()
            source.held = true
        end
    end
end

function GetSpriteDimensions(filename, animation, frame)
    local spritesheet
    
    if animation ~= nil then
        
        spritesheet = Images[filename]
        if not spritesheet then
            if not filename then
                print("no filename provided.")
                return
            end
            print("could not find spritesheet of " .. filename .. "!")
            return
        end
        local sheetW, sheetH = spritesheet:getDimensions() -- get dimensions of the spritesheet

        local count = 0


        if not Instructions[filename] then
            print("asset not found!: " .. filename)
            return
        end
        for name, data in pairs(Instructions[filename]) do
            if string.match(name, "^" .. animation .. "_%d") then
                count = count + 1
            end
        end
        
        local data
        if frame ~= nil then
            local frames = count
            frame = ((frame-1)%(frames-1))+1
            data = Instructions[filename][string.format(animation .. "_%02d",frame)]
            if data == nil then print("uh-oh! " .. filename, animation, frame, frames .. " not found!") return end
        else
            data = Instructions[filename][animation]
        end

        local w, h
        if data.r == true then
            w, h = data.h, data.w 
        else
            w, h = data.w, data.h 
        end

        local ox, oy
        if data.oW and data.oH and data.oX and data.oY then
            local cx = data.oW / 2 - data.oX
            local cy = data.oH / 2 - data.oY

            if data.r then
                ox, oy = data.w - cy, cx
            else
                ox, oy = cx, cy
            end
        else
            ox = w / 2
            oy = h / 2
        end


        return {w=w, h=h, ox=ox, oy=oy}

    else
        spritesheet = Images[filename]
        local sheetW, sheetH = spritesheet:getDimensions()

        return {w=sheetW, h=sheetH, ox=0, oy=0}
    end
end

function FindinTable(table,attribute,value)
    for _, item in ipairs(table) do
        if item[attribute] == value then
            return item
        end
    end
end

function InBounds(xa1, ya1, xb1, yb1, xa2, ya2, xb2, yb2)
    return xa1 <= xb2 and xb1 >= xa2 and ya1 <= yb2 and yb1 >= ya2
end
function math.clamp(val, min, max)
    return math.max(min, math.min(val, max))
end

function math.sign(val)
    return val >= 0 and 1 or -1
end

function math.rotate(x, y, px, py, angleRad)
  local dx = x - px
  local dy = y - py

  local cosA = math.cos(angleRad)
  local sinA = math.sin(angleRad)

  local rotX = dx * cosA - dy * sinA
  local rotY = dx * sinA + dy * cosA

  return rotX + px, rotY + py
end

function table.destroy(list,target)
    for i, item in ipairs(list) do
        if item == target then
            table.remove(list,i)
            return
        end
    end
end

function math.even(n)

    if n % 2 ~= 0 then
        n = n + 1
    end

    return n
end

function math.look(angle)
    return {
        x = math.cos(angle),
        y = math.sin(angle)
    }
end

function math.lerp(a, b, t)
    return a + (b - a) * t
end

local function serializeValue(val, indent, seen)
    indent = indent or ""
    seen = seen or {}
    local t = type(val)

    if t == "nil" then
        return "nil"
    elseif t == "boolean" or t == "number" then
        return tostring(val)
    elseif t == "string" then
        return string.format("%q", val)
    elseif t == "table" then
        if seen[val] then
            return "nil"
        end
        seen[val] = true

        local lines = {"{"}
        local nextIndent = indent .. "  "

        for k, v in pairs(val) do
            local kt, vt = type(k), type(v)
            local validKey = (kt == "string" or kt == "number" or kt == "boolean")
            local validVal = (vt == "nil" or vt == "boolean" or vt == "number" or vt == "string" or vt == "table")

            if validKey and validVal then
                local keyStr
                if kt == "number" then
                    keyStr = "[" .. k .. "] = "
                elseif kt == "string" and k:match("^[%a_][%w_]*$") then
                    keyStr = k .. " = "
                else
                    keyStr = "[" .. serializeValue(k, "", seen) .. "] = "
                end

                table.insert(lines, nextIndent .. keyStr .. serializeValue(v, nextIndent, seen) .. ",")
            end
        end

        table.insert(lines, indent .. "}")
        return table.concat(lines, "\n")
    else
        return "nil"
    end
end

function SaveVar(filename, value)
    local code = "return " .. serializeValue(value)
    return love.filesystem.write(filename, code)
end

function LoadVar(filename)
    local contents, err = love.filesystem.read(filename)
    if not contents then
        return nil, err
    end

    local chunk, loadErr = loadstring(contents) -- use load(contents) if on Lua 5.2+
    if not chunk then
        return nil, loadErr
    end

    return chunk()
end

function math.countKeys(t)
    local count = 0
    for _ in pairs(t) do
        count = count + 1
    end
    return count
end
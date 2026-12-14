ENTITIES = {}
WALLS = {}
GAME = {
    done = false,
    gravity = 1.0,
    background = {
        texture = "grass",
        zoom = 1.0,
        parallax = 1

    },
    playerpower = 0.05,
    hitstop = nil,
    zoom = 1.0,
    paused = false,
    SPLASH = {
        text = "",
        duration = 60,
        color = {1,1,1}
    },
    HINT = {
        text = "",
        timer = 0, -- seconds, too.
        duration = 3 -- seconds
    },
    POINTS = 0,
    TIMESCALE = {
        lerp = 0.5,
        offset = 1.0,
        target = 1.0,
        current = 1.0
    },
    respawn = {
        current = 100,
        duration = 100
    },
    TIME = -4.3,
    maxTIME = 120,
    HITS = 0,
    KEYS = {
        required = 6,
        current = 3,
        animation = 1
    },
    MUSIC = nil,
    KEYSHELD = {},
    LOADTIME = 0,
    MUSICTIMER = 0,
    musicHeld = false,
    flash = 0,
    NEXT_ID = 0,
    UNDOHISTORY = {},
    CHECKPOINT = nil,
    menuoption = 1,
    currentmenu = "pause",
    menus = {
        pause = {
            {
                label = function ()
                    return "resume"
                end,
                pressed = function ()
                    GAME.paused = false
                end
            },
            {
                label = function ()
                    return "settings"
                end,
                pressed = function ()
                    GAME.currentmenu = "settings"
                end
            },
            {
                label = function ()
                    return "exit"
                end,
                pressed = function ()
                    love.event.quit()
                end
            }
        },
        settings = {
            {
                label = function ()
                    return "fullscreen: " .. tostring(GAME.settings.fullscreen) -- wrap labels that change dynamically into a function to make it work!!
                end,
                pressed = function ()
                    GAME.settings.fullscreen = not GAME.settings.fullscreen
                    love.window.setFullscreen(GAME.settings.fullscreen)
                end
            },
            {
                label = function ()
                    return "music: " .. GAME.settings.musicVolume
                end,
                pressed = function (dir)
                    dir = dir or 0
                    local v = GAME.settings.musicVolume + dir/10
                    GAME.settings.musicVolume = math.floor(math.clamp(v, 0, 1)*10 + 0.5)/10
                end,
            },
            {
                label = function ()
                    return "sfx: " .. GAME.settings.sfxVolume
                end,
                pressed = function (dir)
                    dir = dir or 0
                    local v = GAME.settings.sfxVolume + dir/10
                    GAME.settings.sfxVolume = math.floor(math.clamp(v, 0, 1)*10 + 0.5)/10
                end,
            }
        }
    },
    settings = {
        fullscreen = false,
        musicVolume = 1.0,
        sfxVolume = 1.0,
        debug = false
    },
    bulletanimation = 0
}
MAP = {
    entities = {},
    walls = {}
}
Images = {}
Instructions = {}
Sounds = {}
Fonts = {debug = love.graphics.newFont(),}

local windowFlags = {
    fullscreen = false,
    resizable = true
}
CAMERA = {
    x = 0,
    y = 0,
    zoom = 1,
    width = love.graphics.getWidth(),
    height = love.graphics.getHeight(),
    shake = 0,
    offset ={
        x = 0,
        y = 0
    },
    last = {
        x = 0,
        y = 0
    }
}


local function getMenuOption(index)
    local i = 0
    for _, option in pairs(GAME.menus[GAME.currentmenu]) do
        i = i + 1
        if i == index then
            return option
        end
    end
end

local function localize(x,y,world,floor)
    local cx = floor and math.floor(CAMERA.x) or CAMERA.x
    local cy = floor and math.floor(CAMERA.y) or CAMERA.y
    x = floor and math.floor(x) or x
    y = floor and math.floor(y) or y
    if not world then
        local localx = (x*CAMERA.zoom-cx*CAMERA.zoom+CAMERA.width/2)
        local localy = (y*CAMERA.zoom-cy*CAMERA.zoom+CAMERA.height/2)
        return {x=localx, y=localy}
    else
        local localx = cx + (x - CAMERA.width/2) / CAMERA.zoom
        local localy = cy + (y - CAMERA.height/2) / CAMERA.zoom
        
        return {x=localx, y=localy}
    end
end




local function linescollide(ax,ay,bx,by, cx,cy,dx,dy)
    local rx, ry = bx-ax, by-ay
    local sx, sy = dx-cx, dy-cy

    local denom = rx*sy - ry*sx
    if denom == 0 then return nil end

    local qpx, qpy = cx-ax, cy-ay
    local t = (qpx*sy - qpy*sx) / denom
    local u = (qpx*ry - qpy*rx) / denom

    if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
        return t, ax + rx*t, ay + ry*t
    end
    return nil
end

local function rayCast(ax,ay,bx,by)
    if not (ax and ay and bx and by) then return nil end
    local bestT = math.huge
    local hit = nil

    for j, wall in ipairs(WALLS) do
        local wax,way,wbx,wby
        if not (wall.ax and wall.ay and wall.bx and wall.by) then
            wax,way = math.rotate(wall.x-wall.width,wall.y,wall.x,wall.y,wall.angle)
            wbx,wby = math.rotate(wall.x+wall.width,wall.y,wall.x,wall.y,wall.angle)
        else
            wax = wall.ax

            way = wall.ay
            wbx = wall.bx
            wby = wall.by
        end

        local t, hx, hy = linescollide(ax,ay,bx,by, wax,way,wbx,wby)
        if t and t < bestT then
            bestT = t
            hit = {type = "wall", wall = wall, x = hx, y = hy, t = t}
        end
    end

    for i, ball in ipairs(ENTITIES) do
        if ball.data.shape == "ball" then
            local abx,aby = bx-ax,by-ay
            local acx,acy = ball.data.x-ax,ball.data.y-ay
            local square = abx*abx + aby*aby
            local t = 0
            if square > 0 then
                t = math.clamp((acx*abx + acy*aby)/square, 0,1)
            end
            local cx = ax + abx*t
            local cy = ay + aby*t

            
            local dx = ball.data.x - cx
            local dy = ball.data.y - cy
            local distSq = dx*dx + dy*dy
            local rad = ball.data.radius

            if distSq <= rad*rad and t < bestT then
                local back = 0
                if square > 0 then
                    local backDist = math.sqrt(math.max(0, rad*rad - distSq))
                    back = backDist / math.sqrt(square)
                end
                local hitT = math.max(0, t - back)
                if hitT < bestT then
                    bestT = hitT
                    hit = {type = "ball", entity = ball, x = ax + abx*hitT, y = ay + aby*hitT, t = hitT}
                end
            end
        end
    end

    if hit then
        return hit, hit.x, hit.y
    else
        return nil
    end
end


function PlayGameSound(name, volume, pitch, pan, pauseimmunity, entity)
    local volume = volume or 1.0
    volume = volume * GAME.settings.sfxVolume
    if entity and entity.data and entity.data.x then
        pan = (entity.data.x - CAMERA.x) / 2500
        if entity.data.y then
            local dist = math.sqrt((CAMERA.x-entity.data.x)^2+(CAMERA.y-entity.data.y)^2)

            volume = (volume*math.clamp((1-dist/5000),0,1))*CAMERA.zoom
        end
    end
    return PlaySound(name, volume, pitch, pan, pauseimmunity)
end


local behaviors = {
    ball = function(entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                hp = 2,
                hpMax = 2,
                noHpBar = true,
                velx = 0,
                vely = 0,
                drag = 0.03,
                radius = 8,
                bounciness = 0.5,
                image = "ball",
                damageCooldown = 60, -- one second
                damageCooldownMax = 60, -- one second
                shape = "ball",
                aim = {
                    x = 0,
                    y = 0
                },
                hurtTimer = 0,
                bounced = function(force,dir)
                    PlayGameSound("blink",force/10,force/10+0.7,nil,nil,entity)
                        if GAME.playerball == entity then
                        if force >= 1 then
                            GAME.hitstop = {
                                life = 1,
                                act = nil,
                            }
                        end
                        if force >= 20 then
                            GAME.hitstop.life = 10
                            GAME.hitstop.act = {
                                start = function()
                                    
                                end,
                                step = function()
                                    
                                end,
                                final = function ()
                                    PlayGameSound("release",nil,nil,nil,nil,entity)
                                    GAME.SPLASH = {
                                        text = "HARD IMPACT",
                                        duration = 0 -- (frames)
                                    }
                                    
                                    for i = 1,100 do
                                        local part = NewEntity("particle")
                                        part.data.x = entity.data.x
                                        part.data.y = entity.data.y
                                        part.data.velx = math.random(-50,50)/30+dir.x*(math.random(0,600)/100)
                                        part.data.vely = math.random(-50,50)/30+dir.y*(math.random(0,600)/100)
                                    end
                                end
                            }
                                
                            
                                
                            
                        end
                    end
                    
                end,
                damage = function(amount)
                    if GAME.settings.debug == true then return end
                    if entity.data.damageCooldown == entity.data.damageCooldownMax then
                        entity.data.hurtTimer = 1
                        entity.data.damageCooldown = 0
                        entity.data.hp = entity.data.hp - amount
                        if entity == GAME.playerball then
                            CAMERA.shake = 50*amount
                        end
                        GAME.flash = 1
                        if entity.data.hp <= 0 then

                            table.destroy(ENTITIES,entity)
                            for i = 1,500 do
                                local part = NewEntity("particle")
                                part.data.rotation = math.random(0,360)
                                part.data.x = entity.data.x
                                part.data.y = entity.data.y
                                part.data.velx = math.random(-50,50)/30+1*(math.random(-300,300)/100)
                                part.data.vely = math.random(-50,50)/30+1*(math.random(-600,0)/100)
                                part.data.gravityMultiplier = 5+math.random(-100,100)/100
                                part.data.lifetime = 240

                                local scale = 0.5+math.random(0,100)/10
                                part.data.visualScaleX = scale
                                part.data.visualScaleY = scale
                                part.data.color = {math.random(450,800)/1000,0,0}

                            end
                            PlayGameSound("bloodexplosion",1,0.4,0,false,entity)
                            GAME.TIMESCALE.current = 0.0
                            GAME.TIMESCALE.offset = 1.0
                            GAME.flash = 2
                            GAME.respawn.current = 0.0
                            
                            
                            for i = 1,20 do
                                local gore = NewEntity("gore")
                                gore.data.x = GAME.playerball.data.x
                                gore.data.y = GAME.playerball.data.y
                                gore.data.velx = gore.data.velx + GAME.playerball.data.velx
                                gore.data.vely = gore.data.vely + GAME.playerball.data.vely
                            end
                            if GAME.drag then
                                GAME.drag = false
                            end
                            GAME.playerball = nil
                        end
                    end
                end
            }
            
        else
            if entity.data.hurtTimer > 0 then
                entity.data.hurtTimer = entity.data.hurtTimer - dt
                local time = GAME.TIME
                
                entity.data.opacity = (math.sin(time*50)/2+0.5)
                
            else
                entity.data.opacity = 1
            end
            if entity.data.damageCooldown < entity.data.damageCooldownMax then
                entity.data.damageCooldown = entity.data.damageCooldown + dt*60
            else
                entity.data.damageCooldown = entity.data.damageCooldownMax
            end
            local speed = math.sqrt(entity.data.velx^2 + entity.data.vely^2)/2
            NewEntity("trail").data = {
                x = entity.data.x,
                y = entity.data.y,
                image = entity.data.image,
                opacity = math.clamp(speed/60,0,1)
            }
            
        end
    end,
    trail = function(entity,dt,born)
        if born then
            entity.data.opacity = 1
        else
            entity.data.opacity = entity.data.opacity - dt
            if entity.data.opacity <= 0 then
                table.destroy(ENTITIES,entity)
            end
        end
    end,
    coin = function(entity,dt,born)
        if born then
            
            entity.data = {
                -- a cool flashy shader to make the pickup cooler!!!
                whiteshader = [[ 
                    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
                    vec4 pixel = Texel(texture, texture_coords);
                    return vec4(1.0, 1.0, 1.0, pixel.a);
                }]],
                blackshader = [[ 
                    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
                    vec4 pixel = Texel(texture, texture_coords);
                    return vec4(0.0, 0.0, 0.0, pixel.a);
                }]],
                shaderDuration = 0,
                progress = 0,
                opacity = 1,
                collectable = true,
                x = 0,
                y = 0,
                velx = 0,
                vely = 0,
                radius = 32,
                image = "coin",
                ontouched = function(thing) -- thing is what touched the coin!!
                    entity.data.collectable = false
                    PlayGameSound("coin",nil,nil,nil,nil,entity)
                    if thing == GAME.playerball then
                        GAME.SPLASH = {
                            text = "COIN!!!!!!!",
                            duration = 0, -- (frames)
                            color = {1,1,0}
                        }
                    end
                end
            }
            
            
        else
            if entity.data.collectable == false then
                entity.data.shaderDuration = nil
                if math.random(0,1) == 1 then
                    entity.data.shader = love.graphics.newShader(entity.data.whiteshader)
                else
                    entity.data.shader = love.graphics.newShader(entity.data.blackshader)
                end
                entity.data.progress = entity.data.progress + dt*5
                if entity.data.progress <= 0.0 then
                    
                    entity.data.visualScaleX = 1.1
                    entity.data.visualScaleY = 0.9
                elseif entity.data.progress <= 1/3 then
                    
                    entity.data.visualScaleX = 1.3
                    entity.data.visualScaleY = 0.7
                elseif entity.data.progress <= 2/3 then
                    
                    entity.data.visualScaleX = 0.7
                    entity.data.visualScaleY = 1.3
                elseif entity.data.progress <= 2.7/3 then
                    
                    
                    entity.data.visualScaleX = 0.2
                    entity.data.visualScaleY = 3
                end
                


                if entity.data.progress >= 1 then
                    table.destroy(ENTITIES,entity)
                end
            end
        end
    end,
    
    gun = function(entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                rotation = 45,
                image = "gun",
                hp = 10,
                hpMax = 10,
                radius = 32,
                damage = function (amount)
                    PlayGameSound("gunhit",0.02*amount,1,0,false,entity)
                    entity.data.target = {
                        x = entity.data.x+math.random(-200,200),
                        y = entity.data.y+math.random(-200,200),
                        velx = math.random(-200,200)/2,
                        vely = math.random(-200,200)/2
                    }
                    print("OW!!" .. amount)
                    entity.data.hp = entity.data.hp - amount
                    if entity.data.hp <= 0 then
                        
                        PlayGameSound("explosion",2,1,0,false,entity)

                        local explosion = NewEntity("particle")

                        explosion.data.image = "explosion"
                        explosion.data.velScale = {
                            x = 0.025,
                            y = 0.025
                        }
                        explosion.data.visualScaleX = 0.15
                        explosion.data.visualScaleY = 0.15
                        explosion.data.velrotation = 999
                        explosion.data.lifetime = 15
                        explosion.data.fadeout = 7
                        explosion.data.onGround = true
                        explosion.data.x = entity.data.x
                        explosion.data.y = entity.data.y

                        table.destroy(ENTITIES,entity)
                    end
                end,
                shoot = function (range,result,target,x,y)
                    PlayGameSound("shoot",nil,nil,nil,nil,entity)
                    local range = range or 10000
                    local look = math.look(entity.data.rotation)
                    x,y = x or 0, y or 0
                    local ax,ay = entity.data.x+look.x*68+x,entity.data.y+look.y*68+y
                    local bx,by = ax+look.x*range+x,ay+look.y*range+y
                    local bx2,by2
                    if not result then
                        result,bx2,by2 = rayCast(ax,ay,bx,by)
                    end
                    if bx2 and by2 then
                        bx = bx2
                        by = by2
                    end
                    if result then
                        if result.entity then
                            if result.entity.data.damage then
                                result.entity.data.damage(1)
                            end
                        end
                    end

                    local line = NewEntity("line")
                    line.data.ax,line.data.ay = ax,ay
                    line.data.bx,line.data.by = bx,by
                    line.data.color = {1,1,1}


                    bx,by = target.data.x, target.data.y
                    local cx, cy = ax-bx, ay-by
                    local dist = math.sqrt(cx*cx + cy*cy)/250
                    
                    entity.data.target.vely = math.random(-5,5)*dist
                    entity.data.target.velx = math.random(-5,5)*dist



                    
                    
                end,

                
                cooldown = 8,
                cooldownMax = 8,
                reload = 120,
                reloadMax = 120,
                bullets = 0,
                bulletsMax = 30,
                target = {
                    x = 0,
                    y = 0,
                    velx = 0,
                    vely = 0
                },
                shots = {}
            }
            if GAME.playerball then
                entity.data.target.x = GAME.playerball.data.x+math.random(-2000,2000)
                entity.data.target.y = GAME.playerball.data.y+math.random(-2000,2000)
            end
        else
            if (entity.data.reload < entity.data.reloadMax) then
                if entity.data.bullets <= 0 then
                    entity.data.reload = entity.data.reload + dt*60
                end
            else
                local ax,ay = entity.data.x,entity.data.y
                local bx,by
                if GAME.playerball then
                    bx = GAME.playerball.data.x
                    by = GAME.playerball.data.y
                end
                
                
                local result,x,y = rayCast(ax,ay,bx,by)
                if result then
                    if result.entity then
                        entity.data.bullets = entity.data.bulletsMax
                        entity.data.reload = entity.data.reloadMax
                    end
                end
                
                
            end
            if entity.data.cooldown < entity.data.cooldownMax then
                entity.data.cooldown = entity.data.cooldown + dt*60
            else
                entity.data.cooldown = entity.data.cooldownMax
            end
            if GAME.playerball ~= nil then
                if entity.data.bullets > 0 then
                    if (entity.data.reload == entity.data.reloadMax) then
                        entity.data.reload = 0
                    end
                    

                    if entity.data.cooldown == entity.data.cooldownMax then
                        entity.data.bullets = entity.data.bullets-1
                        --[[
                        print("hi")
                        local range = 1000
                        local look = math.look(entity.data.rotation)
                        local ax,ay = entity.data.x,entity.data.y
                        local bx,by = ax+look.x*range,ay+look.y*range
                        local result = rayCast(ax,ay,bx,by)
                        ]]
                        local result = true
                        if result then
                            
                            entity.data.shoot(10000,nil,GAME.playerball)
                            entity.data.cooldown = 0
                        end

                    end
                end
                
                if entity.data.x < entity.data.target.x then
                    entity.data.visualScaleY = 1
                else
                    entity.data.visualScaleY = -1
                end
                local tx,ty = 0,0
                if GAME.playerball then
                    tx,ty = GAME.playerball.data.x, GAME.playerball.data.y -- targets!!
                end
                entity.data.target = {
                    x = entity.data.target.x+entity.data.target.velx,
                    y = entity.data.target.y+entity.data.target.vely,
                    velx = entity.data.target.velx*(math.max(0, 1 - 0.1*dt*60)) + (tx-entity.data.target.x+math.random(-20,20)/20)*dt,
                    vely = entity.data.target.vely*(math.max(0, 1 - 0.1*dt*60)) + (ty-entity.data.target.y+math.random(-20,20)/20)*dt
                }
                entity.data.rotation = math.atan2(entity.data.y - entity.data.target.y, entity.data.x - entity.data.target.x)+math.rad(180)
            end

            
        end
        
    end,

    bullet = function (entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                rotation = 45,
                image = "bullet",
                shape = "ball",
                radius = 2,
                bounciness = 1.0,
                ricochets = 3,
                bounced = function ()
                    if entity.data.ricochets > 1 then
                        entity.data.ricochets = entity.data.ricochets - 1
                    else
                        table.destroy(ENTITIES,entity)
                    end
                end,
                power = 1,
                lifetime = 60
            }
        else
            local a = {x=0,y=0}
            local b = {x = entity.data.velx,y = entity.data.vely}
            
            entity.data.rotation = math.atan2(b.y-a.y, b.x-a.x)
            
            for i,other in ipairs(ENTITIES) do
                if (other.type == "ball") or (other.type == "gun") then
                    local ax = entity.data.x
                    local ay = entity.data.y
                    local bx = other.data.x
                    local by = other.data.y
                    local cx,cy = ax-bx, ay-by
                    local dist = math.sqrt(cx^2 + cy^2)
                    if dist < entity.data.radius + other.data.radius then
                        if other.data.damage then
                            other.data.damage(entity.data.power)
                            entity.data.lifetime = 0
                            table.destroy(ENTITIES,entity)
                        end
                    end
                end
            end

        end
    end,

    line = function (entity,dt,born) -- a trail but for bullets!!
        if born then
            entity.data = {
                ax = 0,
                ay = 50,
                bx = 0,
                by = 50,
                color = {1,1,0},
                opacity = 1.0,
                lifetime = 10,
                thickness = 6,
                beam = true
            }
        else
            if entity.data.lifetime then
                entity.data.opacity = entity.data.lifetime/10
            end

        end
        
    end,


    particle = function (entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                velx = 0,
                vely = 0,
                image = "particle",
                visualScaleX = 4,
                visualScaleY = 4,
                velScale = {
                    x = 0,
                    y = 0
                },
                onGround = false,
                gravityMultiplier = 10,
                lifetime = 60,
                color = {1,1,1},
                drag = 0.0,
                fadeout = 60,
                rotation = 0,
                velrotation = 0
            }
        else
            if entity.data.velScale then
                if entity.data.velScale.x then 
                    entity.data.visualScaleX = entity.data.visualScaleX + entity.data.velScale.x*dt*60
                end
                if entity.data.velScale.y then 
                    entity.data.visualScaleY = entity.data.visualScaleY + entity.data.velScale.y*dt*60
                end
            end
            if not entity.data.fadeout then entity.data.fadeout = 60 end
            entity.data.opacity = entity.data.lifetime/entity.data.fadeout
            if entity.data.opacity <= 0 then
                table.destroy(ENTITIES,entity)
            end
            if entity.data.velrotation then
                if entity.data.rotation then
                    entity.data.rotation = entity.data.rotation + entity.data.velrotation*dt*60
                end
            end
        end
        
    end,

    shotgun = function (entity,dt,born)
        if born then
            entity.data = {
                bullets = 6,
                maxbullets = 6,
                x = 0,
                y = 0,
                rotation = 0,
                spin = {
                    current = 0,
                    velocity = 0,
                    target = 0
                },
                shootTimer = 60,
                image = "shotgun",
                owner = nil, -- REPLACE WITH SOMETHING LIKE A BALL!!!!
                aimrotation = 0,
                shoot = function ()
                    if entity.data.bullets <= 0 then
                        PlayGameSound("ding",2,1,0,false,entity)
                        GAME.SPLASH = {
                            text = "OUT OF AMMO!!",
                            duration = 0, -- (frames)
                            color = {1,0,0}
                        }

                        entity.data.owner.data.weapon = nil
                        entity.data.owner = nil

                        return
                        
                    end
                    entity.data.shootTimer = 0
                    entity.data.bullets = entity.data.bullets-1
                    local look = math.look(entity.data.aimrotation)
                    entity.data.spin.current = 360
                    PlayGameSound("shotgun",1,1,0,false,entity)
                    local x,y = entity.data.x-look.x*120, entity.data.y-look.y*120
                    local velx,vely = -look.x*100, -look.y*100
                    for i = 1,20 do
                        local velx,vely = velx+math.random(-15,15),vely+math.random(-15,15)
                        local bullet = NewEntity("bullet")
                       
                        bullet.data.x = x
                        bullet.data.y = y
                        
                        bullet.data.velx = velx/4
                        bullet.data.vely = vely/4
                        bullet.data.drag = 0
                        bullet.data.lifetime = 300
                        local smoke = NewEntity("particle")
                        smoke.data.color = {0.25,0.25,0.25}
                        smoke.data.gravityMultiplier = -10
                        smoke.data.drag = 0.1
                        smoke.data.x = x
                        smoke.data.y = y
                        smoke.data.velx = velx/10
                        smoke.data.vely = vely/10

                        local velx,vely = -look.x*100+math.random(-15,15), -look.y*100+math.random(-15,15)
                        local force = (math.random(30,200)/10)
                        local smoke = NewEntity("particle")
                        smoke.data.color = {1,0.8,0.8}
                        smoke.data.gravityMultiplier = 0
                        smoke.data.drag = 0.05
                        smoke.data.x = x
                        smoke.data.y = y
                        smoke.data.velx = velx/force
                        smoke.data.vely = vely/force
                        
                    end
                    
                    x,y = entity.data.x-look.x*200, entity.data.y-look.y*200
                    local muzzlefire = NewEntity("particle")

                    muzzlefire.data.image = "muzzlefire"
                    muzzlefire.data.fadeout = 10
                    muzzlefire.data.lifetime = 10
                    muzzlefire.data.onGround = true
                    muzzlefire.data.x = x
                    muzzlefire.data.y = y
                    muzzlefire.data.velx = velx*0.1
                    muzzlefire.data.vely = vely*0.1
                    muzzlefire.data.visualScaleX = 1
                    muzzlefire.data.visualScaleY = 1
                    muzzlefire.data.velScale = {
                        y = -0.1,
                        x = 0.1
                    }
                    muzzlefire.data.rotation = entity.data.aimrotation + math.rad(180)

                    entity.data.owner.data.velx = entity.data.owner.data.velx - velx/2
                    entity.data.owner.data.vely = entity.data.owner.data.vely - vely/2
                    
                end
            }
        else
            if entity.data.shootTimer < 60 then
                entity.data.shootTimer = entity.data.shootTimer+dt*60
            else
                entity.data.shootTimer = 60
            end
            local owner = entity.data.owner

            -- drop the gun if whoever held it died
            if owner and owner.data.hp <= 0 then
                entity.data.owner = nil
                owner = nil
            end

            if owner then
                local a = owner.data.aim
                local b = owner.data

                entity.data.spin.velocity = entity.data.spin.velocity*0.75 + (entity.data.spin.target - entity.data.spin.current)*0.05
                entity.data.spin.current = entity.data.spin.current + entity.data.spin.velocity
                entity.data.aimrotation = math.atan2(b.y-a.y, b.x-a.x)
                entity.data.rotation = entity.data.aimrotation + math.rad(entity.data.spin.current)

                entity.data.x = b.x
                entity.data.y = b.y
                entity.data.visualScaleY = a.x < b.x and 1 or -1

            elseif GAME.playerball and GAME.playerball.data and entity.data.x and entity.data.y and GAME.playerball.data.x and GAME.playerball.data.y then -- disgusting.
                if entity.data.bullets > 0 then
                    local dx = entity.data.x - GAME.playerball.data.x
                    local dy = entity.data.y - GAME.playerball.data.y

                    if (math.sqrt(dx*dx + dy*dy) < 60) and GAME.playerball.data.weapon == nil then
                        entity.data.owner = GAME.playerball
                        GAME.playerball.data.weapon = entity
                        PlayGameSound("equip",1,1,0,false,entity)
                        GAME.HINT = {
                            text = "RMB to shoot. (you only have " .. entity.data.bullets .. " ammo)",
                            timer = 0,
                            duration = 6
                        }
                    end
                end
            end
        end
    end,
    gore = function (entity,dt,born)
        if born then
            local sprites = {
                "meat1",
                "meat2",
                "meat3",
                "heart",
                "brain",
                "organ"
            }
            entity.data = {
                image = "gore",
                sprite = sprites[math.random(1,#sprites)],
                velx = math.random(-500,500)/200,
                vely = -math.random(100,700)/130,
                onGround = false,
                gravityMultiplier = 6,
                bounces = 1,
                rotation = math.random(0,360),
                lifetime = 600
            }
        else
            
            if not entity.data.onGround then
                if entity.data.vely > 2/entity.data.bounces then
                    entity.data.bounces = entity.data.bounces +1
                    entity.data.vely = -entity.data.vely/entity.data.bounces
                    entity.data.velx = entity.data.velx *0.7
                    if math.abs(entity.data.vely) < 0.5 then
                        entity.data.onGround = true
                        entity.data.velx = 0
                        entity.data.vely = 0
                    end
                    
                    local splatter = NewEntity("particle")
                    splatter.data = {
                        image = "blood",
                        sprite = "splat" .. math.random(1,8),
                        x = entity.data.x,
                        y = entity.data.y,
                        onGround = true,
                        lifetime = 600,
                    }
                    splatter.zindex = -1
                end
                entity.data.rotation = entity.data.rotation + 6/entity.data.bounces*dt
            end
            entity.data.opacity = entity.data.lifetime/60
            
        end
    end,

    checkpoint = function (entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                image = "flag",
                radius = 64,
                rotation = 0,
                velrotation = 0,
                spin = {
                    velocity = 0,
                    current = 0,
                    target = 0
                }
            }
        else
            if GAME.CHECKPOINT == entity.id then
                entity.data.image = "flagcaptured"
            else
                entity.data.image = "flag"
            end
            entity.data.spin.velocity = entity.data.spin.velocity*0.95 + (entity.data.spin.target - entity.data.spin.current)*0.05
            entity.data.spin.current = entity.data.spin.current + entity.data.spin.velocity
            entity.data.rotation = math.rad(entity.data.spin.current)
            if GAME.playerball then
                local ax,ay = GAME.playerball.data.x,GAME.playerball.data.y
                local bx,by = entity.data.x,entity.data.y
                local cx,cy = ax-bx,ay-by
                local dist = math.sqrt(cx^2 + cy^2)
                if dist - GAME.playerball.data.radius - entity.data.radius < 0 then
                    if GAME.CHECKPOINT ~= entity.id then
                        GAME.CHECKPOINT = entity.id
                        PlayGameSound("ding",1,1,0,false,entity)
                        entity.data.spin.velocity = 5
                    end
                end
            end
        end
        
    end,

    saw = function (entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                image = "saw",
                rotation = 0,
                radius = 75,
                power = 1
            }


        else
            entity.data.rotation = GAME.TIME*17
            for i,other in ipairs(ENTITIES) do
                if (other.type == "ball") or (other.type == "gun") then
                    local ax = entity.data.x
                    local ay = entity.data.y
                    local bx = other.data.x
                    local by = other.data.y
                    local cx,cy = ax-bx, ay-by
                    local dist = math.sqrt(cx^2 + cy^2)
                    if dist < entity.data.radius + other.data.radius then
                        if other.data.damage then
                            
                            
                            other.data.damage(entity.data.power)
                            if other.data.velx and other.data.vely then
                                other.data.velx = -cx/5
                                other.data.vely = -cy/5
                            end
                            PlayGameSound("saw",1,1,0,false,entity)
                        end
                    end
                end
            end
        end
        
    end,
    key = function (entity,dt,born)
        if born then
            entity.data = {
                x = 0,
                y = 0,
                image = "key",
                visualScaleX = 0.8,
                visualScaleY = 0.8,
                rotation = 0,
                visualOffsetY = 0,
                radius = 16,
            }

        else
            if GAME.playerball then
                local ax,ay = GAME.playerball.data.x,GAME.playerball.data.y
                local bx,by = entity.data.x,entity.data.y
                local cx,cy = ax-bx,ay-by
                local dist = math.sqrt(cx^2 + cy^2)
                if dist - GAME.playerball.data.radius - entity.data.radius < 0 then
                    PlayGameSound("bell",1,1,0,false,entity)
                    GAME.hitstop = {
                        life = 120,
                        affectMusic = true,
                        type = "KEY",
                        act = {
                            start = function() end,
                            step = function() end,
                            final = function()
                                PlayGameSound("release",nil,nil,nil,nil,entity)
                                GAME.KEYS.current = GAME.KEYS.current + 1
                                GAME.KEYS.animation = 1
                            end
                        }
                    }

                    table.destroy(ENTITIES,entity)
                end
            end
        end
        
    end,
    hole = function (entity,dt,born)
        if born then
            entity.data = {
                x=0,
                y=0,
                image = "lock",
                radius = 8
            }
        else
            if GAME.KEYS.current == GAME.KEYS.required then
                if GAME.playerball then
                    entity.data.image = "hole"
                    local ax,ay = GAME.playerball.data.x,GAME.playerball.data.y
                    local bx,by = entity.data.x,entity.data.y
                    local cx,cy = ax-bx,ay-by
                    local dist = math.sqrt(cx^2 + cy^2)
                    if dist - GAME.playerball.data.radius - entity.data.radius < 0 then
                        PlayGameSound("crowd",1,1,0,false,entity)
                        FinishGame()

                        table.destroy(ENTITIES,entity)
                    end
                end
            else
                entity.data.image = "lock"
            end
        end
    end

    
}

function FinishGame()
    GAME.done = true
    GAME.paused = true
    GAME.MUSIC:stop()
end

function NewEntity(type)
    GAME.NEXT_ID = GAME.NEXT_ID + 1
    local entity = {
        type = type,
        id = GAME.NEXT_ID,
        data = {},
    }
    if behaviors[entity.type] then
        behaviors[entity.type](entity,0,true)
    end
    table.insert(ENTITIES,entity)
    return entity
end


local function loadmap(name)
    GAME.NEXT_ID = 0
    MAP = LoadVar(name)
    if not MAP then
        if love.filesystem.getInfo("assets/" .. name) then
            local chunk = love.filesystem.load("assets/" .. name)
            MAP = chunk()
        else
            return
        end
    end
    --cleanup
    ENTITIES = {}

    WALLS = {}

    GAME.playerball = NewEntity("ball")
    if MAP.startingpos then
        GAME.playerball.data.x = MAP.startingpos.x
        GAME.playerball.data.y = MAP.startingpos.y
    end
    GAME.CHECKPOINT = MAP.CHECKPOINT
    CAMERA.target = GAME.playerball
    if MAP.UNDOHISTORY then
        GAME.UNDOHISTORY = {}
        for i, action in ipairs(MAP.UNDOHISTORY) do
            table.insert(GAME.UNDOHISTORY,action)
        end
    end

    GAME.LOADTIME = true
    GAME.LOADNAME = name
    local keys = 0
    for i,entity in ipairs(MAP.entities) do
        local thing = NewEntity(entity.type)
        thing.id = entity.id
        thing.data.x = entity.pos.x
        thing.data.y = entity.pos.y
        if thing.type == "key" then
            keys = keys + 1
        end
    end
    GAME.KEYS = {
        required = keys,
        current = 0,
        animation = 0,
    }

    for i,wall in ipairs(MAP.walls) do
        local wall = wall
        wall.data = {}
        wall.bounciness = 1.0
        table.insert(WALLS,wall)
    end
    local maxId = GAME.NEXT_ID
    for _, e in ipairs(MAP.entities) do maxId = math.max(maxId, e.id) end
    for _, w in ipairs(MAP.walls) do maxId = math.max(maxId, w.id) end
    GAME.NEXT_ID = maxId
    
end

local function savemap(name)
    GAME.LOADTIME = false
    GAME.LOADNAME = name
    MAP.UNDOHISTORY = GAME.UNDOHISTORY
    MAP.CHECKPOINT = GAME.CHECKPOINT
    SaveVar(name,MAP)

    SaveVar("backup" .. math.random(0,100000),MAP)
end

function love.load()
    
    ENTITIES = {}
    love.graphics.setDefaultFilter("nearest","nearest")
    require("helpers")
    love.window.setMode(CAMERA.width, CAMERA.height, windowFlags)

    local loadedsettings = LoadVar("settings")
    if loadedsettings then
        GAME.settings = loadedsettings
    end
    if GAME.settings.fullscreen == true then
        love.window.setFullscreen(true)
    end
    if GAME.settings.debug == true then
        GAME.TIME = 5
    end
    
    
    GatherAssets()
    --[[
    Music = love.audio.newSource(Sounds["music"],"stream")
    Music:setVolume(GAME.settings.musicVolume)
    Music:play()
    ]]

    local iconCanvas = love.graphics.newCanvas(32,32)
    love.graphics.setCanvas(iconCanvas)
    DrawSprite("ball",nil,nil,16,16)
    love.graphics.setCanvas()
    
    --==love.window.setIcon(iconCanvas:newImageData())
    love.window.setTitle("GOLFSTEIN")
    
    local golfball = NewEntity("ball")

    GAME.playerball = golfball
    
    loadmap("map")
end





function love.update(dt)

    if GAME.TIME > GAME.maxTIME then
        love.event.quit()
    end
    if GAME.TIME > GAME.maxTIME-0.5 then
        PlaySound("scream")
    end
    if GAME.LOADTIME == true then
        GAME.LOADTIME = 0
    elseif GAME.LOADTIME == false then
        GAME.LOADTIME = -0.1
    end
    if GAME.LOADTIME then
        if GAME.LOADTIME >= 0 then
            GAME.LOADTIME = GAME.LOADTIME+dt
        else
            GAME.LOADTIME = GAME.LOADTIME-dt
        end
    end
    if not GAME.MUSIC then
        GAME.MUSIC = PlaySound("music")
    else
        local hold = GAME.hitstop ~= nil and GAME.hitstop.affectMusic == true
        if hold and not GAME.musicHeld then
            GAME.MUSIC:pause()
            GAME.musicHeld = true
        elseif not hold and GAME.musicHeld then
            GAME.MUSIC:play()
            GAME.musicHeld = false
        end
        if not GAME.musicHeld then
            if not GAME.MUSIC:isPlaying() then
                GAME.MUSIC = PlaySound("music_loop")
            end
            GAME.MUSIC:setVolume(GAME.settings.musicVolume)
            GAME.MUSIC:setPitch(math.clamp(GAME.TIMESCALE.current,0.01,25))
            GAME.MUSICTIMER = (GAME.MUSICTIMER + (dt/60)*220*GAME.TIMESCALE.current)%1
        end

    end
    if GAME.paused then
        GAME.drag = false
        GAME.MUSIC:setFilter({ -- makes the audio sound like mfmfmfm fmmmmfffm
            type = "lowpass",
            volume = 1.0,
            highgain = 0.05
        })
        return
    else
        GAME.MUSIC:setFilter() -- makes the audio sound like                        N O R M A L
    end
    if GAME.HITS == 0 and GAME.TIME > 0 then
        GAME.HITS = 1
        GAME.HINT = {
            text = "collect " .. GAME.KEYS.required .. " keys in the maze to escape. (that lock is the exit) You also have 2 minutes before the world explodes",
            timer = 0,
            duration = 12
        }
    end
    GAME.TIMESCALE.current = math.lerp(GAME.TIMESCALE.current,GAME.TIMESCALE.target,GAME.TIMESCALE.lerp*dt)
    dt = dt*(GAME.TIMESCALE.current*GAME.TIMESCALE.offset)
    if GAME.SPLASH.duration <= 60 then
        GAME.SPLASH.duration = GAME.SPLASH.duration + dt*60
    else
        GAME.SPLASH.duration = 60
        GAME.SPLASH.text = ""
    end

    if GAME.HINT.timer < GAME.HINT.duration then
        GAME.HINT.timer = GAME.HINT.timer + dt
    end
    --UpdateSounds()
    
    
    if GAME.hitstop then
        if GAME.hitstop.life then
            if GAME.hitstop.life <= 0 then
                if GAME.hitstop.act then
                    if GAME.hitstop.act.final then
                        GAME.hitstop.act.final()
                    end
                end
                GAME.hitstop = nil
                return
            else
                GAME.hitstop.life = GAME.hitstop.life - dt*60
            end
        end
        if GAME.hitstop.act then
            if GAME.hitstop.act.step then
                GAME.hitstop.act.step()
            end
        end


        return
    end
    if not GAME.settings.debug then
        GAME.TIME = GAME.TIME + dt
    end
    if GAME.respawn.current < GAME.respawn.duration then
        GAME.respawn.current = GAME.respawn.current + dt*60
    elseif not GAME.playerball then
        GAME.playerball = NewEntity("ball")
        table.insert(ENTITIES, 1, table.remove(ENTITIES)) -- why this works....
        
        if GAME.CHECKPOINT then
            for i,entity in ipairs(ENTITIES) do
                if entity.id == GAME.CHECKPOINT then
                    GAME.playerball.data.x = entity.data.x
                    GAME.playerball.data.y = entity.data.y
                end
            end
        end
        
    end
    if CAMERA.shake > 0 then
        CAMERA.shake = CAMERA.shake * (1-dt*6)
    end

    if GAME.KEYS.animation > 0 then
        GAME.KEYS.animation = GAME.KEYS.animation - dt
    end

    if GAME.playerball then
        local x,y = love.mouse.getPosition()
        local aim = localize(x,y,true)

        GAME.playerball.data.aim = aim
    end
    
    for _, entity in ipairs(ENTITIES) do
        entity.data.oldX = entity.data.x
        entity.data.oldY = entity.data.y
        if entity.data.alive ~= nil then
            if entity.data.alive == false then
                goto continue
            end
        end
        if entity.data.lifetime then
            if entity.data.lifetime-dt*50 > 0 then
                entity.data.lifetime = entity.data.lifetime -dt*50
            else
                table.destroy(ENTITIES,entity)
            end
        end
        if behaviors[entity.type] then
            behaviors[entity.type](entity,dt)
        end
        if entity.data.behavior then
            entity.data.behavior(entity,dt)
        end
        if entity.data.onGround == false then
            entity.data.vely = entity.data.vely + ((entity.data.gravityMultiplier or 1.0)*dt*GAME.gravity)
        end
        if entity.data.vely and math.abs(entity.data.vely) > 0 then
            entity.data.y = entity.data.y + entity.data.vely*dt*60
            
        end
        if entity.data.velx and math.abs(entity.data.velx) > 0 then
            entity.data.x = entity.data.x + entity.data.velx*dt*60
        end
        if entity.data.drag then
            entity.data.velx = entity.data.velx/(entity.data.drag*dt*120+1)
            entity.data.vely = entity.data.vely/(entity.data.drag*dt*120+1)
            if math.abs(entity.data.velx) <= 0.01 then
                entity.data.velx = 0
            end
            if math.abs(entity.data.vely) <= 0.01 then
                entity.data.vely = 0
            end
        end
        if entity.data.frame then
            if entity.data.fps then
                entity.data.frame = entity.data.frame + dt*entity.data.fps
            end
        end
        ::continue::
    end

    


    -- check collision FOR EVERY ENTITY!!!
    for i, ball in ipairs(ENTITIES) do
        if ball.data.shape == "ball" then
            for j, wall in ipairs(WALLS) do

                local ax,ay,bx,by
                if not (wall.ax and wall.ay and wall.bx and wall.by) then
                    ax,ay = math.rotate(wall.x-wall.width,wall.y,wall.x,wall.y,wall.angle)
                    bx,by = math.rotate(wall.x+wall.width,wall.y,wall.x,wall.y,wall.angle)
                else
                    ax = wall.ax
                    ay = wall.ay
                    bx = wall.bx
                    by = wall.by
                end
                
                if not (ball.data.oldX and ball.data.oldY) then
                    ball.data.oldX = ball.data.x
                    ball.data.oldY = ball.data.y
                end
                local oldx,oldy = ball.data.oldX,ball.data.oldY
                local newx,newy = ball.data.x,ball.data.y
                
                local moveX = newx-oldx
                local moveY = newy-oldy

                local dist = math.sqrt(moveX*moveX + moveY*moveY)

                local iterations = math.max(1, math.floor(dist/ball.data.radius*2)) -- if the ball steps like 30 times than its actual size/radius, then iterate more to not skip any walls.

                for step = 1,iterations do
                    local progress = step/iterations
                    
                    local px,py = oldx + moveX * progress, oldy + moveY * progress
                    local rad = ball.data.radius
                    
                    -- get vectors of the wall
                    local abx,aby = bx-ax,by-ay

                    local apx,apy = px-ax,py-ay

                    local abLenSq = abx * abx + aby * aby

                    local t = 0
                    if abLenSq > 0 then
                        t = math.clamp((apx*abx + apy*aby)/abLenSq, 0,1)
                    end

                    local cx = ax + abx * t
                    local cy = ay + aby * t

                    local cdx, cdy = px-cx, py-cy -- getting distance
                    local checkDist = math.sqrt(cdx*cdx + cdy*cdy)

                    local colliding = checkDist<rad
                    

                    local ndist = checkDist
                    if ndist == 0 then
                        ndist = 1
                    end
                    local nx = cdx/ndist
                    local ny = cdy/ndist

                    local overlap = rad - checkDist

                    if colliding then
                        ball.data.x = px + nx*overlap
                        ball.data.y = py + ny*overlap
                        local dot = ball.data.velx * nx + ball.data.vely * ny -- making the ball actually reflect off the wall instead of just pushing it!!
                        if dot < 0 then

                            if ball.data.bounced then
                                ball.data.bounced(-dot,{x=nx,y=ny})
                            end

                            ball.data.velx = ball.data.velx - (1+wall.bounciness * ball.data.bounciness) * dot * nx
                            ball.data.vely = ball.data.vely - (1+wall.bounciness * ball.data.bounciness) * dot * ny
                            
                            
                        end
                        break
                    end
                end
            end
            if ball == GAME.playerball then
                for i,pickup in ipairs(ENTITIES) do
                    if pickup.data.collectable == true then
                        local ax,ay = pickup.data.x,pickup.data.y
                        local bx,by = ball.data.x,ball.data.y
                        local cx,cy = ax-bx,ay-by
                        local dist = math.sqrt(cx*cx + cy*cy)
                        if dist < ball.data.radius+pickup.data.radius then
                            if pickup.data.ontouched then
                                pickup.data.ontouched(ball)
                            end
                        end
                    end
                end
            end
        end
    end


    if not GAME.playerball then
        CAMERA.target = nil
    end

    if CAMERA.target then -- set the camera
        CAMERA.last = {
            x = CAMERA.target.data.x,
            y = CAMERA.target.data.y
        }
    else
        CAMERA.target = GAME.playerball
    end
    
    --[[ not too sure about this...
    local offset = 0
    if math.abs(localplayer.cat.data.vely)>12 then
        offset = localplayer.cat.data.vely
        if offset > 0 then
            offset = offset-12
        else
            offset = offset+12
        end
    end
    +offset*5
    ]]

    CAMERA.y = math.floor((CAMERA.last.y)+math.random(-CAMERA.shake,CAMERA.shake)+CAMERA.offset.y)
    --cameraY = (cameraTarget.y)+math.random(-cameraShake,cameraShake)+cameraYoffset
    CAMERA.x = math.floor((CAMERA.last.x)+math.random(-CAMERA.shake,CAMERA.shake)+CAMERA.offset.x)

    --local velx,vely = CAMERA.target.data.velx,CAMERA.target.data.vely
    --CAMERA.zoom = math.sqrt(velx^2 + vely^2)
    CAMERA.zoom = GAME.zoom

    if GAME.playerball then
        if love.keyboard.isDown("w") then
            GAME.playerball.data.vely = GAME.playerball.data.vely-0.03*dt*60
        end
        if love.keyboard.isDown("s") then
            GAME.playerball.data.vely = GAME.playerball.data.vely+0.03*dt*60
        end
        if love.keyboard.isDown("d") then
            GAME.playerball.data.velx = GAME.playerball.data.velx+0.03*dt*60
        end
        if love.keyboard.isDown("a") then
            GAME.playerball.data.velx = GAME.playerball.data.velx-0.03*dt*60
        end
    end

    if love.keyboard.isDown("delete") then
        local mx, my = love.mouse.getPosition()
        local mouse = localize(mx, my, true)
        local brushRadius = 24

        for i = #ENTITIES, 1, -1 do
            local entity = ENTITIES[i]
            if entity and entity.data and entity.data.x and entity.data.y then
                local dx = entity.data.x - mouse.x
                local dy = entity.data.y - mouse.y
                local hitDist = brushRadius + (entity.data.radius or 16)
                if dx * dx + dy * dy <= hitDist * hitDist then
                    print(entity.type)
                    if GAME.playerball ~= entity then
                        for h,record in ipairs(MAP.entities) do
                            if record.id == entity.id then
                                table.remove(MAP.entities,h)
                                print("found the bastard!!")
                            end
                        end
                        table.destroy(ENTITIES, entity)
                        
                    end
                end
            end
        end

        for i = #WALLS, 1, -1 do -- CHECK THE GODDAMN COLLISSION AND KILL THE BASTARD!!!
            local wall = WALLS[i]
            local ax, ay, bx, by
            if not (wall.ax and wall.ay and wall.bx and wall.by) then
                ax, ay = math.rotate(wall.x - wall.width, wall.y, wall.x, wall.y, wall.angle)
                bx, by = math.rotate(wall.x + wall.width, wall.y, wall.x, wall.y, wall.angle)
            else
                ax, ay, bx, by = wall.ax, wall.ay, wall.bx, wall.by
            end

            local abx, aby = bx - ax, by - ay
            local lenSq = abx * abx + aby * aby
            local t = 0
            if lenSq > 0 then
                t = math.clamp(((mouse.x - ax) * abx + (mouse.y - ay) * aby) / lenSq, 0, 1)
            end
            local cx, cy = ax + abx * t, ay + aby * t
            local dx, dy = mouse.x - cx, mouse.y - cy
            if dx * dx + dy * dy <= brushRadius * brushRadius then
                for h,record in ipairs(MAP.walls) do
                    if record.id == wall.id then
                        table.remove(MAP.walls,h)
                        print("found the bastard!!")
                    end
                end
                table.destroy(WALLS, wall)
                
            end
        end
    end
    if GAME.playerball then
        MAP.startingpos = {x=GAME.playerball.data.x,y=GAME.playerball.data.y}
    end
end

function love.draw()
    CAMERA.width = love.graphics.getWidth()
    CAMERA.height = love.graphics.getHeight()
    if GAME.done then
        love.graphics.setColor(1,1,1,1)
        
        DrawSprite(
            "win",
            nil,
            nil,
            CAMERA.width/2,
            CAMERA.height/2,
            1,
            1,
            0
        )
        love.graphics.setFont(Fonts.debug)
        local scale = 1
        love.graphics.setColor(0,0,0,1)
        love.graphics.printf(
            "cover art by @kindnessNBDE on telegram",
            CAMERA.width/2-315,
            CAMERA.height/2+190,
            1000,
            "left",
            0,
            scale,
            scale
        )
        love.graphics.printf(
            "music by zendex (zendex21 on discord and @griblenin202 on telegram)",
            CAMERA.width/2-315,
            CAMERA.height/2+205,
            1000,
            "left",
            0,
            scale,
            scale
        )
        love.graphics.printf(
            "game by persikkukusik (persikkukusik. on discord and @kukusikcave on telegram)",
            CAMERA.width/2-315,
            CAMERA.height/2+220,
            2000,
            "left",
            0,
            scale,
            scale
        )
        return
    end
    if GAME.flash > 0 then
        love.graphics.setColor(1,1,1,1)
        love.graphics.rectangle("fill",0,0,CAMERA.width,CAMERA.height)
        GAME.flash = GAME.flash - 1
        return
    end
    if GAME.background then
        love.graphics.setColor(1,1,1,1)
        local parallax = 1.0
        local texture = GAME.background.texture
        local dimensions = GetSpriteDimensions(texture)
        local scale = GAME.background.zoom * CAMERA.zoom
        local tileW = dimensions.w * scale
        local tileH = dimensions.h * scale
        local offsetX = (CAMERA.width / 2 - math.floor(CAMERA.x) * CAMERA.zoom / parallax) % tileW
        local offsetY = (CAMERA.height / 2 - math.floor(CAMERA.y) * CAMERA.zoom / parallax) % tileH
        for i = -1, math.ceil(CAMERA.width / tileW) do
            local left = math.floor(offsetX + i * tileW + 0.5)
            local right = math.floor(offsetX + (i + 1) * tileW + 0.5)

            for j = -1, math.ceil(CAMERA.height / tileH) do
                local top = math.floor(offsetY + j * tileH + 0.5)
                local bottom = math.floor(offsetY + (j + 1) * tileH + 0.5)

                
                DrawSprite(
                    texture,
                    nil,
                    nil,
                    left,
                    top,
                    (right - left + 1) / dimensions.w,
                    (bottom - top + 1) / dimensions.h,
                    0,
                    nil
                )
            end
        end
    end

    local drawList = {}
    for _, item in ipairs(ENTITIES) do
        table.insert(drawList,item)
    end
    table.sort(drawList, -- sorting by the id so they wouldn't flicker!!!
    function(a, b)
        local za = a.zindex or 0
        local zb = b.zindex or 0
        if za ~= zb then
            return za < zb
        end
        local ya = (a.data and a.data.y) or 0
        local yb = (b.data and b.data.y) or 0
        if ya ~= yb then
            return ya < yb
        end
        return a.id < b.id
    end)
    
    for _, entity in ipairs(drawList) do
        
        if entity.data.alive ~= nil then
            if entity.data.alive == false then
                goto continue
            end
        end
        local BGmutliplier = {x=1,y=1}
        -- ALWAYS reset bounds to false at the start of each entity
        local bounds = false
        local dimensions
        if entity.data.image then
            if not entity.data.crop then
                dimensions = GetSpriteDimensions(entity.data.image,entity.data.sprite,entity.data.frame)
            else
                dimensions = {
                    ox = 0,
                    oy = 0,
                    w = entity.data.crop.w,
                    h = entity.data.crop.h
                }
            end
            
            if entity.data.background == true then
                BGmutliplier.x = 1/entity.data.parallax
                BGmutliplier.y = 1/entity.data.parallax
            end

            local halfW = (CAMERA.width / 2) / CAMERA.zoom * BGmutliplier.x
            local halfH = (CAMERA.height / 2) / CAMERA.zoom * BGmutliplier.y

            local cameraTopLeft = {x = CAMERA.x - halfW, y = CAMERA.y - halfH}
            local cameraBottomRight = {x = CAMERA.x + halfW, y = CAMERA.y + halfH}
            local entityX,entityY = entity.data.x,entity.data.y
            if entity.data.visualOffsetX then
                entityX = entityX + entity.data.visualOffsetX
            end
            if entity.data.visualOffsetY then
                entityY = entityY + entity.data.visualOffsetY
            end
            if dimensions then
                bounds = InBounds(
                    cameraTopLeft.x-CAMERA.width/2,cameraTopLeft.y-CAMERA.height/2,
                    cameraBottomRight.x+CAMERA.width/2,cameraBottomRight.y+CAMERA.height/2,
                    entityX-dimensions.ox, entityY-dimensions.oy,
                    entityX-dimensions.ox+dimensions.w, entityY-dimensions.oy+dimensions.h
                
                )
                entity.data.onscreen = bounds
                --[[
                if debug == true and bounds == true then
                    drawn = drawn + 1
                end
                ]]
            end
        else
            bounds = false 
        end
        
        if bounds then
            -- EVERY ENTITY HAS INDEPENDENT CURRENT FRAME!!
            local frame
            if entity.data.frame then
                frame = math.floor(entity.data.frame)
            else
                frame = nil
            end
            local alpha = entity.data.opacity or 1

            if entity.data.color then
            entity.data.color[4] = alpha
                love.graphics.setColor(entity.data.color)
            elseif entity.data.opacity then
                love.graphics.setColor(1, 1, 1, entity.data.opacity)
            end

            local xoffset = 0
            local yoffset = 0
            if entity.data.visualOffsetX then xoffset = entity.data.visualOffsetX end
            if entity.data.visualOffsetY then yoffset = entity.data.visualOffsetY end
            
            local sprite = nil
            if entity.data.sprite then
                sprite = entity.data.sprite
            end
            local scaleX = entity.data.visualScaleX or 1
            local scaleY = entity.data.visualScaleY or 1
            local scale = entity.data.visualScale or 1
            scaleX = scaleX*scale
            scaleY = scaleY*scale
            
            if entity.data.shader then
                if entity.data.shaderDuration then
                    if entity.data.shaderDuration > 0 then
                        love.graphics.setShader(entity.data.shader)
                        entity.data.shaderDuration = entity.data.shaderDuration - 1
                    end
                else
                    love.graphics.setShader(entity.data.shader)
                end
            end
            local crop = nil
            if entity.data.crop then
                crop = entity.data.crop
            end
            local rotation = 0
            if entity.data.rotation then
                rotation = entity.data.rotation
            end

            if entity.data.image then
                local x,y = entity.data.x,entity.data.y
                if dimensions.w%2 == 0 then
                    x = x + 1
                end

                if dimensions.h%2 == 0 then
                    y = y + 1.0
                end

                local pos = localize(math.floor(x+xoffset),math.floor(y+yoffset),false,false)
                pos.x = math.floor((pos.x)*BGmutliplier.x)
                pos.y = math.floor((pos.y)*BGmutliplier.y)
                DrawSprite(
                    entity.data.image,
                    sprite,
                    frame,
                    pos.x,
                    pos.y,
                    scaleX*CAMERA.zoom,
                    scaleY*CAMERA.zoom,
                    rotation,
                    crop
                )
            end
            
            
        end
        if entity.data.ax then -- what if this is a line? DRAW IT!!!
            if entity.data.ax then -- what if this is a line? DRAW IT!!!
                local a = localize(entity.data.ax, entity.data.ay)
                local b = localize(entity.data.bx, entity.data.by)
                local c = entity.data.color or {1,1,1}
                love.graphics.setColor(c[1], c[2], c[3], entity.data.opacity or 1)
                love.graphics.line(a.x, a.y, b.x, b.y)
            end
        end
        love.graphics.setShader()
        love.graphics.setColor(1,1,1,1)
        ::continue::
    end
    
    local TRIM    = 2    -- px of border trimmed where two tiles join (0 if none)
    local OVERLAP = 1    -- px each piece extends into the next to hide hairline seams

    for _, wall in ipairs(WALLS) do
        local ax, ay, bx, by
        if not (wall.ax and wall.ay and wall.bx and wall.by) then
            ax, ay = math.rotate(wall.x - wall.width, wall.y, wall.x, wall.y, wall.angle)
            bx, by = math.rotate(wall.x + wall.width, wall.y, wall.x, wall.y, wall.angle)
        else
            ax, ay, bx, by = wall.ax, wall.ay, wall.bx, wall.by
        end

        local dim   = GetSpriteDimensions("wall")
        local W, H  = dim.w, dim.h
        local angle = math.atan2(by - ay, bx - ax)
        local D     = math.sqrt((bx - ax)^2 + (by - ay)^2)   -- wall length, world units
        local zoom  = CAMERA.zoom
        local pos   = localize(ax, ay, false)

        local dirx, diry   = math.cos(angle), math.sin(angle)
        local perpx, perpy = math.cos(angle + math.rad(90)), math.sin(angle + math.rad(90))

        -- Build the list of pieces: {start = distance from A, srcx = crop x, w = visible width}
        local pieces = {}
        if D <= W then
            pieces[1] = { start = 0, srcx = 0, w = D }
        else
            pieces[1] = { start = 0, srcx = 0, w = W - TRIM }          -- first: keep left border
            local p = W - TRIM
            while D - p > W - TRIM do                                  -- middles: both borders trimmed
                pieces[#pieces + 1] = { start = p, srcx = TRIM, w = W - 2 * TRIM }
                p = p + (W - 2 * TRIM)
            end
            local vis = D - p                                          -- last: keep right border
            pieces[#pieces + 1] = { start = p, srcx = W - vis, w = vis }
        end

        for i, pc in ipairs(pieces) do
            local w = pc.w
            -- extend forward to overlap the next piece (not the last one)
            if i < #pieces then w = w + OVERLAP end

            local centerAlong = pc.start + w / 2
            local x = pos.x + (dirx * centerAlong + perpx * (H / 2)) * zoom
            local y = pos.y + (diry * centerAlong + perpy * (H / 2)) * zoom

            DrawSprite("wall", nil, nil, x, y, zoom, zoom, angle,
                { x = pc.srcx, y = 0, w = w, h = H })
        end
    end
    love.graphics.setLineWidth(1)

    for i,wall in ipairs(WALLS) do
        local ax, ay, bx, by
        if not (wall.ax and wall.ay and wall.bx and wall.by) then
            ax, ay = math.rotate(wall.x - wall.width, wall.y, wall.x, wall.y, wall.angle)
            bx, by = math.rotate(wall.x + wall.width, wall.y, wall.x, wall.y, wall.angle)
        else
            ax, ay, bx, by = wall.ax, wall.ay, wall.bx, wall.by
        end
        --if GAME.settings.debug then
            
            local a, b = localize(ax, ay), localize(bx, by)
            love.graphics.line(a.x, a.y, b.x, b.y)
        --end
    end
    


    --drawing intentionally ugly healthbars!! (they remind me of old roblox)
    for i,entity in ipairs(ENTITIES) do
        if (not entity.data.hp) or entity.data.noHpBar then goto continue end
        if entity.data.hp >= entity.data.hpMax then goto continue end
        love.graphics.setColor(1,0,0,1)
        local pos = localize(entity.data.x,entity.data.y)
        love.graphics.rectangle(
            "fill",
            pos.x-50*CAMERA.zoom,
            pos.y+50*CAMERA.zoom,
            100*CAMERA.zoom,
            10*CAMERA.zoom
        )
        love.graphics.setColor(0,1,0,1)
        love.graphics.rectangle(
            "fill",
            pos.x-50*CAMERA.zoom,
            pos.y+50*CAMERA.zoom,
            (entity.data.hp/entity.data.hpMax)*100*CAMERA.zoom,
            10*CAMERA.zoom
        )
        ::continue::
    end
    love.graphics.setColor(1,1,1,1)

    -- then comes the ui....!!!!!!!!!!!!!!!!!!!!

    if GAME.drag then
        local oldx,oldy = GAME.drag.x, GAME.drag.y
        local newx,newy = love.mouse.getPosition()
        love.graphics.setColor(1,1,1,1)
        
        local dx,dy = oldx-newx,oldy-newy
        
        local angle = math.atan2(dy,dx)
        
        
        if GAME.drag.type == "wall" then
            local c = {
                x=(oldx+newx)/2,
                y=(oldy+newy)/2
            }
            
            local offset = math.look(angle - math.rad(90))
            love.graphics.setColor(0.8,0.2,0.2,1)
            love.graphics.line(oldx,oldy,newx,newy)
            love.graphics.setColor(1,1,1,1)
            DrawSprite(
                "arrow",
                nil,
                nil,
                c.x+offset.x*-16,
                c.y+offset.y*-16,
                1,
                1,
                angle - math.rad(90)
            )
            love.graphics.setColor(0.8,0.2,0.2,1)
            love.graphics.circle("fill",oldx,oldy,5)
            love.graphics.circle("fill",newx,newy,5)
        else
            love.graphics.setColor(0,0,0,1)
            love.graphics.setLineWidth(8)
            love.graphics.line(oldx,oldy,newx,newy)
            love.graphics.circle("fill",oldx,oldy,6)

            love.graphics.setColor(1,1,1,1)
            love.graphics.setLineWidth(3)
            love.graphics.line(oldx,oldy,newx,newy)
            love.graphics.circle("fill",oldx,oldy,4)
            
            DrawSprite(
                "arrow",
                nil,
                nil,
                newx,
                newy,
                2,
                2,
                angle - math.rad(180)
            )
            
        end

        
        
    end

    if GAME.SPLASH.duration < 60 then
        --local hold = GAME.SPLASH.hold or 0
        love.graphics.setFont(Fonts.impacted)
        local color = GAME.SPLASH.color or {1,1,1,1}
        color[4] = 2-GAME.SPLASH.duration/30
        love.graphics.setColor(color)
        local scale = math.clamp(1-GAME.SPLASH.duration/15,0,1)
        love.graphics.printf(
            GAME.SPLASH.text,
            CAMERA.width/2-100-scale*80,
            CAMERA.height/2,200,
            "center",
            0,
            1+scale
        )
        love.graphics.setColor(1,1,1,1)
    end

    if GAME.HINT.timer < GAME.HINT.duration then
        love.graphics.setFont(Fonts.determination)
        local color = GAME.HINT.color or {1,1,1,1}
        color[4] = GAME.HINT.duration-GAME.HINT.timer
        love.graphics.setColor(color)
        local scale = 1
        love.graphics.printf(
            GAME.HINT.text,
            CAMERA.width/2-150-scale*80,
            CAMERA.height/2,
            800,
            "center",
            0,
            0.6
        )
        love.graphics.setColor(1,1,1,1)
    end
    
    if GAME.KEYS.required > 0 and GAME.playerball then
        if GAME.KEYS.current < GAME.KEYS.required then
        for i,key in ipairs(ENTITIES) do
            if key.type == "key" then
                local ax,ay = GAME.playerball.data.x, GAME.playerball.data.y
                local bx,by = key.data.x, key.data.y
                local cx,cy = ax-bx,ay-by
                local dist = math.sqrt(cx^2 + cy^2)
                print(dist)
                
                if dist > 150 then
                    local angle = math.atan2(by-ay,bx-ax)
                    local look = math.look(angle)
                    local pulse = math.sin(GAME.TIME*2)
                    local off = {
                        x = look.x*(150*(1+pulse*0.05)),
                        y = look.y*(150*(1+pulse*0.05))
                    }
                    DrawSprite(
                        "key",
                        nil,
                        nil,
                        CAMERA.width/2 + off.x,
                        CAMERA.height/2 + off.y,
                        0.8,
                        0.8
                    )
                    DrawSprite(
                        "arrow",
                        nil,
                        nil,
                        CAMERA.width/2 + off.x*1.3,
                        CAMERA.height/2 + off.y*1.3,
                        2,
                        2,
                        angle + math.rad(180)
                    )
                end
            end
        end
    else
        for i,key in ipairs(ENTITIES) do
            if key.type == "hole" then
                local ax,ay = GAME.playerball.data.x, GAME.playerball.data.y
                local bx,by = key.data.x, key.data.y
                local cx,cy = ax-bx,ay-by
                local dist = math.sqrt(cx^2 + cy^2)
                print(dist)
                
                if dist > 150 then
                    local angle = math.atan2(by-ay,bx-ax)
                    local look = math.look(angle)
                    local pulse = math.sin(GAME.TIME*2)
                    local off = {
                        x = look.x*(150*(1+pulse*0.05)),
                        y = look.y*(150*(1+pulse*0.05))
                    }
                    DrawSprite(
                        "hole",
                        nil,
                        nil,
                        CAMERA.width/2 + off.x,
                        CAMERA.height/2 + off.y,
                        0.8,
                        0.8
                    )
                    DrawSprite(
                        "arrow",
                        nil,
                        nil,
                        CAMERA.width/2 + off.x*1.3,
                        CAMERA.height/2 + off.y*1.3,
                        2,
                        2,
                        angle + math.rad(180)
                    )
                end
            end
        end
    end
    end




    if GAME.playerball then
        love.graphics.setColor(1,1,1,1)
        for i=1,GAME.playerball.data.hpMax do
            local sprite = "heart"
            if i > GAME.playerball.data.hp then
                sprite = "heartbroken"
            end
            local pain = {
                x = math.random(-CAMERA.shake*100,CAMERA.shake*100)/100,
                y = math.random(-CAMERA.shake*100,CAMERA.shake*100)/100
            }
            local ball = GAME.playerball or {
                data = {
                    velx = 0,
                    vely = 0
                }
            }
            local offset = {
                x = pain.x - ball.data.velx/5,
                y = pain.y - ball.data.vely/5
            }
            local scale = {x=1,y=1}
            if i == GAME.playerball.data.hp then
                local t = 0.9+(1-GAME.MUSICTIMER)*0.2
                scale = {
                    x = t,
                    y = t
                }
            end
            DrawSprite(
                sprite,
                nil,
                nil,
                64*i-32+offset.x,
                32+offset.y,
                scale.x,
                scale.y
            )
        end
        
        for i=1,GAME.KEYS.required do
            local sprite = "key"
            if i > GAME.KEYS.current then
                sprite = "keyempty"
            end
            local scale = 1
            if i == GAME.KEYS.current then
                scale = 1+GAME.KEYS.animation/6
                love.graphics.setColor(1,1,1-GAME.KEYS.animation,1)
            end
            DrawSprite(
                sprite,
                nil,
                nil,
                CAMERA.width-64+32,
                CAMERA.height-i*64+32,
                scale,
                scale
            )
        end
    end

    
    love.graphics.setColor(1,1,1,1)
    local hurtTimer = 0
    if GAME.playerball then
        local speed = (GAME.playerball.data.hpMax - GAME.playerball.data.hp+1)*5
        DrawSprite(
            "life",
            nil,
            nil,
            CAMERA.width-64,
            64,
            2+math.sin(GAME.TIME*(speed))*0.25,
            2+math.cos(GAME.TIME*(speed))*0.25
        )
        hurtTimer = GAME.playerball.data.hurtTimer
        
    else
        local d = GetSpriteDimensions("bloodoverlay")
        DrawSprite(
            "bloodoverlay",
            nil,
            nil,
            CAMERA.width/2,
            CAMERA.height/2,
            (1/d.w)*CAMERA.width,
            (1/d.h)*CAMERA.height
        )
        hurtTimer = 1
    end
    love.graphics.setColor(1,1,1,hurtTimer-math.random(0,10)/100)
    local d = GetSpriteDimensions("bloodvignette")
    DrawSprite(
        "bloodvignette",
        nil,
        nil,
        CAMERA.width/2,
        CAMERA.height/2,
        (1/d.w)*CAMERA.width,
        (1/d.h)*CAMERA.height
    )
    
    love.graphics.setColor(math.random(0,100)/100,math.random(0,100)/100,math.random(0,100)/100,1)
    love.graphics.setFont(Fonts.clock)
    local time = GAME.maxTIME-GAME.TIME
    local label = math.floor(time)%60 .. ":" .. math.floor(time*1000)%1000
    if math.floor(time*100)%100 < 10 then
        label = label .. 0
    end
    if math.floor(time)%60 < 10 then
        label = 0 .. label
    end

    if GAME.maxTIME-GAME.TIME < 15 then
        love.graphics.setColor(0,0,0)
    end
    label = math.floor(time/60) .. ":" .. label
    love.graphics.printf(
        label,
        CAMERA.width/2-110+math.sin(time*10)*5,
        CAMERA.height-35+math.cos(time*10/2)*5,
        700,
        "left"

    )
    love.graphics.setColor(1,1,1,1)
    
    if GAME.maxTIME-GAME.TIME < 15 then
        love.graphics.setColor(1,math.sin(GAME.TIME*6),math.sin(GAME.TIME*6))
    end
    love.graphics.setFont(Fonts.clock)
    love.graphics.printf(
        label,
        CAMERA.width/2-110,
        CAMERA.height-35,
        700,
        "left"

    )

    love.graphics.setColor(1,0,0,1)
    love.graphics.setFont(Fonts.typistys)

    love.graphics.printf(
        "THE WORLD IS ENDING IN:",
        CAMERA.width/2-285,
        CAMERA.height-15,
        700,
        "left",
        0,
        0.4,
        0.4

    )

    if GAME.playerball then
        love.graphics.setColor(1,1,1,1)
        local weapon = GAME.playerball.data.weapon
        if weapon then
            print((60-weapon.data.shootTimer)/120)
            GAME.bulletanimation = GAME.bulletanimation + (60-weapon.data.shootTimer)/120
            
            for i=1,weapon.data.bullets do
                local offset = math.sin(i/1+GAME.bulletanimation)
                DrawSprite(
                    "bulletUI",
                    nil,
                    nil,
                    60+offset*(60-weapon.data.shootTimer)/2,
                    CAMERA.height+15-i*30
                )
            end
        end
    end
    if not GAME.settings.debug then
        if GAME.HITS <= 0 then
            local d = GetSpriteDimensions("vignette")
            DrawSprite(
                "vignette",
                nil,
                nil,
                CAMERA.width/2,
                CAMERA.height/2,
                (1/d.w)*CAMERA.width,
                (1/d.h)*CAMERA.height
            )
            love.graphics.setColor(0,0,0.1,0.75)
            love.graphics.rectangle(
                "fill",
                0,0,
                CAMERA.width,CAMERA.height
            )
            love.graphics.setColor(1,1,1,1)
            local time = GAME.TIME
            if time > -1 then
                local squish = math.random(0,100)/1000
                DrawSprite(
                    "clock",
                    nil,
                    nil,
                    CAMERA.width/2,
                    CAMERA.height/2+((CAMERA.height/2)*((1-math.clamp((time+1)/1,0,1))^12)), -- a horrifying line.
                    1+squish,
                    1-squish,
                    math.rad(math.random(-5,5))
                )
            end
        else
            local t = (3-GAME.TIME)/3
            love.graphics.setColor(1,1,1,t)
            love.graphics.rectangle(
                "fill",
                0,0,
                CAMERA.width,CAMERA.height
            )
        end

        
    end

    love.graphics.setFont(Fonts.determination)
    local opacity = 0
    if GAME.LOADTIME ~= true then
        opacity = math.clamp(1-GAME.LOADTIME,0,1)
    end
    if GAME.LOADTIME < 0 then
        opacity = math.clamp(1+GAME.LOADTIME+0.1,0,1)
    end
  
    local state = "LOADED"
    if GAME.LOADTIME < 0 then
        state = "SAVED"
    end
    love.graphics.setColor(1,1,0,opacity)
    local loadname = GAME.LOADNAME or "blank"
    love.graphics.printf(
        "FILE \"" .. loadname .. "\" " .. state,
        5,
        CAMERA.height-35,
        500,
        "left",
        0,
        1,
        1

    )
    


    

    if GAME.hitstop then
        if GAME.hitstop.type then
            if GAME.hitstop.type == "KEY" then
                love.graphics.setColor(0,0,0,0.8)
                love.graphics.rectangle("fill",0,0,CAMERA.width,CAMERA.height)
                love.graphics.setColor(1,1,1,1)
                DrawSprite(
                    "key",
                    nil,
                    nil,
                    CAMERA.width/2,
                    CAMERA.height/2,
                    2,
                    2
                )
            end
        end
    end


    if GAME.TIME > GAME.maxTIME-0.5 then
        love.graphics.setBlendMode("multiply","premultiplied")
        love.graphics.setColor(1,0,0,1)
        love.graphics.rectangle("fill",0,0,CAMERA.width,CAMERA.height)
    end
    love.graphics.setBlendMode("alpha")

    if GAME.paused and not GAME.done then
        local d = GetSpriteDimensions("vignette")
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.rectangle("fill", 0, 0, CAMERA.width, CAMERA.height)
        love.graphics.setColor(1, 1, 1, 1)

        love.graphics.setColor(1, 1, 1, 1)
        DrawSprite(
            "vignette",
            nil,
            nil,
            CAMERA.width / 2,
            CAMERA.height / 2,
            (1 / d.w) * CAMERA.width,
            (1 / d.h) * CAMERA.height,
            0
        )
        love.graphics.setNewFont(15)
        love.graphics.setFont(Fonts.typistys)
        
        local i = 0
        for key,option in ipairs(GAME.menus[GAME.currentmenu]) do -- FINALYYY Using pairs instead of ipairs oh my GOD
            i = i + 1
            love.graphics.setColor(0.3,0.3,0.3,1.0)
            local offset = {x=0,y=0}
            if i == GAME.menuoption then
                love.graphics.setColor(1,1,1,1.0)
                offset = {
                    x = math.random(-1,1),
                    y = math.random(-1,1)
                }
            end
            
            love.graphics.printf(
                option.label(),
                16+offset.x,
                -16+(i*30)+offset.y,
                CAMERA.width
            )
        end

        love.graphics.setColor(1, 1, 1, 1)
        DrawSprite(
            "logo",
            nil,
            nil,
            CAMERA.width/2,
            CAMERA.height/2,
            1,
            1
        )
        
    end
    
end

local function ballDrag(x,y,state)
    if GAME.paused then
        GAME.drag = false
        return
    end
    if not GAME.playerball then return end
    if state == "start" then
        GAME.olddrag = GAME.playerball.data.drag
        GAME.playerball.data.drag = 0
        GAME.drag = {
            x = x,
            y = y,
            velx = GAME.playerball.data.velx,
            vely = GAME.playerball.data.vely,
            type = "ball"
        }
        if GAME.HITS <= 0 and not GAME.settings.debug then return end
        GAME.TIMESCALE.offset = 0.25
        PlayGameSound("grab",1,1,nil,true,GAME.playerball)
        --GAME.playerball.data.velx = 0
        --GAME.playerball.data.vely = 0
    elseif state == "end" then
        GAME.playerball.data.drag = GAME.olddrag
        
        
        
        local oldx,oldy = GAME.drag.x, GAME.drag.y
        local newx,newy = love.mouse.getPosition()
        GAME.drag = false
        if GAME.HITS <= 0 and not GAME.settings.debug then return end
        GAME.playerball.data.velx = (oldx-newx)*GAME.playerpower
        GAME.playerball.data.vely = (oldy-newy)*GAME.playerpower
        GAME.HITS = GAME.HITS + 1
        GAME.TIMESCALE.offset = 1.0
        PlayGameSound("hit",1,1,nil,true,GAME.playerball)
        GAME.drag = false
    end
end

local function wallDrag(x,y,state)
    if GAME.paused then
        GAME.drag = false
        return
    end
    if state == "start" then
        
        -- PlaySound("grab")
        GAME.drag = {
            x = x,
            y = y,
            type = "wall"
        }
    elseif state == "end" then
        
        local ap = localize(GAME.drag.x,GAME.drag.y,true)
        local bp = localize(x,y,true)
        GAME.NEXT_ID = (GAME.NEXT_ID or 0) + 1
        local wallId = GAME.NEXT_ID
        local wall = {
            type = "wall",
            id = wallId,
            ax = ap.x,
            ay = ap.y,
            bx = bp.x,
            by = bp.y,
            bounciness = 1.0
        }
        table.insert(WALLS, wall)
        table.insert(MAP.walls, {
            id = wallId,
            ax = ap.x,
            ay = ap.y,
            bx = bp.x,
            by = bp.y
        })
        GAME.drag = false
        table.insert(GAME.UNDOHISTORY,wall.id)
    end

end

function love.mousepressed(x,y,button)
    if button == 1 and not GAME.drag then
        if GAME.playerball then
            ballDrag(x,y,"start")
        end
    end
    if button == 3 then
        if not GAME.drag then
            wallDrag(x,y,"start")
        end
        
    end
    if button == 2 then
        if GAME.playerball then
            if GAME.playerball.data.weapon then
                GAME.playerball.data.weapon.data.shoot()
            end
        end
    end

end

function love.mousereleased(x,y,button)
    if button == 1 and GAME.drag then
        if GAME.drag.type == "ball" then
            ballDrag(x,y,"end")
        end
    end
    if button == 3 and GAME.drag then
        if GAME.drag.type == "wall" then
            wallDrag(x,y,"end")
        end
    end
    
end

function love.mousemoved(x,y)
    if GAME.playerball then
        x,y = love.mouse.getPosition()
        local aim = localize(x,y,true)

        GAME.playerball.data.aim = aim
    end
end

function love.wheelmoved(x,y)
    if y > 0 then
        if GAME.zoom/0.9 < 10 then
            GAME.zoom = GAME.zoom/0.9
        end
    else
        if GAME.zoom*0.9 > 0.1 then
            GAME.zoom = GAME.zoom*0.9
        end
    end
end



function love.keypressed(key)
    GAME.KEYSHELD[key] = true
    if key == "escape" and not GAME.done then
        GAME.paused = not GAME.paused
        GAME.currentmenu = "pause"
        GAME.menuoption = 1
    end
    if GAME.paused and not GAME.done then
        if key == "w" or key == "up" then
            local menu = GAME.menus[GAME.currentmenu]
            local count = menu and math.countKeys(menu) or 0
            if count > 0 then
                GAME.menuoption = (GAME.menuoption - 2) % count + 1
            end
            PlaySound("menu_move", nil, nil, nil, true)
            print(GAME.menuoption)
        end
        if key == "s" or key == "down" then
            local menu = GAME.menus[GAME.currentmenu]
            local count = menu and math.countKeys(menu) or 0
            if count > 0 then
                GAME.menuoption = (GAME.menuoption % count) + 1
            end
            PlaySound("menu_move", nil, nil, nil, true)
            print(GAME.menuoption)
        end
        if key == "return" or key == "kpenter" then
            local option = getMenuOption(GAME.menuoption)
            if option and option.pressed then
                option.pressed()
                PlaySound("menu_set", nil, nil, nil, true)
            end
            
        end
        if key == "d" or key == "right" then
            local option = getMenuOption(GAME.menuoption)
            if option and option.pressed then
                option.pressed(1)
            end
            PlaySound("menu_move", nil, nil, nil, true)
        end
        if key == "a" or key == "left" then
            local option = getMenuOption(GAME.menuoption)
            if option and option.pressed then
                option.pressed(-1)
            end
            PlaySound("menu_move", nil, nil, nil, true)
        end
    else
        local x,y = love.mouse.getPosition()
        local pos = localize(x,y,true)
        local function spawn(type)
            local entity = NewEntity(type)

            
            entity.data.x = pos.x
            entity.data.y = pos.y
            if type ~= "ball" then
                table.insert(MAP.entities,{
                    id = entity.id,
                    type = type,
                    pos = pos
                })

                table.insert(GAME.UNDOHISTORY,entity.id)
            end
            
            return entity
        end
        if key == "b" then
            local ball = spawn("ball")
            ball.data.bounciness = 1.0
            ball.data.drag = 0.0
            ball.data.velx = math.random(-50,50)
            ball.data.vely = math.random(-50,50)
        end
        if key == "c" then
            spawn("coin")
        end
        if key == "f" then
            spawn("checkpoint")
        end
        if key == "g" then
            spawn("gun")
        end
        if key == "x" and GAME.playerball then
            spawn("shotgun")
        end
        if key == "v" then
            spawn("saw")
        end
        if key == "l" then
            if GAME.KEYS.lctrl then
                loadmap("edit")
            else
                spawn("key")
            end
        end

        if key == "h" then
            spawn("hole")
        end

        if key == "s" and GAME.KEYSHELD.lctrl then
            savemap("edit")
        end
        if key == "l" and GAME.KEYSHELD.lctrl then
            loadmap("edit")
        end

        if key == "z" and GAME.KEYSHELD.lctrl then
            -- UNDO UNDO
            local id = GAME.UNDOHISTORY[#GAME.UNDOHISTORY]
            for i, entity in ipairs(ENTITIES) do
                if entity.id == id then
                    table.destroy(ENTITIES,entity)
                end
            end
            for i, wall in ipairs(WALLS) do
                if wall.id == id then
                    table.destroy(WALLS,wall)
                end
            end

            for h,record in ipairs(MAP.entities) do
                if record.id == id then
                    table.remove(MAP.entities,h)
                    print("found the bastard!!")
                end
            end
            for h,record in ipairs(MAP.walls) do
                if record.id == id then
                    table.remove(MAP.walls,h)
                    print("found the bastard!!")
                end
            end
            table.remove(GAME.UNDOHISTORY,#GAME.UNDOHISTORY)

        end

        if key == "f3" then
            GAME.settings.debug = not GAME.settings.debug
        end

        if key == "k" then
            if GAME.playerball then
                GAME.playerball.data.damage(GAME.playerball.data.hp)
            end
        end
    end
end

function love.keyreleased(key)
    GAME.KEYSHELD[key] = false
end

function love.quit()
    savemap("autosave")
    SaveVar("settings",GAME.settings)
end
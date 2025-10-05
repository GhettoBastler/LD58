pico-8 cartridge // http://www.pico-8.com
version 43
__lua__
-- LD58
-- ghettobastler

function bind(func, ...)
    local params = {...}
    return function () return func(unpack(params)) end
end


function enter_scene(scene, ...)
    -- reset camera
    camera()
    -- stop looping sound on channel 0
    sfx(-2, 0)
    -- stop music
    music(-1)
    -- game loop
    -- _update = bind(scene.update, scene)
    _update60 = bind(scene.update, scene)
    _draw = bind(scene.draw, scene)
    -- initialize scene
    scene:init(...)
end


function approach(value, target, amount)
    if value < target then
        return min(value + amount, target)
    else
        return max(value - amount, target)
    end
end


function symrnd(maxval)
    return rnd(2*maxval) - maxval
end


-- Vector
function vec(x, y)
    return {x=x or 0, y=y or 0}
end


function vec_to_coords(vec)
    return vec.x, vec.y
end


function vsmag(v)
    return v.x^2 + v.y^2
end


function vnorm(v)
    local sm = vsmag(v)
    if sm > 0 then
        return vmul(v, 1/sqrt(sm))
    else
        return vec()
    end
end


function vmul(v, m)
    return vec(v.x*m, v.y*m)
end


function vadd(v1, v2)
    return vec(v1.x+v2.x, v1.y+v2.y)
end


function vsub(v1, v2)
    return vec(v1.x-v2.x, v1.y-v2.y)
end


function vrot(v, a)
    return vec(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))
end


function vcpy(v)
    return vec(v.x, v.y)
end


function lerp(value, target, ratio)
    if abs(value - target) <= 0.1 then
        return target
    else
        return value + (target - value) * ratio
    end
end

function vlerp(value, target, ratio)
    return vec(lerp(value.x, target.x, ratio), lerp(value.y, target.y, ratio))
end


function vcpy(v)
    return vec(v.x, v.y)
end


function cprint(txt, x, y, c, big)
    local x_offset
    if big then
        txt = "\^w\^t"..txt
        x_offset = 64 - 4*(#tostr(txt)-4)
    else
        x_offset = 64 - 2*#tostr(txt)
    end
    print(txt, x_offset + x, y, c)
end


function save_palettes(address)
    -- save current draw and screen palettes in memory
    memcpy(address, 0x5f00, 0x1f)
end


function restore_palettes(address)
    -- restore draw and screen palettes from memory
    memcpy(0x5f00, address, 0x1f)
end


function taxicab(vec)
    return abs(vec.x)+abs(vec.y)
end


function draw_polygon(points, pos, col, angle, scale)
    color(col)
    line()
    local curr_pt
    local scale = scale or 1
    for point in all(points) do
        line(vec_to_coords(vadd(pos, vrot(vmul(point, scale), angle))))
    end
    line(vec_to_coords(vadd(pos, vrot(vmul(points[1], scale), angle))))
    line()
end


transitions = {}

function transitions.circle_in(center, duration)
    local step = 1/duration
    local radius
    for i=1, duration do
        radius = 182*(i*step)^3
        if radius < 0.5 then
            camera()
            rectfill(0, 0, 128, 128, 0)
        else
            _draw()
            circfill(center.x, center.y, radius, 0x1800)
            flip()
        end
    end
end

function transitions.circle_out(center, duration)
    -- camera() -- reset camera
    for i=1, duration do
        local ratio = (1 - (i / duration))^4
        if ratio < 0.01 then
            -- rectfill(0, 0, 128, 128, 0)
            cls()
        else
            circfill(center.x, center.y, ratio*182, 0x1800)
        end
        flip()
    end
end

function transitions.pan(duration, down)
    -- note: this uses memory adresses 0xc000 to 0xffff, and might glitch if
    -- _draw() writes at these adresses

    -- store current screen in memory
    memcpy(0xc000, 0x6000, 0x2000)
    _draw()
    -- copy new screen to memory
    memcpy(0xe000, 0x6000, 0x2000)

    local step, y, offset = 1/duration
    for i=1, duration do
        local t = 1-i*step
        y = flr(128*(1-(t^3)))
        offset = 0x40 * y
        -- copy saved memory on screen, with offset
        if down then
            -- copy bottom of the current screen and top of the next
            memcpy(0x6000, 0xc000 + offset, 0x2000 - offset) -- curr
            memcpy(0x6000 + 0x2000 - offset, 0xe000, offset) -- new
        else
            -- copy top of the current screen and bottom of the next
            memcpy(0x6000, 0xe000 + 0x2000 - offset, offset) -- new
            memcpy(0x6000 + offset, 0xc000, 0x2000 - offset) -- curr
        end

        flip()
    end
end


-- Adapted from classic by rxi (MIT license)

Object = {}
Object.__index = Object


function Object:new()
end


function Object:extend()
  local cls = {}
  for k, v in pairs(self) do
    if sub(k, 1, 2) == "__" then
      cls[k] = v
    end
  end
  cls.__index = cls
  cls.super = self
  setmetatable(cls, self)
  return cls
end


function Object:__call(...)
  local obj = setmetatable({}, self)
  obj:new(...)
  return obj
end


function Object:is(T)
  local mt = getmetatable(self)
  while mt do
    if mt == T then
      return true
    end
    mt = getmetatable(mt)
  end
  return false
end


Item = Object:extend()

Item.VALUES = {
    1,
    5,
    10,
    50,
}


function Item:new(scene)
    self.scene = scene
end


function Item:init(pos)
    self.pos = vcpy(pos)
    self.state = "falling"
    self.height = -200
end


function Item:update(speed)
    if self.state == "falling" then
        if self.height < 0 then
            self.height += 10*speed
        else
            sfx(11, -1, 4, 1)
            self.height = 0
            self.state = "idle"
        end
    end
end


function Item:get_value()
    return self.VALUES[UPGRADES.loot.rank+1]
end


function Item:draw(shadow)
    if shadow then
        rrectfill(self.pos.x-1, self.pos.y, 2, 2, 0, 1)
    else
        if self.state == "falling" then
            for i=0, 1 do
                line(i+self.pos.x-1, self.pos.y-1+self.height, i+self.pos.x-1, self.pos.y+self.height-10-rnd(10), 9)
            end
        else
            rrectfill(self.pos.x-1, self.pos.y-1+self.height, 2, 2, 0, 9)
            pset(self.pos.x, self.pos.y-1+self.height, 10)
        end
    end
end

function Item:can_pick()
    return self.state == "idle"
end


Particle = Object:extend()

Particle.DRAG = 0.8

function Particle:new(scene, pos, vel, color, radius, ttl)
    self.scene = scene
    self.pos = vcpy(pos)
    self.vel = vcpy(vel)
    self.color = color
    self.radius = radius
    self.ttl = ttl
end

function Particle:update(speed)
    if self.ttl <= 0 then
        self.scene:remove_particle(self)
    else
        self.pos = vadd(self.pos, vmul(self.vel, speed))
        self.vel = vmul(self.vel, self.DRAG^speed)
        self.vel.y += 0.1*speed
        self.ttl -= speed
    end
end

function Particle:draw()
    circfill(self.pos.x, self.pos.y, self.radius, self.color)
end


PItem = Particle:extend()

PItem.DRAG = 0.8

function PItem:new(scene, pos, vel)
    self.super.new(self, scene, pos, vel, 9, 0, 1)
end

function PItem:update(speed)
    self.pos = vadd(self.pos, vmul(self.vel, speed))
    self.vel = vmul(self.vel, self.DRAG^speed)
end

function PItem:draw()
    rrectfill(self.pos.x, self.pos.y+1, 2, 2, 0, 1)
    rrectfill(self.pos.x, self.pos.y, 2, 2, 0, 9)
    pset(self.pos.x, self.pos.y, 10)
end


Player = Object:extend()
Player.ACCEL = 1.5
Player.DRAG = 0.4
Player.GRACE_DURATION = 60
Player.FOCUS_DURATION = {30, 60, 120}
Player.STEP_FREQ = 8

Player.SPRITES = {
    idle = {{1}, 1},
    run = {{2,3,4,3}, 4},
    dead = {{5}, 1},
}


function Player:new(scene)
    self.scene = scene
end


function Player:init()
    -- spawn at the center of the arena
    self.pos = vcpy(self.scene.center)
    self.vel = vec()
    self.dir = vec(1, 0)

--    self.dash_timer = 0
--    self.dash_cooldown = 0

    self.shield = UPGRADES.shield.rank
    self.grace_timer = 0

    self.max_focus = self.FOCUS_DURATION[UPGRADES.focus.rank]
    self.focus = self.max_focus
    self.focus_cooldown = 0
    -- self.prev_pos = {}
    -- for i=0, 4 do
    --     add(self.prev_pos, vcpy(self.pos))
    -- end

    self.state = "active"
    self.anim_step = 0
    self.step_timer = self.STEP_FREQ
end


function Player:update(speed)

    if self.state == "active" then
        -- deli(self.prev_pos, 1)
        -- add(self.prev_pos, vcpy(self.pos))

        -- timers
        if self.grace_timer > 0 then
            self.grace_timer -= speed
        end

        -- focus
        self.scene.speed = 1
        if UPGRADES.focus.rank > 0 then
            if btn(5) then
                if self.focus > 0 then
                    self.focus -= 1
                    self.scene.speed = 0.3
                end
            else
                self.focus = approach(self.focus, self.max_focus, 0.5)
            end
        end

        -- check item catch
        for item in all(self.scene.items) do
            if vsmag(vsub(self.pos, item.pos)) <= 8^2 then
                self.scene:pick(item)
            end
        end

        -- cash in ?
        self.on_exit = false
        if self.scene:can_stash() or self.scene:can_exit() then
            if vsmag(vsub(self.pos, self.scene.center)) <= (self.scene.EXIT_RADIUS+4)^2 then
                self.on_exit = true
                if btnp(4) then
                    self.scene:cash_in()
                end
            end
        end

        -- direction
        local new_dir = vec()
        if btn(0) then
            new_dir.x -= 1
        end
        if btn(1) then
            new_dir.x += 1
        end
        if btn(2) then
            new_dir.y -= 1
        end
        if btn(3) then
            new_dir.y += 1
        end

        -- update velocity
        if vsmag(new_dir) > 0 then
            new_dir = vnorm(new_dir)
            self.dir = new_dir
            self.vel = vadd(self.vel, vmul(self.dir, speed*self.ACCEL))
            if self.step_timer > 0 then
                self.step_timer -= 1
            else
                sfx(8)
                self.step_timer = self.STEP_FREQ
            end
        end
        self.vel = vmul(self.vel, self.DRAG^speed)
        self.pos = vadd(self.pos, vmul(self.vel, speed))

        -- clamp pos
        self.pos.x = mid(0, self.pos.x, self.scene.arena_size.x)
        self.pos.y = mid(0, self.pos.y, self.scene.arena_size.y)
    end
end


function Player:draw(shadow)
    local flip = self.dir.x < 0
    if self.state != "won" then
        if shadow then
            rrectfill(self.pos.x-3, self.pos.y+3, 6, 4, 2, 1)
        else
            if self.grace_timer > 0 and t() % 0.1 > 0.05 then
                return
            end

            local anim_state
            if self.state == "dead" then
                anim_state = "dead"
            else
                if vsmag(self.vel) > 0 then
                    anim_state = "run"
                else
                    anim_state = "idle"
                end
            end
            local sprites, spd = unpack(self.SPRITES[anim_state])
            self.anim_step = (self.scene.speed+self.anim_step) % (#sprites*spd)
            local sprite_idx = 1+flr(self.anim_step * 1/spd)
            spr(sprites[sprite_idx], self.pos.x-4, self.pos.y-4, 1, 1, flip)

            -- rrectfill(self.pos.x-2, self.pos.y-4, 4, 6, 0, 12)
            -- pset(self.pos.x, self.pos.y, 8)

            if self.shield == 1 then
                spr(6, self.pos.x-4, self.pos.y-4, 1, 1, flip)
            elseif self.shield == 2 then
                spr(7, self.pos.x-4, self.pos.y-4, 1, 1, flip)
            end

            -- hint
            if self.on_exit then
                print("🅾️", self.pos.x-4, self.pos.y-9, 1)
                print("🅾️", self.pos.x-4, self.pos.y-10, 6)
            end
        end
    else
        -- disapear
        cam_x, cam_y = camera()
        clip(self.pos.x-4-cam_x, self.pos.y-4-cam_y, 8, 8)
        camera(cam_x, cam_y)
        spr(1, self.pos.x-4, self.pos.y-4+self.anim_step, 1, 1, flip)
        clip()
        if self.anim_step < 20 then
            local length = 4*(1-mid(0, self.anim_step, 20)/20)
            line(self.pos.x-length, self.pos.y+4, self.pos.x+length, self.pos.y+4, 0)
            self.anim_step += 1
        end
    end
end


function Player:kill(by)
    if self.state == "dead" or self.state == "won" then
        return
    end
    if self.grace_timer > 0 then
        return
    end
    self.scene:freeze(8)
    self.scene:shake(10)
    if self.shield > 0 then
        self.shield -= 1
        self.grace_timer = self.GRACE_DURATION
        for i=1, 30 do
            self.scene:add_particle(Particle(self.scene, self.pos, vec(symrnd(4), 3-rnd(10)), rnd({1, 9, 10, 12, 15}), rnd({0, 1}), 30))
        end
        sfx(12, -1, 4, 2)
        return
    end
    local splash_dir = vnorm(vsub(self.pos, by.pos))
    for i=1, self.scene.holding do
        part = PItem(self.scene, self.pos, vrot(vmul(splash_dir, 2+rnd(10)), symrnd(1/4)))
        self.scene:add_particle(part)
    end
    sfx(13)
    self.state = "dead"
end


function Player:win()
    sfx(14)
    self.state = "won"
    self.anim_step = 0
end


-- function Player:can_dash()
--     return UPGRADES.dash.rank > 0 and self.dash_cooldown <= 0
-- end


Phantom = Object:extend()


Phantom.RADIUS = 25
Phantom.HIDE_DURATION = 360
Phantom.WAIT_DURATION = 120
Phantom.LOAD_DURATION = 120
Phantom.KILL_DURATION = 5


function Phantom:new(scene)
    self.scene = scene
end


function Phantom:init(spawn)
    self.pos = vcpy(spawn)
    self.timer = self.WAIT_DURATION
    self.state = "hiding"
end


function Phantom:update(speed)
    if self.state == "waiting" then
        if self.timer > 0 then
            self.timer -= speed
        else
            self.timer = self.LOAD_DURATION
            self.state = "loading"
        end
    elseif self.state == "loading" then
        if self.timer > 0 then
            self.timer -= speed
        else
            self.timer = self.KILL_DURATION
            self.state = "kill"
        end
    elseif self.state == "kill" then
        if self.timer > 0 then
            self.timer -= speed
            if vsmag(vsub(self.scene.player.pos, self.pos)) < self.RADIUS^2 then
                self.scene.player:kill(self)
            end
        else
            self.pos = self.scene:chose_spawn_spot()
            self.timer = self.HIDE_DURATION*(1+rnd())
            self.state = "hiding"
        end
    elseif self.state == "hiding" then
        if self.timer > 0 then
            self.timer -= speed
        else
            self.timer = self.WAIT_DURATION
            self.state = "waiting"
        end
    end
end


function Phantom:draw(shadow)
    if shadow then
        if self.state != "hiding" then
            cam_x, cam_y = camera()
            clip(-cam_x, -cam_y, self.scene.arena_size.x, self.scene.arena_size.y)
            camera(cam_x, cam_y)
            if self.state == "loading" then
                if self.timer > 5 or t() % 0.1 > 0.05 then
                    fillp(32125.5)
                    local r = (self.RADIUS * (1-self.timer/self.LOAD_DURATION)^2)
                    circfill(self.pos.x, self.pos.y, r, 2)
                    fillp()
                end
                circ(self.pos.x, self.pos.y, self.RADIUS, 2)
            elseif self.state == "kill" then
                circfill(self.pos.x, self.pos.y, self.RADIUS, 0)
                local r = (self.RADIUS * (1-self.timer/self.KILL_DURATION)^2)
                if self.timer > 3 then
                    circfill(self.pos.x, self.pos.y, r, 14)
                else
                    circfill(self.pos.x, self.pos.y, r, 7)
                end
            end
            clip()
        end
    else
        if self.state == "waiting" then
            spr(23, self.pos.x-4, self.pos.y-4)
        elseif self.state == "loading" or self.state == "kill" then
            spr(24, self.pos.x-4, self.pos.y-4)
        end
        -- circfill(self.pos.x, self.pos.y, 1, 11)
    end
end


Bumper = Object:extend()


Bumper.SPEED = 0.4
Bumper.RADIUS = 3


function Bumper:new(scene)
    self.scene = scene
end


function Bumper:init(spawn)
    self.pos = vcpy(spawn)
    local angle = 1/8 + rnd(1/4) + rnd({0, 1, 2, 3})/2
    self.vel = vrot(vec(self.SPEED, 0), angle)
    self.timer = 60

    self.anim_step = 0

    -- fsm
    self.state = "waiting"
end


function Bumper:update(speed)
    if self.state == "waiting" then
        if self.timer > 0 then
            self.timer -= speed
        else
            self.state = "active"
        end
    elseif self.state == "active" then
        -- check kill
        if vsmag(vsub(self.pos, self.scene.player.pos)) <= self.RADIUS^2 then
            self.scene.player:kill(self)
        end

        -- move
        self.pos = vadd(self.pos, vmul(self.vel, speed))

        -- rebound on walls
        local bumped = false
        if self.pos.x > self.scene.arena_size.x - self.RADIUS or self.pos.x < self.RADIUS then
            self.vel.x *= -1
            bumped = true
        end
        if self.pos.y > self.scene.arena_size.y - self.RADIUS or self.pos.y < self.RADIUS then
            self.vel.y *= -1
            bumped = true
        end
        if bumped then
            sfx(12, -1, 0, 2)
        end
    end
end


function Bumper:draw(shadow)
    if shadow then
        rrectfill(self.pos.x-4, self.pos.y, 8, 6, 2, 1)
    else
        if self.state == "waiting" and t() % 0.1 < 0.05 then
            return
        else
            -- circfill(self.pos.x, self.pos.y, self.RADIUS, 8)
            -- pset(self.pos.x, self.pos.y, 12)
            spr(17+flr(self.anim_step/2), self.pos.x-4, self.pos.y-4)
            self.anim_step = (self.anim_step + self.scene.speed) % 4
        end
    end
end


LBumper = Bumper:extend()


LBumper.SPEED = 0.2
LBumper.RADIUS = 8


function LBumper:draw(shadow)
    if self.state == "waiting" and t() % 0.1 < 0.05 then
        return
    else
        if shadow then
            rrectfill(self.pos.x-8, self.pos.y-4, 16, 16, 6, 1)
        else
            if self.state == "waiting" and t() % 0.1 < 0.05 then
                return
            else
                -- circfill(self.pos.x, self.pos.y, self.RADIUS, 14)
                spr(19+2*flr(self.anim_step/2), self.pos.x-8, self.pos.y-8, 2, 2)
                self.anim_step = (self.anim_step + self.scene.speed) % 4
            end
        end
    end
end


Charger = Object:extend()


Charger.DRAG = 0.8
Charger.AIM_DURATION = 60
Charger.COOLDOWN = 180
Charger.SPEED = 4
Charger.RADIUS = 2


function Charger:new(scene)
    self.scene = scene
end


function Charger:init(spawn)
    self.pos = vcpy(spawn)
    self.vel = vec()
    self.aim = vec()
    self.timer = 60
    self.anim_step = 0

    -- fsm
    self.state = "waiting"
end


function Charger:update(speed)
    if self.state == "waiting" then
        if self.timer > 0 then
            self.timer -= speed
        else
            self.timer = self.AIM_DURATION
            self.state = "aiming"
        end
    else
        -- check kill
        if vsmag(vsub(self.pos, self.scene.player.pos)) <= self.RADIUS^2 then
            self.scene.player:kill(self)
        end
        if self.state == "aiming" then
            if self.timer > 0 then
                self.timer -= speed
                if self.timer > 30 then
                    self.aim = vnorm(vsub(self.scene.player.pos, self.pos))
                end
            else
                self.vel = vmul(self.aim, self.SPEED)
                self.state = "charging"
            end
        elseif self.state == "charging" then
            if self.bumped then
                self.timer = self.COOLDOWN*(1+rnd())
                self.state = "stopping"
                self.scene:shake(3)
                sfx(12, -1, 4, 2)
            end
        elseif self.state == "stopping" then
            if self.timer > 0 then
                self.timer -= speed
                -- self.vel = vmul(self.vel, self.DRAG)
                self.vel = vmul(self.vel, self.DRAG^speed)
            else
                self.timer = self.AIM_DURATION
                self.state = "aiming"
            end
        end
        -- move
        self.pos = vadd(self.pos, vmul(self.vel, speed))

        -- rebound on walls
        self.bumped = false
        if self.pos.x > self.scene.arena_size.x - self.RADIUS or self.pos.x < self.RADIUS then
            self.vel.x *= -1
            self.bumped = true
        end
        if self.pos.y > self.scene.arena_size.y - self.RADIUS or self.pos.y < self.RADIUS then
            self.vel.y *= -1
            self.bumped = true
        end

        -- clamp pos
        self.pos.x = mid(self.RADIUS, self.pos.x, self.scene.arena_size.x - self.RADIUS)
        self.pos.y = mid(self.RADIUS, self.pos.y, self.scene.arena_size.y - self.RADIUS)

    end
end


function Charger:draw(shadow)
    if shadow then
        if self.state == "waiting" or self.state == "stopping" then
            rrectfill(self.pos.x-2, self.pos.y, 4, 4, 2, 1)
        else
            rrectfill(self.pos.x-3, self.pos.y, 6, 6, 2, 1)
        end
        if self.state == "aiming" then
            cam_x, cam_y = camera()
            clip(-cam_x, -cam_y, self.scene.arena_size.x, self.scene.arena_size.y)
            camera(cam_x, cam_y)
            local line_end = vadd(self.pos, vmul(self.aim, 2*self.scene.arena_size.x))
            line(self.pos.x, self.pos.y, line_end.x, line_end.y, 8)
            clip()
        end
    else
        if self.state == "waiting" and t() % 0.1 < 0.05 then
            return
        else
            -- circfill(self.pos.x, self.pos.y, self.RADIUS, 2)
            -- pset(self.pos.x, self.pos.y, 12)

            if self.state == "waiting" or self.state == "stopping" then
                spr(32, self.pos.x-4, self.pos.y-4)
            else
                spr(33+flr(self.anim_step/2), self.pos.x-4, self.pos.y-4)
                self.anim_step = (self.anim_step + self.scene.speed) % 4
                if self.state == "aiming" then
                    rrectfill(self.pos.x-1, self.pos.y-1, 2, 2, 0, 8)
                end
            end
        end
    end
end


intro_scene = {}

intro_scene.TEXT = {
    "oh no! looks like barnaby \nborrowed money from some\nbad folks!",
    "         \"i've come to collect\n             what i'm owed...\"",
    "\"i don't have the money!\ncan i pay you later ?\"",
    "        \"...you have 10 days.\"",
    "",
}

intro_scene.IMAGES = {
    {0, {}},
    {2, {3, 28, 34, 16, 30, 39, 68, 32}},
    {2, {3, 28, 34, 16, 30, 39, 68, 32}},
    {0, {39, 28, 59, 16, 5, 35, 118, 32}},
    {0, {101, 28, 13, 16, 28, 35, 26, 32}},
}



function intro_scene:init()
    self.slide = 1
end


function intro_scene:update()
    if btnp(4) or btnp(5) then
        if self.slide < #self.TEXT then
            self.slide += 1
        else
            transitions.circle_out(vec(44, 53), 30)
            enter_scene(game_scene)
            transitions.circle_in(vec(64, 64), 30)
        end
    end
end

function intro_scene:draw()
    cls(0)
    palt(0, false)
    local color, params = unpack(self.IMAGES[self.slide])
    rectfill(4, 32, 124, 70, color)
    local text_offset = 45
    if #params > 0 then
        sspr(unpack(params))
        text_offset = 74
    else
    end
    print(self.TEXT[self.slide], 4, text_offset, 7)
    print("🅾️/❎ continue", 66, 122, (btnp(4) or btnp(5)) and 7 or 13)
end


title_scene = {}


function title_scene:init()
    music(0)
end


function title_scene:update()
    if btnp(4) or btnp(5) then
        transitions.circle_out(vec(64, 64), 30)
        enter_scene(intro_scene)
        transitions.circle_in(vec(64, 64), 30)
    end
end

function title_scene:draw()
    cls(0)
    for i, c in ipairs({2, 4, 8, 14, 7}) do
        cprint("duckollector", 4*cos(i*0.1+0.3*t()), 32+i*2, c, true)
    end

    print("by ghettobastler", 2, 114, 11)
    print("made in 48h for ld58", 2, 121, 11)
    local ver_x = 123-4*#tostr(VERSION)
    print("v"..VERSION, ver_x, 121, 11)
end


game_scene = {
    ARENA_OFFSET = vec(),
    EXIT_RADIUS = 10,
    SPAWN_FREQ = 2,
    END_WAIT_DURATION = 60,
}

game_scene.player = Player(game_scene)

game_scene.TUTORIAL = {
    "collect bits to earn money",
    "you can return to the center\nand press 🅾️ to cash them in",
    "or continue collecting, but\ndon't get hit, or you'll\nlose everything!",
    "good luck, little duck!"
}

function game_scene:init()
    palt(0, true)

    -- menu item
    menuitem(1, "restart run", function() reset_game() self.init(self) end)

    -- arena size
    local room_rank = UPGRADES.room.rank
    if room_rank == 0 then
        self.arena_size = vec(9*8, 9*8)
    elseif room_rank == 1 then
        self.arena_size = vec(11*8, 11*8)
    elseif room_rank == 2 then
        self.arena_size = vec(13*8, 13*8)
    elseif room_rank == 3 then
        self.arena_size = vec(15*8, 15*8)
    end

    self.center = vmul(self.arena_size, 0.5)

    self.player:init()

    -- generate items
    self.items = {}
    for i=1, UPGRADES.room.rank+1 do
        local new_item = Item(self)
        local spawn_pos = self:chose_spawn_spot()
        new_item:init(spawn_pos)
        add(self.items, new_item)
    end

    self.spawn_counter = self.SPAWN_FREQ
    self.enemies = {}

    -- particles
    self.particles = {}

    -- score
    self.holding = 0
    self.stashed = 0
    self.continues = UPGRADES.stash.rank

    -- time scale
    self.speed = 1

    -- camera
    self.cam_pos = vmul(vsub(vec(128, 128), self.arena_size), -0.5)
    self.freeze_timer = 0
    self.screen_shake = 0
    self.shake_pos = vec()

    -- ui
    self.overlay_y = 200 
    self.did_lose = false

    if DAYS_LEFT == 9 and not SAW_TUTORIAL then
        self.in_tutorial = true
        self.tutorial_index = 1
    end

    -- fsm
    self.state = "playing"
end


function game_scene:update()
    if self.in_tutorial then
        if btnp(4) or btnp(5) then
            if self.tutorial_index < #self.TUTORIAL then
                self.tutorial_index += 1
            else
                SAW_TUTORIAL = true
                self.in_tutorial = false
            end
        end
    else
        if self.state == "playing" then
        -- freeze
        if self.freeze_timer > 0 then
            self.freeze_timer -= 1
            return
        end

        self.player:update(self.speed)
        if self.player.state == "dead" then
            self.state = "lost"
        end

        elseif self.state == "lost" then
            self.holding = 0
            self.state = "wait_before_finish"
            self.did_lose = true
            self.timer = self.END_WAIT_DURATION

        elseif self.state == "wait_before_finish" then
            if self.timer > 0 then
                self.timer -= 1
            else
                self.state = "finished"
            end

        elseif self.state == "finished" then
            self.overlay_y = lerp(self.overlay_y, 47, 0.4)
            if btnp(4) or btnp(5) then
                MONEY += self.stashed
                transitions.circle_out(vec(64, 64), 30)
                enter_scene(shop_scene)
                transitions.circle_in(vec(64, 64), 30)
            end
        end
    end

    -- items
    for item in all(self.items) do
        item:update(self.speed)
    end

    for enemy in all(self.enemies) do
        enemy:update(self.speed)
    end

    -- particles
    for part in all(self.particles) do
        part:update(self.speed)
    end

    -- shake
    if self.screen_shake > 1 then
        self.screen_shake = lerp(self.screen_shake, 0, 0.1)
        self.shake_pos = vec(symrnd(self.screen_shake), symrnd(self.screen_shake))
    else
        self.screen_shake = 0
        self.shake_pos = vec()
    end
end


function game_scene:draw()
    cls(3)
    -- camera
    -- center the arena
    local cam_target = vmul(vsub(vec(128, 128), self.arena_size), -0.5)

    -- follow the player
    cam_target = vadd(cam_target, vmul(vsub(self.player.pos, self.center), 0.2))
    self.cam_pos = cam_target

    -- shake
    self.cam_pos = vadd(self.cam_pos, self.shake_pos)

    camera(self.cam_pos.x, self.cam_pos.y)

    -- arena
    rrect(0, 0, self.arena_size.x, self.arena_size.y, 4, 11)
    local circ_col = 11
    if self:can_stash() or self:can_exit() then
        if self.player.on_exit then
            circ_col = 7
        end
    end
    circ(self.center.x, self.center.y, self.EXIT_RADIUS, circ_col)
    for i=1, UPGRADES.stash.rank do
        local pos = vadd(self.center, vrot(vec(0, self.EXIT_RADIUS+4), i/UPGRADES.stash.rank))
        if i <= self.continues then
            pset(pos.x, pos.y, circ_col)
        else
            circfill(pos.x, pos.y, 2, circ_col)
        end
    end
    local txt_offset = 1-2*#tostr(self.holding)
    print(self.holding, self.center.x+txt_offset, self.center.y-2, circ_col)

    -- shadows
    -- enemies
    for enemy in all(self.enemies) do
        enemy:draw(true)
    end
    -- player
    self.player:draw(true)
    -- items
    for item in all(self.items) do
        item:draw(true)
    end

    -- particles
    for part in all(self.particles) do
        part:draw()
    end

    -- items
    for item in all(self.items) do
        item:draw()
    end

    -- player
    self.player:draw()

    -- enemies
    for enemy in all(self.enemies) do
        enemy:draw()
    end

    -- ui
    camera()
    if self.state == "finished" then
        -- show results overlay
        rrectfill(0, self.overlay_y-1, 128, 34, 0, 0)
        rrectfill(0, self.overlay_y, 128, 32, 0, 1)
        rrectfill(0, self.overlay_y, 128, 9, 0, 7)
        local msg2, msg1 = "today's pay: "..self.stashed
        if self.did_lose then
            msg1 = "you got hit!"
        else
            msg1 = "safe!"
        end
        cprint(msg1, 0, self.overlay_y+2, 1) 
        cprint(msg2, 0, self.overlay_y+17, 7) 
    else
        if self.in_tutorial then
            rectfill(0, 0, 128, 16, 0)
            cprint("how to play", 0, 2, 7)
            rectfill(0, 98, 128, 128, 0)
            print(self.TUTORIAL[self.tutorial_index], 4, 100, 7)
            print("🅾️/❎ continue", 66, 122, (btnp(4) or btnp(5)) and 7 or 13)
        else
            rectfill(0, 118, 128, 128, 0)
            local ui_txt = "day "..(10-DAYS_LEFT).." - funds: "..tostr(MONEY+self.stashed)
            cprint(ui_txt, 0, 120, 7)
        end
        if UPGRADES.focus.rank > 0 then
            line(0, 127, 127*self.player.focus/self.player.max_focus, 127, 7)
        end
    end
end


function game_scene:add_value(value)
    self.holding += value
end


function game_scene:cash_in()
    self.stashed += self.holding
    self.holding = 0
    if self.continues > 0 then
        self.continues -= 1
    else
        self.player:win()
        self.timer = self.END_WAIT_DURATION
        self.state = "wait_before_finish"
    end
end


function game_scene:can_stash()
    return self.continues > 0 and self.holding > 0
end


function game_scene:can_exit()
    return self.stashed + self.holding > 0
end


function game_scene:chose_spawn_spot()
    local new_pos
    while not new_pos or taxicab(vsub(new_pos, self.player.pos)) <= 20 do 
        new_pos = vec(10+rnd(self.arena_size.x-20), 10+rnd(self.arena_size.y-20))
    end
    return new_pos
end


function game_scene:pick(item)
    sfx(11, -1, 0, 2)
    -- add value to score
    self:add_value(item:get_value())

    if self.spawn_counter <= 0 then
        -- spawn a new enemy
        local new_enemy
        local dice = rnd()
        if UPGRADES.loot.rank == 0 then
            new_enemy = Bumper(self)
        elseif UPGRADES.loot.rank == 1 then
            if dice < 0.6 then
                new_enemy = Bumper(self)
            else
                new_enemy = LBumper(self)
            end
        elseif UPGRADES.loot.rank == 2 then
            if dice < 0.4 then
                new_enemy = Bumper(self)
            elseif dice < 0.8 then
                new_enemy = LBumper(self)
            else
                new_enemy = Charger(self)
            end
        else
            if dice < 0.2 then
                new_enemy = Bumper(self)
            elseif dice < 0.35 then
                new_enemy = LBumper(self)
            elseif dice < 0.8 then
                new_enemy = Charger(self)
            else
                new_enemy = Phantom(self)
            end
        end
        new_enemy:init(item.pos)
        -- if this is the first enemy, start playing the drone
        if #self.enemies == 0 then
            sfx(10, 0)
        end
        add(self.enemies, new_enemy)
        sfx(9)
        self.spawn_counter = self.SPAWN_FREQ
    else
        self.spawn_counter -= 1
    end

    -- move item
    item:init(self:chose_spawn_spot())
end


function game_scene:freeze(duration)
    self.freeze_timer = duration
end


function game_scene:add_particle(part)
    add(self.particles, part)
end


function game_scene:remove_particle(part)
    del(self.particles, part)
end


function game_scene:shake(intensity)
    self.screen_shake = intensity
end


shop_scene = {}


function shop_scene:init()
    self.selection = 1
end


function shop_scene:update()
    if btnp(2) then
        self.selection -= 1
        sfx(15, -1, 0, 1)
    elseif btnp(3) then
        self.selection += 1
        sfx(15, -1, 0, 1)
    end
    self.selection = mid(1, self.selection, #UPGRADES_LIST+1)

    if btnp(4) then
        if self.selection <= #UPGRADES_LIST then
            -- buy
            local selected = UPGRADES[UPGRADES_LIST[self.selection]]
            if self:can_buy(selected) then
                sfx(15, -1, 3, 3)
                selected.rank += 1
                MONEY -= selected.cost[selected.rank]
            end
        else
            -- continue
            sfx(15, -1, 3, 3)
            transitions.circle_out(vec(64, 64), 30)
            if DAYS_LEFT > 0 then
                DAYS_LEFT -= 1
                enter_scene(game_scene)
            else
                enter_scene(end_scene)
            end
            transitions.circle_in(vec(64, 64), 30)
        end
    end
end


function shop_scene:draw()
    cls(3)
    cprint("shop", 0, 10, 1, true)
    cprint("shop", 0, 8, 7, true)
    local day_txt = DAYS_LEFT.." days left"
    if DAYS_LEFT == 1 then
        day_txt = "last day"
    elseif DAYS_LEFT == 0 then
        day_txt = "end run"
    end
    cprint("funds: "..MONEY.." - "..day_txt, 0, 28, 7)

    -- menu
    -- description
    rectfill(0, 42, 128, 63, 0)
    if self.selection <= #UPGRADES_LIST then
        local selected = UPGRADES[UPGRADES_LIST[self.selection]]
        cprint(selected.desc, 0, 45, 7)
        if selected.rank < #selected.cost then
            cprint("cost: "..selected.cost[selected.rank+1], 0, 55, 11)
        else
            cprint("max", 0, 58, 1)
        end
    end

    local offset = 60
    -- selector
    rectfill(0, offset-1+8*self.selection, 128, offset+5+8*self.selection, 11)

    for idx, key in ipairs(UPGRADES_LIST) do
        local entry = UPGRADES[key]
        local col = 1
        if self:can_buy(entry) then
            col = 7
        end
        cprint(entry.label, 0, offset+idx*8, col)
    end

    cprint("done", 0, offset+(#UPGRADES_LIST+1)*8, 7)
end


function shop_scene:can_buy(upgrade)
    return upgrade.rank < #upgrade.cost and upgrade.cost[upgrade.rank+1] <= MONEY
end


end_scene = {}

function end_scene:init()
    palt(0, true)
    self.won = UPGRADES.debt.rank > 0
    if self.won then
        sfx(41)
    else
        sfx(40)
    end
end


function end_scene:update()
    if btnp(4) then
        reset_game()
        transitions.circle_out(vec(64, 64), 30)
        enter_scene(game_scene)
        transitions.circle_in(vec(64, 64), 30)
    end
end


function end_scene:draw()
    cls(1)
    if self.won then
        cprint("you are", 0, 8, 7, true)
        cprint("debt free!", 0, 20, 7, true)
        cprint("thank you for playing!", 0, 40, 7)
        rectfill(4, 50, 124, 90, 12)
        sspr(80, 0, 18, 12, 40, 67, 36, 24)
    else
        cprint("you're cooked", 0, 16, 7, true)
        rectfill(4, 42, 124, 90, 0)
        sspr(103, 1, 18, 24, 48, 43, 36, 48)
    end
    cprint("press 🅾️/❎ to restart", -3, 101, 13)
    cprint("press 🅾️/❎ to restart", -3, 100, 7)
end



VERSION = "0.4.2"

UPGRADES_LIST = {
    "room",
    "loot",
    "shield",
    "focus",
    "stash",
    "debt"
}

UPGRADES = {
    room = {
        label="workspace revamping", 
        desc="increase room size",
        cost={10, 20, 50},
        rank=0,
    },
    loot = {
        label="hazard pay", 
        desc="tougher enemies, more money",
        cost={20, 50, 150},
        rank=0,
    },
    shield = {
        label="ppe", 
        desc="survive one more hit",
        cost={500, 1000},
        rank=0,
    },
    focus = {
        label="coffee", 
        desc="press ❎ to slow down time",
        cost={100, 200, 500},
        rank=0,
    },
    stash = {
        label="overtime", 
        desc="continue after cashing in",
        cost={100, 200, 500},
        rank=0,
    },
    debt = {
        label="free duck", 
        desc="repay your debt",
        cost={10000},
        rank=0,
    },
}

function _init()
    -- disable keyboard retrigger
    poke(0x5f5c, 255)
     --activate inverted shapes
    poke(0x5f34, 0x2)
    -- custom palette
    poke(0x5f2e,1)
    pal({[0]=0,-15,2,-13,-8,-12,6,7,8,9,-9,-6,12,13,14,15},1)

    SAW_TUTORIAL = false
    reset_game()
    enter_scene(title_scene)
    -- enter_scene(intro_scene)
end

function reset_game()
    DAYS_LEFT = 9
    MONEY = 0
    for key, upgrade in pairs(UPGRADES) do
        upgrade.rank = 0
        -- if key == "debt" then
        --     upgrade.rank = 1
        -- end
    end
end

__gfx__
00000000000000000000000000000000000000000000000000000000099999900000000000000000007777777000000000000000000000000000000000000000
00000000007777000077770000777700007777000000000000000000099999900000000000000000071111111111000000000000000000000000000000000000
00000000077777700777777007777770077777700000000000111110099999990000000000000000771111111111000000000000000000060000000000000000
000000000771771007717710077177100771771000000000011cc770011cc7700000000000000000111111111111000000000000000000060000000000000000
000000000677999006779990067799900677999000077770001cccc0001cccc00000000000000000111111111111007000000000000000660000000000000000
00000000007766000077660000776600007766000777777700000000000000000000000000000000771111199911007000000000000000600000000000000000
00000000007777000077770000777700007777000777111100000000000000000000000000000000777111999999007777000000000000600000000000000000
00000000007007000000070000007000007000006776699900000000000000000000000000000000667799999999006777000000000000000060000000000000
00000000000e7000000000e000000000e0ee000000000ee777000000000000000000000000000000066666666660006777000000000060060060000000000000
0000000002022020e7702e7000077000000ee000000000eee7000000000000000007700000000000006666666600066777000000000060060060000000000000
00000000002222000e222270007e7022220ee70000e0002222700e0000000000000ee00000000000077666666660666660000000000060000060000000000000
000000007281182e028118000eee22222222ee7000002222222200000000000000e22e0000000000777777777666666660000000000060000060000000000000
00000000e288882700888820eee22222222227700002222222222000000770000e2812e000000000777777777766666660000000000000000000000000000000
0000000000222200072222e0e002222222222000007222222222200e000ee0000e2182e000000000000000000000000000000000000000000000000000000000
000000000202202007e2077e002222222222220077222222222222ee01e22e101e2812e100000000000000000000000000000000000000000000000000000000
000000000007e0000e00000000281182281182007e281182281182ee011111101111111100000000000000000000000000000000000001555550000000000000
00000000000e00000000e000e02888822888820eee288882288882e7000000000000000000000000000000000000000000000000007015555555500000000000
00077000000e70000e7000e00022222112222200ee22222112222277000000000000000000000000000000000000000000000000077155115555550000000000
00e22e000002200000e22e70000222122122200ee002221221222700000000000000000000000000000000000000000000000000007715151555550000000000
07211270072112eee02112000772222222222eee0002222222222000000000000000000000000000000000000000000000000000057755155155555000000000
07211270ee2112700021120e07ee22222222eee00000222222220000000000000000000000000000000000000000000000000000055555155151555000000000
00e22e000002200007e22e00007ee0222207e70000e0002222000e00000000000000000000000000000000000000000000000000055555155551555000000000
000770000007e0000e0007e0000ee00000077000000007eeee000000000000000000000000000000000000000000000000000000001111155551111000000000
000000000000e000000e000000000e0e0000000000000077eee00000000000000000000000000000000000000000000000000000777777777777777700000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000066666666666666000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
22222222222222222222222122222122222222211111111111111111111111111111111111111111111111111111111111110000000000000000000000000000
22222222222222222222221122222112222222211111111111111111111111111111111111111111111111111111111111110000000000000000000000000000
22222222222222222222221111111111222222210111111111111111111111111111111111111111111111111111111101110000000000000000000000000000
22222222222222222222211111111111122222211001111111111111111111111111111111111111111111111111110011110000000000000000000000000000
22222222222222222222211111111111122222211180011111111111111111111111111111111111111111111111108811110000777777700000000000000000
22222222222222222222218811118811112222211188800011111111111111111111111111111111111111111110088811110007771777170000000000000000
22222222222222222222211881188111112222211188888800011111111111111110111111111111111111110008888811110077717777717000000000000000
22222777777722222222211111111111112222211118888882200011111111111110111101111111111100002888888111110077177777771000000000000000
22227777777772222222212111112122112222211111888882222200001111111110111101111111000022222888881111110077771777717000000000000000
222777777c7772222222222121212221112222211111188888222228880000111101111101110000888222222888811111110077777999997000000000000000
222777c7777777222222222222222211112222211111188888222228888888000011111110008888888222228888811111110077779999999900000000000000
222777c7c77777222222222121212111112222211111111888822288888811000111111111100088888822228881111111110066779999999900000000000000
22277777777777992222212111112111111222211111111111888888111100100111111111110100118888881111111111110006666666666000000000000000
22267777777777922222111111111111111122211111111111111111100011011111111111110111001111111111111111110000666666660000000000000000
22226777777777222221111111111111111112211111111111111100011100111111111111111011110011111111111111110007766666660000000000000000
22222777666662222221111111111111111112211111111111000011111101111111111111111011111101111111111111110077777777770000000000000000
__label__
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjj9njjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjj99jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjhhjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjje7jjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqqqqqqjjjjjjj2j22j2jjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqjjjjjjjqqjjjjjj2222jjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjqjjj728hh82ejjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjqjje2888827jjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjqjjh2222hjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjqh2h22h2hjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjqhhh7ehhhjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjj7777jjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjqhhhhhhjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjj777777jjjjjjjjjjjjjjqjjjjjjjjqqqjjjjjjjjqjhhhhjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjj77h77hjjjjjjjjjjjjjjqjjjjjjjjjjqjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjj677999jjjjjjjjjjjjjjqjjjjjjjjjqqjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjj7766jjjjjjjjjjjjjjjqjjjjjjjjjjqjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjj7777jjjjjjjjjjjjjjjqjjjjjjjjqqqjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjj7hh7jjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjhhhhhhjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjhhhhhhjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjhhhhjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqjjjjjjjqqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqqqqqqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000770077707070000077000000000000007770707077007700077000000000777000000000000000000000000000000000
00000000000000000000000000000000707070707070000007000000000000007000707070707070700007000000707000000000000000000000000000000000
00000000000000000000000000000000707077707770000007000000777000007700707070707070777000000000707000000000000000000000000000000000
00000000000000000000000000000000707070700070000007000000000000007000707070707070007007000000707000000000000000000000000000000000
00000000000000000000000000000000777070707770000077700000000000007000077070707770770000000000777000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000

__map__
4041414141414141414141414200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151514351515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5051515151515151515151515200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
6061616161616161616161616200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
__sfx__
010100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010e00000c053000000000000000286250000000000000000c053000000000000000286250000000000000000c053000000000000000286250000000000000000c05300000000000000028625000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010500001d615000000c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010800000215010251023310241500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010a01030005001131001210000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
01080000185501d555000000000024045000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010b0000306153c215000000000024645246150000000000180001800018000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0107000024645341311c0211b0211a011190111801518000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010e0000180451c0351f02524045280352b0253003500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010a00002405500000000000000024055290550000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010e00000c0520c0420c0320c0221005210042100321002213052130421303213022100521004210032100220c0520c0420c0320c022100521004210032100221305213042130321302216052160421603216022
010e00002455024550245402454024532245322452224512225502155100500225502254022515215502152524550245502454024540245322453224522245122255021550005002255022540225152155021525
010e000015052150421503215022110521104211032110220c0520c0420c0320c0221505215042150321502213052130421303213022100521004210032100220c0520c0420c0320c02213052130421303213022
010e000027550275502754027540275322753227522275102955029550005002d5502d5402952029550005002b5502b5502b5402b5402b5322b5322b5222b5102b5502b550005002855028540285302855000000
010e0000180530000018111000002862500000181110000000000000001805300000286251805300000000001805300000181110000028625000000c111000000000000000180530000028625180530000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
001000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
610a00002815228142281322812227152271422713227125261522614226132261222515225142251222513524152241522414224142241322413224122241122411224112241122411500000000000000000000
010a000000000181401813018120181101c1401c1301c1201c1151f1401f1301f1201f11524140241302412024115261402613026120281402813028120241502414024130241222411224112241122411500100
__music__
01 20612444
00 22632444
00 20212444
00 22232444
00 20212444
02 22232444


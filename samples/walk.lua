-- Walk by tiles instead of counting frames.
-- Start with the player standing on a map (restart = false: no soft restart).
--
-- walk(key, tiles [, settle]) holds `key` until the player's cell has changed `tiles` times,
-- then releases it. The tile that was just started finishes by itself after the key is
-- released, so walk() waits `settle` frames (default 20) before it returns.
-- Only keys are sent to the game: this is still plain input, the script just reads
-- movie.pos() to decide how long to hold.

MOVIE_CONFIG = { fps = 60, fast = true, restart = false }

local function wait(frames)
    for i = 1, frames do movie.frame_advance() end
end

-- current cell (x, y), or nil if there is no player
local function cell()
    local x, y = string.match(movie.pos(), "^(-?%d+),(-?%d+)$")
    if x == nil then return nil end
    return tonumber(x), tonumber(y)
end

-- returns: how many tiles the player actually moved, how many frames the key was held
local function walk(k, tiles, settle, maxFrames)
    tiles = tiles or 1
    maxFrames = maxFrames or (60 * tiles)
    local px, py = cell()
    local moved, n = 0, 0
    key.hold(k)
    while moved < tiles and n < maxFrames do
        movie.frame_advance()
        n = n + 1
        local qx, qy = cell()
        if qx ~= px or qy ~= py then
            moved = moved + 1
            px, py = qx, qy
        end
    end
    key.release(k)
    wait(settle or 20)
    if moved < tiles then
        movie.log("walk " .. k .. ": only moved " .. moved .. "/" .. tiles .. " tiles (blocked?)")
    end
    return moved, n
end

-- S = down (y - 1), W = up (y + 1), D = right (x + 1), A = left (x - 1)
local x0, y0 = cell()
movie.log("start cell: " .. tostring(x0) .. "," .. tostring(y0))

walk("S", 2)            -- two tiles down
walk("D", 3)            -- three tiles right
walk("S", 1, 0)         -- settle = 0: do not wait, the next action follows immediately

movie.dump("end")       -- world should sit on a tile centre (x.5, y.5)

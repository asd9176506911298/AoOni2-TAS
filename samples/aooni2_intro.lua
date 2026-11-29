-- Aooni 2: title screen -> new game -> opening dialogue until map 30101002.
-- Start from any state; MOVIE_CONFIG.restart = true soft-restarts the game first.

MOVIE_CONFIG = { fps = 60, fast = true, restart = true }

local function wait(frames)
    for i = 1, frames do movie.frame_advance() end
end

local function press(k, frames)
    key.hold(k)
    wait(frames)
    key.release(k)
    wait(2)
end

-- Process one dialogue burst: wait up to `timeout` frames for a message window,
-- then press Enter every `interval` frames while it stays open.
-- Returns true if any dialogue was handled.
local function processChat(interval, timeout)
    interval = interval or 150
    timeout  = timeout or 60
    local opened = false
    for i = 1, timeout do
        if movie.chat_open() then opened = true; break end
        movie.frame_advance()
    end
    if not opened then return false end
    while movie.chat_open() do
        press("Enter", 1)
        wait(interval)
    end
    return true
end

-- Keep going until no new dialogue appears within `timeout` frames
local function processChatAll(interval, timeout)
    while processChat(interval, timeout) do end
end

-- Advance dialogue until the given map is loaded, then wait for it to be ready
local function chatUntilMap(id, interval, limit)
    interval = interval or 150
    limit = limit or 6000
    local waited = 0
    while movie.map() ~= id and waited < limit do
        if movie.chat_open() then
            press("Enter", 1)
            wait(interval)
            waited = waited + interval + 3
        else
            movie.frame_advance()
            waited = waited + 1
        end
    end
    if movie.map() ~= id then
        movie.log("chatUntilMap: gave up waiting for " .. id)
        return false
    end
    movie.wait_map(id)    -- also waits for the map transition to finish
    return true
end

movie.wait_scene("BootLogoScene")
movie.wait_scene("TitleScene")
wait(100)

press("Enter", 1)
movie.wait_scene("TitleMenuScene")
wait(60)

press("Enter", 1);  wait(60)
press("Tab", 1);  wait(60)
press("Enter", 1);  wait(60)
press("Enter", 1);  wait(60)
press("Enter", 1);  wait(60)
press("Enter", 1);  wait(30)

movie.wait_scene("MainGameScene")
movie.wait_map("30101001")          -- the map you actually start on (from your log)
wait(60)

chatUntilMap("30101002")            -- press through the opening dialogue until map 30101002
movie.log("reached 30101002")

processChatAll(150, 900)
movie.log("chat done")
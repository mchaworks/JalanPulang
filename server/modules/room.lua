-- Room authoritative: identitas, convoy, token suara, dan saringan pesan di server.
-- op: 1 posisi, 2 suara relay, 3 radio/waktu, 4 daftar pemain, 5 token suara, 6 perintah, 7 dikeluarkan
local nk = require("nakama")
local M = {}
local MAX_PLAYERS, TICK, MAX_SPEED = 8, 20, 80

local function lk_config(context)
  local e = context.env or {}
  if e.LIVEKIT_URL and e.LIVEKIT_KEY and e.LIVEKIT_SECRET then return e end
end

local function lk_token(env, identity, grant)
  local now = math.floor(nk.time() / 1000)
  return nk.jwt_generate("HS256", env.LIVEKIT_SECRET,
    { iss = env.LIVEKIT_KEY, sub = identity, nbf = now - 10, exp = now + 3600, video = grant })
end

local function clean_name(n)
  n = type(n) == "string" and string.gsub(n, "%c", "") or ""
  if #n > 64 then n = "" end
  return n ~= "" and n or "Rider"
end

-- kirim daftar pemain; mode livekit hanya kalau SEMUA pemain mendukungnya
local function sync(context, dispatcher, state)
  local env = lk_config(context)
  local mode = env and "livekit" or "relay"
  local list = {}
  for _, sid in ipairs(state.order) do
    local p = state.players[sid]
    if not p.lk then mode = "relay" end
    list[#list + 1] = { sid = sid, name = p.name }
  end
  state.mode = mode
  if #list == 0 then return end
  dispatcher.broadcast_message(4, nk.json_encode(
    { players = list, host = state.order[1], leader = state.leader or "", voice = mode }))
  for _, sid in ipairs(state.order) do
    local p = state.players[sid]
    if mode ~= "livekit" then
      p.token = false
    elseif not p.token then
      p.token = true
      local jwt = lk_token(env, sid, { roomJoin = true, room = context.match_id, canPublish = true, canSubscribe = true })
      dispatcher.broadcast_message(5, nk.json_encode({ url = env.LIVEKIT_URL, token = jwt }), { p.presence })
    end
  end
end

local function lk_remove(context, sid)
  local env = lk_config(context)
  if not (env and env.LIVEKIT_API) then return end
  local jwt = lk_token(env, "server", { roomAdmin = true, room = context.match_id })
  local ok, err = pcall(nk.http_request, env.LIVEKIT_API .. "/twirp/livekit.RoomService/RemoveParticipant", "post",
    { ["Authorization"] = "Bearer " .. jwt, ["Content-Type"] = "application/json" },
    nk.json_encode({ room = context.match_id, identity = sid }), 2000)
  if not ok then nk.logger_warn("livekit remove: " .. tostring(err)) end
end

function M.match_init(context, params)
  local state = { code = params.code, players = {}, order = {}, banned = {}, empty = 0, mode = "relay" }
  return state, TICK, params.code
end

function M.match_join_attempt(context, dispatcher, tick, state, presence, metadata)
  if state.banned[presence.user_id] then return state, false, "dikeluarkan dari room" end
  if #state.order >= MAX_PLAYERS then return state, false, "penuh" end
  metadata = metadata or {}
  state.pending = state.pending or {}
  state.pending[presence.session_id] = { name = clean_name(metadata.name), lk = metadata.lk == "1" }
  return state, true
end

function M.match_join(context, dispatcher, tick, state, presences)
  for _, p in ipairs(presences) do
    local info = state.pending and state.pending[p.session_id] or { name = "Rider", lk = false }
    if state.pending then state.pending[p.session_id] = nil end
    state.players[p.session_id] = { name = info.name, lk = info.lk, presence = p, count = 0, window = tick }
    state.order[#state.order + 1] = p.session_id
  end
  sync(context, dispatcher, state)
  return state
end

function M.match_leave(context, dispatcher, tick, state, presences)
  for _, p in ipairs(presences) do
    if state.players[p.session_id] then
      state.players[p.session_id] = nil
      for i, sid in ipairs(state.order) do
        if sid == p.session_id then table.remove(state.order, i) break end
      end
      if state.leader == p.session_id then state.leader = nil end
    end
  end
  sync(context, dispatcher, state)
  return state
end

local function valid_move(player, data, tick)
  local ok, s = pcall(nk.json_decode, data)
  if not ok or type(s) ~= "table" or #s ~= 11 then return false end
  for i = 1, 11 do
    if type(s[i]) ~= "number" or math.abs(s[i]) > 2000 then return false end
  end
  if player.x then
    local dt = (tick - player.t) / TICK
    local dx, dz = s[1] - player.x, s[3] - player.z
    -- 20 m toleransi untuk "Panggil motor" dan lag
    if math.sqrt(dx * dx + dz * dz) > MAX_SPEED * dt + 20 then return false end
  end
  player.x, player.z, player.t = s[1], s[3], tick
  return true
end

local function command(context, dispatcher, state, sid, data)
  local ok, c = pcall(nk.json_decode, data)
  if not ok or type(c) ~= "table" then return end
  local host = state.order[1]
  if c.k == "lead" then
    if c.v == 1 and (not state.leader or sid == host) then state.leader = sid
    elseif c.v == 0 and (sid == state.leader or sid == host) then state.leader = nil
    else return end
  elseif c.k == "kick" then
    local target = state.players[c.sid]
    if sid ~= host or c.sid == sid or not target then return end
    state.banned[target.presence.user_id] = true
    dispatcher.broadcast_message(7, "{}", { target.presence })
    lk_remove(context, c.sid)
    dispatcher.match_kick({ target.presence })
    return
  else return end
  sync(context, dispatcher, state)
end

function M.match_loop(context, dispatcher, tick, state, messages)
  for _, m in ipairs(messages) do
    local sid = m.sender.session_id
    local p = state.players[sid]
    if p then
      if tick - p.window >= TICK then p.window, p.count = tick, 0 end
      p.count = p.count + 1
      if p.count <= 40 and #m.data <= 2000 then
        local relay = false
        if m.op_code == 1 then relay = valid_move(p, m.data, tick)
        elseif m.op_code == 2 then relay = state.mode == "relay"
        elseif m.op_code == 3 then relay = true
        elseif m.op_code == 6 then command(context, dispatcher, state, sid, m.data) end
        if relay then dispatcher.broadcast_message(m.op_code, m.data, nil, m.sender) end
      end
    end
  end
  state.empty = #state.order == 0 and state.empty + 1 or 0
  if state.empty > TICK * 60 then return nil end
  return state
end

function M.match_terminate(context, dispatcher, tick, state, grace_seconds) return state end
function M.match_signal(context, dispatcher, tick, state, data) return state, data end

return M

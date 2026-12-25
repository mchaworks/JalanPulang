local nk = require("nakama")

local function join_room(context, payload)
  local ok, req = pcall(nk.json_decode, payload)
  local code = ok and type(req) == "table" and req.code
  if type(code) ~= "string" or #code ~= 6 or not string.match(code, "^[A-Z0-9]+$") then
    return nk.json_encode({ error = "kode salah" })
  end
  local found = nk.match_list(1, true, code)
  if found[1] then return nk.json_encode({ match_id = found[1].match_id }) end
  if req.create ~= true then return nk.json_encode({ error = "tidak ada" }) end
  return nk.json_encode({ match_id = nk.match_create("room", { code = code }) })
end

nk.register_rpc(join_room, "join_room")

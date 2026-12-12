-- Test (0.69.1): Kanalliste ohne "@"/"*" vor den Namen, und die Systemzeile "kein Spieler mit dem Namen ... online"
-- wird fuer alle unsichtbaren Fluester-Sendungen ausgeblendet (texlua tests/notfound_test.lua)
local fails, n = 0, 0
local function eq(a, b, m) n = n + 1; if a ~= b then fails = fails + 1; print("FEHLER " .. m, tostring(a), tostring(b)) end end

local clock = 100
_G.GetTime = function() return clock end
_G.issecretvalue = nil
_G.CreateFrame = function()
    local f = {}
    return setmetatable(f, { __index = function() return function() return f end end })
end
_G.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."

-- Nachgebautes hooksecurefunc (Tabelle oder global)
_G.hooksecurefunc = function(a, b, c)
    local t, k, fn = _G, a, b
    if type(a) == "table" then t, k, fn = a, b, c end
    local orig = t[k]
    t[k] = function(...) local r = { orig(...) } fn(...) return (table.unpack or unpack)(r) end
end
local sent = {}
_G.C_ChatInfo = { SendAddonMessage = function(p, text, dist, to) sent[#sent + 1] = to return 0 end }
local filter
_G.ChatFrame_AddMessageEventFilter = function(ev, fn) if ev == "CHAT_MSG_SYSTEM" then filter = fn end end

local fired = {}
local FW = { db = {}, settings = {}, Print = function() end }
function FW:RegisterEvent() end
function FW:On() end
function FW:Fire(ev, a) fired[#fired + 1] = ev .. ":" .. tostring(a) end
assert(loadfile("Core/Channels.lua"))("Freewood-Core", FW)
assert(loadfile("Core/Whisper.lua"))("Freewood-Core", FW)
local Ch, W = FW.Channels, FW.Whisper

-- 1) Kanalliste
local names = Ch.ParseNames("Shraal Smackhammer, @Jinxer Darktide, *Pinky Freewood, |cffffffff@Dr Freewood|r")
eq(#names, 4, "vier Namen")
eq(names[1], "Shraal Smackhammer", "normaler Name")
eq(names[2], "Jinxer Darktide", "Moderator ohne @")
eq(names[3], "Pinky Freewood", "Besitzer ohne *")
eq(names[4], "Dr Freewood", "Farbe und @ entfernt")

-- 2) Name aus der Systemzeile
eq(W.NotFoundName("No player named '@Jinxer Darktide' is currently playing."), "@Jinxer Darktide", "Name gelesen (Vorlage)")
eq(W.NotFoundName("Momentan ist kein Spieler mit dem Namen 'Banka Nahl' online."), "Banka Nahl", "deutsch (Ersatzmuster)")
eq(W.NotFoundName("Ihr erhaltet Beute: [Leichtes Leder]"), nil, "andere Meldung")

-- 3) Filter: "@"-Namen immer weg
eq(filter(nil, "CHAT_MSG_SYSTEM", "No player named '@Jinxer Darktide' is currently playing."), true, "@-Name ausgeblendet")

-- 4) Sendung eines anderen Moduls (Codex) ueber C_ChatInfo: wird gemerkt, Zeile ausgeblendet, offline gemeldet
_G.C_ChatInfo.SendAddonMessage("FWCX1", "H|1", "WHISPER", "Banka Nahl")
eq(#sent, 1, "Originalaufruf ausgefuehrt")
clock = clock + 3
eq(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Banka Nahl' is currently playing."), true, "Codex-Empfaenger ausgeblendet")
eq(fired[#fired], "WHISPER_OFFLINE:banka nahl", "als offline gemeldet")

-- 5) Zu alt oder nie angeschrieben: bleibt sichtbar
clock = clock + 20
eq(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Banka Nahl' is currently playing."), false, "nach 10 s wieder sichtbar")
eq(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Fremder Name' is currently playing."), false, "eigenes /w an Offline bleibt sichtbar")

-- 6) Gilde/Gruppe werden nicht gemerkt
_G.C_ChatInfo.SendAddonMessage("FWG1", "x", "GUILD")
eq(W.recent["nil"], nil, "Gilde ohne Empfaenger")

-- 7) Eigene Sendung ueber W.Send
W.Send("Pinky Freewood", "hallo", "T")
eq(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Pinky Freewood' is currently playing."), true, "W.Send gemerkt")

if fails > 0 then error(fails .. " von " .. n .. " Pruefungen fehlgeschlagen") end
print("notfound_test: " .. n .. " Pruefungen, 0 Fehler")

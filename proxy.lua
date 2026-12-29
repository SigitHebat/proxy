-- =====================================================
-- FAQQ / GITSY PROXY (XYRA UI + GREEN THEME)
-- Loader Auth (keys.txt + GrowID) + Smart Tax + Overlay
-- =====================================================

local KEYS_URL = "https://raw.githubusercontent.com/SigitHebat/proxy/main/keys.txt"
local DISCORD = "`2https://discord.gg/288duph7S"
local PROMO_TEXT = "`2FaqqProxy `0: https://discord.gg/288duph7S"
local PROMO_INTERVAL_MENIT = 5 -- ubah ke 5 atau 10 (menit)

local login = false

local ID_WL = 242
local ID_DL = 1796
local ID_BGL = 7188
local ID_GEMS = 112

local FAST_DROP = false
local STAX = 5 -- Default Tax %
local BET_WL = 500
local EARNED_WL = 0
local MODFLY_ON = false
local NMOVE = 1

local POS1 = { x = 58, y = 24 }
local POS2 = { x = 64, y = 24 }
local WIN1_POS, WIN2_POS, B2_POS = nil, nil, nil

local SAVED_PRIZE_BGL, SAVED_PRIZE_DL, SAVED_PRIZE_WL = 0, 0, 0
local SAVED_TAX_WL = 0

local WORLD_LAMA = nil
local LOG_KAMERA = {}
local SCRIPT_TIME = (os and os.date and os.date("%H:%M")) or "00:00"

local CG_CEK = 0
local CG_SET = 25
local CG_TOTAL = 0

local AUTO_ME = false
local SHOW_GEMS = false
local SHOW_COLLECT = true
local GEMS_LAMA = nil
local LAST_GEM_AT = 0
local LAST_GEM_AMT = 0

local SYSTEM_LOG = "`2[ `aFAQQ PROXY `2]`w "

-- =====================================================
-- AUTH / LOADER (keys.txt + GrowID)
-- =====================================================
local function namaSaya()
    local ok, p = pcall(getLocal)
    if not ok or not p then
        ok, p = pcall(GetLocal)
    end
    if not ok or not p or not p.name then return "" end
    local nama = tostring(p.name):gsub("`.", ""):gsub("^Dr%.", "")
    return (nama:match("%w+") or ""):lower()
end

local function waktuDetik()
    if type(getTime) == "function" then
        local ok, t = pcall(getTime)
        if ok and t then return tostring(t) end
    end
    return tostring((os and os.time and os.time()) or 0)
end

local function keyValid(key)
    if type(fetch) ~= "function" then return false end
    local ok, res = pcall(fetch, KEYS_URL .. "?t=" .. waktuDetik())
    if not ok then return false end
    if type(res) == "table" then res = res.content or res.body end
    if type(res) ~= "string" or type(key) ~= "string" or key == "" then return false end
    for baris in res:gmatch("[^\r\n]+") do
        -- format: KEY:growid:discordid
        local k, growid = baris:match("^([^:]+):([^:]*)")
        if k == key and growid ~= "" and growid:lower() == namaSaya() then
            return true
        end
    end
    return false
end

-- =====================================================
-- CORE UI & PACKET HELPERS
-- =====================================================
local function logCons(msg)
    if type(LogToConsole) == "function" then
        pcall(LogToConsole, SYSTEM_LOG .. tostring(msg))
    end
end

local function overlay(msg)
    local pkt = { v1 = "OnTextOverlay", v2 = tostring(msg) }
    if type(sendVariant) == "function" then
        pcall(sendVariant, pkt)
    elseif type(SendVariant) == "function" then
        pcall(SendVariant, pkt)
    elseif growtopia and type(growtopia.sendVariant) == "function" then
        pcall(growtopia.sendVariant, pkt)
    end
end

local function balon(msg)
    local ok, p = pcall(getLocal)
    if not ok or not p then ok, p = pcall(GetLocal) end
    if ok and p and p.netID then
        local pkt = { v1 = "OnTalkBubble", v2 = p.netID, v3 = tostring(msg) }
        if type(sendVariant) == "function" then pcall(sendVariant, pkt)
        elseif type(SendVariant) == "function" then pcall(SendVariant, pkt) end
    end
end

local function dialog(body)
    if growtopia and type(growtopia.sendDialog) == "function" then
        pcall(growtopia.sendDialog, body)
        return
    end
    local pkt = { v1 = "OnDialogRequest", v2 = body }
    if type(sendVariant) == "function" then pcall(sendVariant, pkt)
    elseif type(SendVariant) == "function" then pcall(SendVariant, pkt) end
end

local function namaWorld()
    if type(GetWorldName) == "function" then
        local ok, w = pcall(GetWorldName)
        if ok and w then return tostring(w) end
    end
    return "EXIT"
end

local function simpanWorld()
    local w = namaWorld()
    if w ~= "" and w ~= "EXIT" then WORLD_LAMA = w end
end

local function invCount(id)
    id = tonumber(id) or 0
    if growtopia and type(growtopia.checkInventoryCount) == "function" then
        local ok, c = pcall(growtopia.checkInventoryCount, id)
        if ok and tonumber(c) then return tonumber(c) end
    end
    if type(GetInventory) == "function" then
        local ok, inv = pcall(GetInventory)
        if ok and type(inv) == "table" then
            for _, item in pairs(inv) do
                if tonumber(item.id) == id then
                    return tonumber(item.amount or item.count) or 0
                end
            end
        end
    end
    return 0
end

local function namaItem(id)
    if growtopia and type(growtopia.getItemName) == "function" then
        local ok, n = pcall(growtopia.getItemName, tonumber(id))
        if ok and n then return tostring(n) end
    end
    return "Item " .. tostring(id)
end

local function posisiTile()
    local ok, p = pcall(getLocal)
    if not ok or not p then ok, p = pcall(GetLocal) end
    if not ok or not p then return nil end
    local pos = p.pos or p
    local x = pos.x or p.posX
    local y = pos.y or p.posY
    if not x or not y then return nil end
    if x > 200 then x = math.floor((x + 10) / 32) else x = math.floor(x) end
    if y > 200 then y = math.floor((y + 15) / 32) else y = math.floor(y) end
    return { x = x, y = y }
end

local function formatSmart(wlVal)
    wlVal = math.max(0, math.floor(tonumber(wlVal) or 0))
    local bgl = wlVal // 10000
    local rem = wlVal % 10000
    local dl = rem // 100
    local wl = rem % 100
    local parts = {}
    if bgl > 0 then parts[#parts + 1] = bgl .. " BGL" end
    if dl > 0 then parts[#parts + 1] = dl .. " DL" end
    if wl > 0 then parts[#parts + 1] = wl .. " WL" end
    return #parts > 0 and table.concat(parts, " ") or "0 WL"
end

local function breakLocks(wlVal)
    wlVal = math.max(0, math.floor(tonumber(wlVal) or 0))
    local bgl = wlVal // 10000
    local rem = wlVal % 10000
    local dl = rem // 100
    local wl = rem % 100
    return bgl, dl, wl
end

local function rdrop(id, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    if growtopia and type(growtopia.confirmDropItem) == "function" then
        pcall(growtopia.confirmDropItem, id, amount)
        return
    end
    if type(sendPacket) == "function" then
        pcall(sendPacket, 2, "action|drop\n|itemID|" .. id)
        if type(sleep) == "function" then pcall(sleep, 150) end
        pcall(sendPacket, 2, "action|dialog_return\ndialog_name|drop_item\nitemID|" .. id .. "|\ncount|" .. amount)
    end
end

local function dropDaftar(daftar)
    for _, d in ipairs(daftar) do
        if d[2] > 0 and invCount(d[1]) < d[2] then
            logCons("`4" .. namaItem(d[1]) .. " tidak cukup.")
            overlay("`4" .. namaItem(d[1]) .. " tidak cukup``")
            return false
        end
    end
    if type(runThread) == "function" then
        runThread(function()
            for _, d in ipairs(daftar) do
                if d[2] > 0 then
                    rdrop(d[1], d[2])
                    if type(sleep) == "function" then pcall(sleep, 700) end
                end
            end
        end)
    else
        for _, d in ipairs(daftar) do
            if d[2] > 0 then rdrop(d[1], d[2]) end
        end
    end
    return true
end

local function wearItem(id)
    local pkt = { type = 10, value = id }
    if type(sendPacketRaw) == "function" then pcall(sendPacketRaw, false, pkt)
    elseif type(SendPacketRaw) == "function" then pcall(SendPacketRaw, false, pkt) end
end

local function pathTile(x, y)
    if not x or not y then return end
    if type(findPath) == "function" then
        pcall(findPath, x, y)
    elseif type(FindPath) == "function" then
        pcall(FindPath, x, y)
    elseif type(sendPacketRaw) == "function" then
        pcall(sendPacketRaw, false, { state = 32, x = x * 32, y = y * 32 })
    end
end

local function objekWorld()
    if type(getObjectList) == "function" then
        local ok, objs = pcall(getObjectList)
        if ok and type(objs) == "table" then return objs end
    end
    if type(GetObjectList) == "function" then
        local ok, objs = pcall(GetObjectList)
        if ok and type(objs) == "table" then return objs end
    end
    return {}
end

local function parseCollected(tile)
    if not tile then return 0 end
    local total = 0
    for _, o in pairs(objekWorld()) do
        local ox = math.floor(((o.posX or (o.pos and o.pos.x) or 0) + 10) / 32)
        local oy = math.floor(((o.posY or (o.pos and o.pos.y) or 0) + 10) / 32)
        if math.abs(ox - tile.x) <= 1 and math.abs(oy - tile.y) <= 1 then
            local id = tonumber(o.itemid or 0)
            local amt = tonumber(o.amount or 0) or 0
            if amt > 0 then
                if id == ID_BGL then total = total + (amt * 10000)
                elseif id == ID_DL then total = total + (amt * 100)
                elseif id == ID_WL then total = total + amt end
            end
        end
    end
    return total
end

local function collectFrom(tile)
    if not tile then return end
    local diambil = false
    for _, obj in pairs(objekWorld()) do
        local ox = math.floor(((obj.posX or (obj.pos and obj.pos.x) or 0) + 10) / 32)
        local oy = math.floor(((obj.posY or (obj.pos and obj.pos.y) or 0) + 10) / 32)
        if math.abs(ox - tile.x) <= 2 and math.abs(oy - tile.y) <= 2 then
            if obj.itemid == ID_WL then wearItem(ID_WL)
            elseif obj.itemid == ID_DL then wearItem(ID_DL)
            elseif obj.itemid == ID_BGL then wearItem(ID_BGL) end
            local pkt = {
                type = 11,
                value = obj.id or obj.oid or 0,
                posX = obj.posX or (obj.pos and obj.pos.x) or 0,
                posY = obj.posY or (obj.pos and obj.pos.y) or 0,
            }
            if type(sendPacketRaw) == "function" then
                pcall(sendPacketRaw, false, pkt)
                diambil = true
            elseif type(SendPacketRaw) == "function" then
                pcall(SendPacketRaw, false, pkt)
                diambil = true
            end
        end
    end
    if not diambil then
        if type(collect) == "function" then pcall(collect, 3)
        elseif type(Collect) == "function" then pcall(Collect, 3)
        elseif growtopia and type(growtopia.collect) == "function" then pcall(growtopia.collect) end
    end
end

-- =====================================================
-- OVERLAY OTOMATIS (TANPA COMMAND)
-- =====================================================
local promoStarted = false
local function mulaiTimerPromo()
    if promoStarted or type(runThread) ~= "function" then return end
    promoStarted = true
    runThread(function()
        while true do
            local intervalMs = math.max(1, tonumber(PROMO_INTERVAL_MENIT) or 5) * 60 * 1000
            if type(sleep) == "function" then pcall(sleep, intervalMs) end
            overlay("`2" .. PROMO_TEXT .. "``")
            logCons("`2" .. PROMO_TEXT .. " `7(" .. DISCORD .. ")")
        end
    end)
end

-- =====================================================
-- UI MENUS (XYRA STRUCTURE + GREEN THEME)
-- =====================================================
local LINE_HIJAU = ""
local TOMBOL_DC = "add_url_button|dc|" .. DISCORD .. "|noflags|" .. DISCORD .. "|" .. DISCORD .. "|0|0|"

local function menuKey(pesan)
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_label_with_icon|big|`2FAQQ PROXY LOGIN``|left|7188|",
        "add_smalltext|`wno have the key? get the key at channel (`2#Get-key`w)``|left|",
        "add_spacer|small|",
        "add_textbox|" .. (pesan or "`wMasukkan key untuk membuka proxy.``") .. "|left|",
        "add_text_input|key|`2Key:``||30|",
        "add_spacer|small|",
        TOMBOL_DC,
        "add_spacer|small|",
        "end_dialog|menu_key|`4Tutup``|`2Masuk``|",
        "add_quick_exit|"
    }, "\n")
    dialog(body)
end

local function statusOnOff(aktif)
    return aktif and "`2ON``" or "`4OFF``"
end

local function menuOpsi()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2PENGATURAN PROXY``|left|242|",
                "add_spacer|small|",
        "add_button|ame|Auto /me: " .. statusOnOff(AUTO_ME) .. "|noflags|0|0|",
        "add_button|sg|Show Gems: " .. statusOnOff(SHOW_GEMS) .. "|noflags|0|0|",
        "add_button|cg|Collect Gems Text: " .. statusOnOff(SHOW_COLLECT) .. "|noflags|0|0|",
        "add_textbox|`2Overlay Promo: `wOtomatis tiap " .. PROMO_INTERVAL_MENIT .. " menit``|left|",
        "add_spacer|small|",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|faqq_opsi|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuUtama()
    local me = namaSaya()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ PROXY `7| `aMENU``|left|758|",
                "add_textbox|`2User: `w" .. (me ~= "" and me or "Player") .. "``|left|",
        "add_textbox|`2Tax: `a" .. STAX .. "%  `7|  `2Bet: `a" .. BET_WL .. " WL  `7|  `2Earned: `a" .. formatSmart(EARNED_WL) .. "``|left|",
        "add_spacer|small|",
        "text_scaling_string|SubsToIptxtxD",
        "add_button_with_icon|cmd|`2Command|staticGreenFrame|5956|",
        "add_button_with_icon|inform|`2Stats|staticGreenFrame|3524|",
        "add_button_with_icon|control|`2Controller|staticGreenFrame|482|",
        "add_button_with_icon|orimen|`2Social|staticGreenFrame|9474|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_button_with_icon|gscanback|`2GrowScan|staticGreenFrame|6016|",
        "add_button_with_icon|cammenu|`2Camera|staticGreenFrame|1436|",
        "add_button_with_icon|opsimenu|`2Option|staticGreenFrame|242|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_spacer|small|",
        "add_button|opsi|`2Pengaturan ON/OFF``|noflags|0|0|",
        TOMBOL_DC,
        "end_dialog|faqq_menu|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuCommand()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ PROXY `7| `aCOMMANDS``|left|32|",
                "add_label_with_icon|small|`2Lock Commands``|left|1422|",
        "add_smalltext|`2/daw `w- Drop all locks``|left|",
        "add_smalltext|`2/cd `a<amount> `w- Custom drop (smart break)``|left|",
        "add_smalltext|`2/wd `a<amount> `w- Drop WL``|left|",
        "add_smalltext|`2/dd `a<amount> `w- Drop DL``|left|",
        "add_smalltext|`2/bd `a<amount> `w- Drop BGL``|left|",
        "add_smalltext|`2/bal `w- Cek total balance``|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`2CSN & Tax Commands``|left|758|",
        "add_smalltext|`2/pos1 `w- Set pos 1 (alias /sp1)``|left|",
        "add_smalltext|`2/pos2 `w- Set pos 2 (alias /sp2)``|left|",
        "add_smalltext|`2/win1 `w- Set win kiri``|left|",
        "add_smalltext|`2/win2 `w- Set win kanan``|left|",
        "add_smalltext|`2/setb2 `w- Set posisi B2``|left|",
        "add_smalltext|`2/tax `a<0-100> `w- Set tax %``|left|",
        "add_smalltext|`2/bet `a<wl> `w- Set bet WL``|left|",
        "add_smalltext|`2/take `w- Hitung & ambil lock (alias /tp)``|left|",
        "add_smalltext|`2/w1 `w- Drop win kiri``|left|",
        "add_smalltext|`2/w2 `w- Drop win kanan``|left|",
        "add_smalltext|`2/gd `w- Drop tax manual``|left|",
        "add_smalltext|`2/b2 `w- Drop tax ke B2``|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`2Misc & Scan``|left|2376|",
        "add_smalltext|`2/tp `w- Sedot pos 1 & 2``|left|",
        "add_smalltext|`2/wp `a<world> `w- Masuk world``|left|",
        "add_smalltext|`2/back `w- Kembali ke world lama``|left|",
        "add_smalltext|`2/gs `w- GrowScan``|left|",
        "add_smalltext|`2/rejoin `w- Rejoin world``|left|",
        "add_smalltext|`2/res `w- Respawn``|left|",
        "add_smalltext|`2/fd `w- Toggle fast drop``|left|",
        "add_smalltext|`2/psc `w- Kamera log``|left|",
        "add_smalltext|`2/option `w- Pengaturan ON/OFF``|left|",
        "add_smalltext|`2/proxy `w- Buka menu utama``|left|",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|faqq_cmd|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuStats()
    local p1s = POS1 and (POS1.x .. "," .. POS1.y) or "unset"
    local p2s = POS2 and (POS2.x .. "," .. POS2.y) or "unset"
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ STATS``|left|9474|",
                "add_textbox|`2Earned Tax: `a" .. formatSmart(EARNED_WL) .. "``|left|",
        "add_textbox|`2Current Tax: `a" .. STAX .. "%``|left|",
        "add_textbox|`2Current Bet: `a" .. BET_WL .. " WL``|left|",
        "add_textbox|`2Pos 1 / Pos 2: `a" .. p1s .. " `7/ `a" .. p2s .. "``|left|",
        "add_textbox|`2World: `a" .. namaWorld() .. "``|left|",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|faqq_stats|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuController()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ CONTROLLER``|left|482|",
                "text_scaling_string|SubstoIptxtxD",
        "add_button_with_icon|ccsn|`2Casino``|staticGreenFrame|758|",
        "add_button_with_icon|cplay|`2Player``|staticGreenFrame|10864|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|faqq_ctrl|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuCSN()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ CSN``|left|758|",
                "add_textbox|`2Earned: `a" .. formatSmart(EARNED_WL) .. "  `7|  `2Tax: `a" .. STAX .. "%``|left|",
        "add_textbox|`2Saved Prize: `a" .. formatSmart(SAVED_PRIZE_BGL * 10000 + SAVED_PRIZE_DL * 100 + SAVED_PRIZE_WL) .. "``|left|",
        "text_scaling_string|SubstoIptxtxD",
        "add_button_with_icon|tke|`2Take Lock``|staticGreenFrame|2814|",
        "add_button_with_icon|win1|`2Win 1``|staticGreenFrame|2816|",
        "add_button_with_icon|win2|`2Win 2``|staticGreenFrame|2818|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_button|control|`2Kembali``|noflags|0|0|",
        "end_dialog|faqq_csn|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuPlayer()
    local stMod = MODFLY_ON and "`2Enabled``" or "`4Disabled``"
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ PLAYER``|left|10864|",
                "add_textbox|`2ModFly: " .. stMod .. "  `7|  `2Step: `a" .. NMOVE .. "``|left|",
        "text_scaling_string|SubstoIptxtxD",
        "add_button_with_icon|ml|`2Left``|staticGreenFrame|5672|",
        "add_button_with_icon|mr|`2Right``|staticGreenFrame|5674|",
        "add_button_with_icon|mu|`2Up``|staticGreenFrame|5676|",
        "add_button_with_icon|md|`2Down``|staticGreenFrame|5678|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_button_with_icon|menter|`2Door``|staticGreenFrame|5680|",
        "add_button_with_icon|modflai|`2ModFly``|staticGreenFrame|1822|",
        "add_button_with_icon|nspeed|`2+Step``|staticGreenFrame|2322|",
        "add_button_with_icon|dspeed|`2-Step``|staticGreenFrame|2628|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_button|control|`2Kembali``|noflags|0|0|",
        "end_dialog|faqq_player|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function menuCamera()
    local body = table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2FAQQ CAMERA``|left|1436|",
                "add_textbox|`2Runned at: `a" .. SCRIPT_TIME .. "``|left|",
        table.concat(LOG_KAMERA, "\n"),
        "add_spacer|small|",
        "add_button|clearl|`4Clear Log``|noflags|0|0|",
        "add_button|bk0|`2Kembali``|noflags|0|0|",
        "end_dialog|faqq_cam|`4Tutup``||"
    }, "\n")
    dialog(body)
end

local function growscan()
    dialog(table.concat({
        "set_bg_color|0,80,0,200|",
        "set_border_color|0,55,18,220|",
        "add_quick_exit|",
        "add_label_with_icon|big|`2GROWSCAN``|left|6016|",
                "add_button|blok|`2World Blocks``|noflags|0|0|",
        "add_button|float|`2Floating Items``|noflags|0|0|",
        "add_button|bk0|`2Kembali``|noflags|0|0|",
        "end_dialog|menu_scan|`4Tutup``||"
    }, "\n"))
end

local function daftarItem(baris, judul, jumlah)
    local urut = {}
    for id, n in pairs(jumlah) do urut[#urut + 1] = { id, n } end
    table.sort(urut, function(a, b) return a[2] > b[2] end)
    baris[#baris + 1] = "add_label|small|`2" .. judul .. "``|left|"
    for _, d in ipairs(urut) do
        baris[#baris + 1] = "add_label_with_icon|small|" .. namaItem(d[1]) .. " : `a" .. d[2] .. "``|left|" .. d[1] .. "|"
    end
end

local function hasilScan(floating)
    local baris = {
        "set_default_color|`w",
        "add_quick_exit|",
    }
    if floating then
        local jatuh = {}
        for _, o in pairs(objekWorld()) do
            jatuh[o.itemid] = (jatuh[o.itemid] or 0) + (o.amount or 1)
        end
        baris[#baris + 1] = "add_label|big|`2FLOATING ITEMS``|left|"
        baris[#baris + 1] = "add_textbox|" .. LINE_HIJAU .. "|left|"
        daftarItem(baris, "Item jatuh", jatuh)
    else
        local blok, bg = {}, {}
        if type(getTiles) == "function" then
            local ok, tiles = pcall(getTiles)
            if ok and type(tiles) == "table" then
                for _, t in pairs(tiles) do
                    if t.fg and t.fg > 0 then blok[t.fg] = (blok[t.fg] or 0) + 1 end
                    if t.bg and t.bg > 0 then bg[t.bg] = (bg[t.bg] or 0) + 1 end
                end
            end
        end
        baris[#baris + 1] = "add_label|big|`2WORLD BLOCKS``|left|"
        baris[#baris + 1] = "add_textbox|" .. LINE_HIJAU .. "|left|"
        daftarItem(baris, "Foreground", blok)
        daftarItem(baris, "Background", bg)
    end
    baris[#baris + 1] = "add_button|kembali|`2Kembali``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_scan|`4Tutup``||"
    dialog(table.concat(baris, "\n"))
end

-- =====================================================
-- TAKE & PAYOUT HELPERS
-- =====================================================
local function prosesTake()
    local p1Bet = parseCollected(POS1)
    local p2Bet = parseCollected(POS2)
    local totalBet = p1Bet + p2Bet
    if totalBet <= 0 then
        overlay("`4Bet Kosong / Posisi Salah!``")
        logCons("`4Bet tidak terdeteksi. Set /pos1 & /pos2 di tile lock.")
        return
    end
    local taxAmount = math.floor(totalBet * (STAX / 100))
    local prize = totalBet - taxAmount
    SAVED_PRIZE_BGL, SAVED_PRIZE_DL, SAVED_PRIZE_WL = breakLocks(prize)
    SAVED_TAX_WL = taxAmount

    collectFrom(POS1)
    collectFrom(POS2)

    local ringkas = string.format("[ TAX %d%% ] Total %s | Keep %s | PAY %s", STAX, formatSmart(totalBet), formatSmart(taxAmount), formatSmart(prize))
    logCons("`2" .. ringkas)
    overlay("`2" .. ringkas .. "``")
end

local function dropWin(slot)
    local totalPrize = SAVED_PRIZE_BGL * 10000 + SAVED_PRIZE_DL * 100 + SAVED_PRIZE_WL
    if totalPrize <= 0 then
        overlay("`4Ketik /take dulu!``")
        return
    end
    local target = (slot == 1) and (WIN1_POS or (POS1 and { x = POS1.x - 2, y = POS1.y }))
        or (WIN2_POS or (POS2 and { x = POS2.x + 2, y = POS2.y }))
    if target then pathTile(target.x, target.y) end
    dropDaftar({ {ID_BGL, SAVED_PRIZE_BGL}, {ID_DL, SAVED_PRIZE_DL}, {ID_WL, SAVED_PRIZE_WL} })
    SAVED_PRIZE_BGL, SAVED_PRIZE_DL, SAVED_PRIZE_WL = 0, 0, 0
    if SAVED_TAX_WL > 0 then
        logCons("`2Tax siap. Pakai `a/gd `2atau `a/b2 `2untuk drop tax.")
    end
end

local function dropTax(keB2)
    if SAVED_TAX_WL <= 0 then
        overlay("`4Belum ada tax!``")
        return
    end
    local ownerShare = SAVED_TAX_WL // 2
    local hostShare = SAVED_TAX_WL - ownerShare
    local b, d, w = breakLocks(ownerShare)
    if keB2 then
        local target = B2_POS or WIN2_POS or (POS2 and { x = POS2.x + 2, y = POS2.y })
        if target then pathTile(target.x, target.y) end
    end
    EARNED_WL = EARNED_WL + hostShare
    dropDaftar({ {ID_BGL, b}, {ID_DL, d}, {ID_WL, w} })
    SAVED_TAX_WL = 0
    overlay("`2Tax dropped!``")
end

-- =====================================================
-- COMMAND & DIALOG HANDLER
-- =====================================================
local function onCommand(pktType, pkt)
    if type(pkt) ~= "string" then return false end

    if pkt:find("dialog_name|menu_key", 1, true) then
        local key = pkt:match("\nkey|([^\n]*)") or ""
        if type(runThread) == "function" then
            runThread(function()
                if keyValid(key) then
                    login = true
                    balon("`2Faqq Proxy Run")
                    logCons("`2Faqq Proxy Run")
                    overlay("`2Faqq Proxy Run``")
                    menuUtama()
                else
                    menuKey("`4Key salah atau GrowID tidak cocok.``")
                end
            end)
        else
            if keyValid(key) then
                login = true
                menuUtama()
            else
                menuKey("`4Key salah atau GrowID tidak cocok.``")
            end
        end
        return true
    end

    if pkt:find("action|join_request", 1, true) or pkt:find("action|quit_to_exit", 1, true) then
        simpanWorld()
        return false
    end

    local teks = pkt:match("action|input\n|?text|([^\n]*)")
    if not teks then
        if not login then return false end
        if pkt:find("buttonClicked|cmd", 1, true) then menuCommand(); return true end
        if pkt:find("buttonClicked|inform", 1, true) then menuStats(); return true end
        if pkt:find("buttonClicked|control", 1, true) or pkt:find("buttonClicked|bk1", 1, true) then menuController(); return true end
        if pkt:find("buttonClicked|ccsn", 1, true) then menuCSN(); return true end
        if pkt:find("buttonClicked|cplay", 1, true) then menuPlayer(); return true end
        if pkt:find("buttonClicked|cammenu", 1, true) then menuCamera(); return true end
        if pkt:find("buttonClicked|opsimenu", 1, true) or pkt:find("buttonClicked|opsi", 1, true) then menuOpsi(); return true end
        if pkt:find("buttonClicked|ame", 1, true) then AUTO_ME = not AUTO_ME; menuOpsi(); return true end
        if pkt:find("buttonClicked|sg", 1, true) then SHOW_GEMS = not SHOW_GEMS; menuOpsi(); return true end
        if pkt:find("buttonClicked|cg", 1, true) then SHOW_COLLECT = not SHOW_COLLECT; menuOpsi(); return true end
        if pkt:find("buttonClicked|gscanback", 1, true) then growscan(); return true end
        if pkt:find("buttonClicked|blok", 1, true) then hasilScan(false); return true end
        if pkt:find("buttonClicked|float", 1, true) then hasilScan(true); return true end
        if pkt:find("buttonClicked|kembali", 1, true) then growscan(); return true end
        if pkt:find("buttonClicked|bk0", 1, true) then menuUtama(); return true end
        if pkt:find("buttonClicked|clearl", 1, true) then LOG_KAMERA = {}; logCons("`2Log kamera dibersihkan."); return true end
        if pkt:find("buttonClicked|orimen", 1, true) then
            if type(sendPacket) == "function" then pcall(sendPacket, 2, "action|friends\ndelay|0") end
            return true
        end
        if pkt:find("buttonClicked|tke", 1, true) then prosesTake(); menuCSN(); return true end
        if pkt:find("buttonClicked|win1", 1, true) then dropWin(1); menuCSN(); return true end
        if pkt:find("buttonClicked|win2", 1, true) then dropWin(2); menuCSN(); return true end
        if pkt:find("buttonClicked|modflai", 1, true) then
            MODFLY_ON = not MODFLY_ON
            if type(EditToggle) == "function" then pcall(EditToggle, "ModFly", MODFLY_ON) end
            menuPlayer(); return true
        end
        if pkt:find("buttonClicked|nspeed", 1, true) then NMOVE = NMOVE + 1; menuPlayer(); return true end
        if pkt:find("buttonClicked|dspeed", 1, true) then if NMOVE > 1 then NMOVE = NMOVE - 1 end; menuPlayer(); return true end
        local p = posisiTile()
        if p then
            if pkt:find("buttonClicked|ml", 1, true) then pathTile(p.x - NMOVE, p.y); menuPlayer(); return true end
            if pkt:find("buttonClicked|mr", 1, true) then pathTile(p.x + NMOVE, p.y); menuPlayer(); return true end
            if pkt:find("buttonClicked|mu", 1, true) then pathTile(p.x, p.y - NMOVE); menuPlayer(); return true end
            if pkt:find("buttonClicked|md", 1, true) then pathTile(p.x, p.y + NMOVE); menuPlayer(); return true end
            if pkt:find("buttonClicked|menter", 1, true) and type(sendPacketRaw) == "function" then
                pcall(sendPacketRaw, false, { type = 7, px = p.x, py = p.y })
                menuPlayer(); return true
            end
        end
        return false
    end

    if not login then
        if teks == "/proxy" then menuKey(); return true end
        return false
    end

    if teks == "/proxy" then menuUtama(); return true end
    if teks == "/pstats" then menuStats(); return true end
    if teks == "/psc" then menuCamera(); return true end
    if teks == "/option" or teks == "/options" then menuOpsi(); return true end
    if teks == "/sg" then SHOW_GEMS = not SHOW_GEMS; logCons("`2Show Gems: " .. (SHOW_GEMS and "ON" or "OFF")); return true end
    if teks == "/ame" then AUTO_ME = not AUTO_ME; logCons("`2Auto /me: " .. (AUTO_ME and "ON" or "OFF")); return true end
    if teks == "/gs" or teks == "/growscan" then growscan(); return true end

    if teks == "/pos1" or teks == "/sp1" then
        POS1 = posisiTile()
        if POS1 then overlay("`2Pos 1: " .. POS1.x .. "," .. POS1.y .. "``") end
        return true
    end
    if teks == "/pos2" or teks == "/sp2" then
        POS2 = posisiTile()
        if POS2 then overlay("`2Pos 2: " .. POS2.x .. "," .. POS2.y .. "``") end
        return true
    end
    if teks == "/win1" then WIN1_POS = posisiTile(); overlay("`2Win1 Saved``"); return true end
    if teks == "/win2" then WIN2_POS = posisiTile(); overlay("`2Win2 Saved``"); return true end
    if teks == "/setb2" then B2_POS = posisiTile(); overlay("`2B2 Saved``"); return true end

    local taxVal = teks:match("^/tax%s+(%d+%.?%d*)%%?$")
    if taxVal then
        local n = tonumber(taxVal)
        if n and n >= 0 and n <= 100 then
            STAX = n
            overlay("`2Tax: " .. STAX .. "%``")
        end
        return true
    end

    local betVal = teks:match("^/bet%s+(%d+)$")
    if betVal then BET_WL = tonumber(betVal); overlay("`2Bet: " .. BET_WL .. " WL``"); return true end

    if teks == "/take" or teks == "/tp" then prosesTake(); return true end
    if teks == "/w1" then dropWin(1); return true end
    if teks == "/w2" then dropWin(2); return true end
    if teks == "/gd" then dropTax(false); return true end
    if teks == "/b2" then dropTax(true); return true end

    if teks == "/tarik" then
        collectFrom(POS1); collectFrom(POS2)
        overlay("`2Tarik Pos1 & Pos2``")
        return true
    end

    if teks == "/bal" then
        local total = invCount(ID_WL) + invCount(ID_DL) * 100 + invCount(ID_BGL) * 10000
        logCons("`2Balance: `a" .. formatSmart(total))
        return true
    end

    if teks == "/daw" then
        dropDaftar({ {ID_BGL, invCount(ID_BGL)}, {ID_DL, invCount(ID_DL)}, {ID_WL, invCount(ID_WL)} })
        return true
    end

    local cmd, num = teks:match("^/(%a+)%s+(%d+)$")
    local n = tonumber(num)
    if n and cmd == "wd" then dropDaftar({ {ID_WL, n} }); return true end
    if n and cmd == "dd" then dropDaftar({ {ID_DL, n} }); return true end
    if n and cmd == "bd" then dropDaftar({ {ID_BGL, n} }); return true end
    if n and cmd == "cd" then
        local totalHave = invCount(ID_WL) + invCount(ID_DL) * 100 + invCount(ID_BGL) * 10000
        if totalHave < n then overlay("`4Lock kurang!``"); return true end
        local need = n
        local b = math.min(invCount(ID_BGL), need // 10000); need = need - b * 10000
        local d = math.min(invCount(ID_DL), need // 100); need = need - d * 100
        local w = need
        if invCount(ID_WL) < w and invCount(ID_DL) > d then d = d + 1; w = 0 end
        dropDaftar({ {ID_BGL, b}, {ID_DL, d}, {ID_WL, w} })
        return true
    end

    if teks == "/fd" then
        FAST_DROP = not FAST_DROP
        logCons("`2Fast Drop: " .. (FAST_DROP and "ON" or "OFF"))
        return true
    end

    if teks == "/rejoin" and type(sendPacket) == "function" then
        pcall(sendPacket, 3, "action|join_request\nname|" .. namaWorld())
        return true
    end

    if AUTO_ME and teks ~= "" and teks:sub(1, 1) ~= "/" and type(sendPacket) == "function" then
        pcall(sendPacket, 2, "action|input\n|text|/me " .. teks)
        return true
    end
    if teks == "/res" and type(sendPacket) == "function" then
        pcall(sendPacket, 2, "action|respawn")
        return true
    end

    local world = teks:match("^/wp%s+(%w+)$")
    if teks == "/back" then world = WORLD_LAMA end
    if world then
        simpanWorld()
        if growtopia and type(growtopia.warpTo) == "function" then
            pcall(growtopia.warpTo, world)
        elseif type(sendPacket) == "function" then
            pcall(sendPacket, 3, "action|join_request\nname|" .. world)
        end
        return true
    end

    return false
end

-- =====================================================
-- VARIANT & RAW PACKET HOOKS (GEMS FIX + LOGS)
-- =====================================================
local function tampilCollectGems(jumlah)
    local n = math.floor(tonumber(jumlah) or 0)
    if not login or not SHOW_COLLECT or n <= 0 then return end
    local now = (type(getTime) == "function" and tonumber(getTime())) or 0
    if n == LAST_GEM_AMT and now > 0 and (now - LAST_GEM_AT) < 150 then return end
    LAST_GEM_AMT = n
    LAST_GEM_AT = now
    local teks = "`2Collect +" .. n .. " Gems``"
    balon(teks)
    logCons(teks)
    overlay("`2+" .. n .. " Gems``")
end

local function onVariantAll(var)
    if type(var) ~= "table" then return false end

    if FAST_DROP and var.v1 == "OnDialogRequest" and tostring(var.v2):find("drop_item", 1, true) then
        local cnt = tostring(var.v2):match("count||(%d+)|")
        local id = tostring(var.v2):match("itemID|(%d+)")
        if cnt and id then rdrop(tonumber(id), tonumber(cnt)); return true end
    end

    if var.v1 == "OnSetBux" then
        local baru = tonumber(var.v2)
        if baru then
            if GEMS_LAMA == nil then GEMS_LAMA = baru
            elseif baru > GEMS_LAMA then tampilCollectGems(baru - GEMS_LAMA) end
            GEMS_LAMA = baru
        end
    elseif var.v1 == "OnConsoleMessage" then
        local msg = tostring(var.v2 or "")
        local g = msg:match("Collected%s*%+?(%d+)%s*[Gg]ems")
        if g then tampilCollectGems(g) end
        if msg:find("Collected", 1, true) then
            local jam = (os and os.date and os.date("%H:%M")) or ""
            LOG_KAMERA[#LOG_KAMERA + 1] = "add_label_with_icon|small|`w" .. msg .. " `7(" .. jam .. ")``|left|13808|"
        end
    end
    return false
end

local function onRawAll(pkt)
    if type(pkt) ~= "table" then return false end
    if pkt.type == 11 then
        for _, obj in pairs(objekWorld()) do
            if (obj.id or obj.oid) == pkt.value and obj.itemid == ID_GEMS then
                CG_TOTAL = CG_TOTAL + (obj.amount or 0)
            end
        end
    elseif pkt.type == 0 then
        if CG_CEK > CG_SET then CG_TOTAL = 0; CG_CEK = 0 else CG_CEK = CG_CEK + 1 end
    end
    return false
end

-- Registrasi hook (mendukung lowercase & PascalCase GrowLauncher)
if type(removeHook) == "function" then
    pcall(removeHook, "onsendpacket")
    pcall(removeHook, "onvariant")
    pcall(removeHook, "onsendpacketraw")
end
if type(addHook) == "function" then
    pcall(addHook, onCommand, "onsendpacket")
    pcall(addHook, onVariantAll, "onvariant")
    pcall(addHook, onRawAll, "onsendpacketraw")
elseif type(AddHook) == "function" then
    pcall(AddHook, onCommand, "OnSendPacket")
    pcall(AddHook, onVariantAll, "OnVariant")
    pcall(AddHook, onRawAll, "OnSendPacketRaw")
end

mulaiTimerPromo()
menuKey()

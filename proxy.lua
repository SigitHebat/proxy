-- link RAW keys.txt
local KEYS_URL = "https://raw.githubusercontent.com/SigitHebat/proxy/main/keys.txt"

-- nama tanpa kode warna dan gelar Dr.
local function namaSaya()
    local saya = getLocal()
    if not saya then return "" end
    local nama = (saya.name or ""):gsub("`.", ""):gsub("^Dr%.", "")
    return (nama:match("%w+") or ""):lower()
end

local function getTimeSafe()
    if type(getTime) == "function" then
        local ok, t = pcall(getTime)
        if ok and t ~= nil then return t end
    end
    return os.time()
end

local function keyValid(key)
    local okFetch, res = pcall(fetch, KEYS_URL .. "?t=" .. tostring(getTimeSafe()))
    if not okFetch then return false end
    if type(res) == "table" then res = res.content or res.body end
    if type(res) ~= "string" or type(key) ~= "string" or key == "" then return false end
    for baris in res:gmatch("[^\r\n]+") do
        -- format: KEY:growid:discordid
        local k, growid = baris:match("^([^:]+):([^:]*)")
        if k == key and growid ~= "" and growid:lower() == namaSaya() then return true end
    end
    return false
end

-- ganti dengan link invite Discord milikmu
local DISCORD = "https://discord.gg/TprN3BVEk"
local login = false

local WL, DL, BGL = 242, 1796, 7188
local ID = { WL = 242, DL = 1796, BGL = 7188 }
local LOCKS = {
    { id = 7188, nilai = 10000, nama = "BGL" },
    { id = 1796, nilai = 100,   nama = "DL" },
    { id = 242,  nilai = 1,     nama = "WL" },
}

local LOG_MAX = 150
local logDrop, logCollect = {}, {}

local function getWorldSafe()
    if type(GetWorldName) ~= "function" then return "UNKNOWN" end
    local ok, w = pcall(GetWorldName)
    if ok and type(w) == "string" and w ~= "" then return w:upper() end
    return "UNKNOWN"
end

local function catat(daftar, teks, growidOverride)
    local waktu = os.date("%Y-%m-%d %H:%M:%S")
    local gid = growidOverride or namaSaya()
    gid = tostring(gid or ""):gsub("`.", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if gid == "" then gid = "unknown" end
    local cleanTeks = tostring(teks or ""):gsub("%[ ?faqqproxy ?%]", "")
    table.insert(daftar, 1, string.format("`7[%s]` `w%s`: %s", waktu, gid, cleanTeks))
    while #daftar > LOG_MAX do table.remove(daftar) end
end

local namaLock = { [WL] = "World Lock", [DL] = "Diamond Lock", [BGL] = "Blue Gem Lock" }

local autoMe = false
local autoHideDropUI = true
local hiddenMode = false
local HIDDEN_TAG = "[ `4HIDDEN `0]"

-- World save & host
local worldSave
local worldHost
local worldLama
local bookmark = {} -- hilang kalau script di-restart

-- Host / Pos / Tax / Cooldown state
local pos = {}
local pot = 0
local menghitung = false
local sedangDrop = false
local TAX = 5 -- persen
local CMD_COOLDOWN_SEC = 1.2
local lastCmdAt = {}

local HOTKEYS = {
    sp1 = "/sp1",
    sp2 = "/sp2",
    tp  = "/tp",
    d1  = "/d1",
    d2  = "/d2",
    dt  = "/dt",
    daw = "/daw",
    cd  = "/cd",
    dd  = "/dd",
    bd  = "/bd",
    tax = "/tax",
}

local DEFAULT_HOTKEYS = {
    sp1 = "/sp1",
    sp2 = "/sp2",
    tp  = "/tp",
    d1  = "/d1",
    d2  = "/d2",
    dt  = "/dt",
    daw = "/daw",
    cd  = "/cd",
    dd  = "/dd",
    bd  = "/bd",
    tax = "/tax",
}

local pref
pcall(function()
    pref = require("preferences")
    pref:new("faqq_hotkeys")
    pref:load()
    for k, def in pairs(DEFAULT_HOTKEYS) do
        local v = pref:get("hk_" .. k, def)
        if type(v) == "string" and v ~= "" then
            HOTKEYS[k] = v
        end
    end
    worldSave = pref:get("world_save", worldSave)
    worldHost = pref:get("world_host", worldHost)
    local savedTax = tonumber(pref:get("tax", TAX))
    if savedTax and savedTax >= 0 and savedTax <= 100 then TAX = savedTax end
end)

local function simpanPrefHost()
    pcall(function()
        if not pref then return end
        for k, v in pairs(HOTKEYS) do pref:set("hk_" .. k, v) end
        if worldSave then pref:set("world_save", worldSave) end
        if worldHost then pref:set("world_host", worldHost) end
        pref:set("tax", TAX)
        pref:save()
    end)
end

local function nowClock()
    if os and os.clock then return os.clock() end
    return 0
end

local function sendPkt(pktType, data)
    if type(SendPacket) == "function" then pcall(SendPacket, pktType, data)
    elseif type(sendPacket) == "function" then pcall(sendPacket, pktType, data) end
end

local function sendPktRaw(pkt)
    if type(SendPacketRaw) == "function" then pcall(SendPacketRaw, false, pkt)
    elseif type(sendPacketRaw) == "function" then pcall(sendPacketRaw, false, pkt) end
end

local function sendVar(var, netID)
    if type(var) ~= "table" then return end
    if netID ~= nil then var.netID = netID end
    local sent = false
    if type(sendVariant) == "function" then
        sent = pcall(sendVariant, var)
    elseif type(SendVariant) == "function" then
        sent = pcall(SendVariant, var)
    end
    if not sent and type(LogToConsole) == "function" and var.v2 then
        pcall(LogToConsole, tostring(var.v2))
    end
end

local function msg(text)
    local clean = tostring(text or ""):gsub("`o", ""):gsub("%[Posisi%]%s*", ""):gsub("%[ ?value ?%]%s*", "")
    sendVar({ v1 = "OnConsoleMessage", v2 = "[ Faqq`9Proxy`0 ] " .. clean })
end

local function log(text)
    msg(text)
end

local function overlay(text)
    sendVar({ v1 = "OnTextOverlay", v2 = tostring(text or "") })
end

local function sleepMs(ms)
    local fn = sleep or Sleep
    if type(fn) == "function" then pcall(fn, ms) end
end

local function runAsync(fn)
    local th = runThread or RunThread
    if type(th) == "function" then pcall(th, fn) else pcall(fn) end
end

local function invCount(id)
    if type(growtopia) == "table" and type(growtopia.checkInventoryCount) == "function" then
        local ok, val = pcall(growtopia.checkInventoryCount, id)
        if ok and tonumber(val) then return math.floor(tonumber(val)) end
    end
    return 0
end

local function isiWL()
    return invCount(WL) + invCount(DL) * 100 + invCount(BGL) * 10000
end

local function wear(id)
    sendPktRaw({ type = 10, value = id })
end

local function hadapArah(keKiri)
    local p = getLocal()
    if not p then return end
    local x = tonumber(p.posX) or 0
    local y = tonumber(p.posY) or 0
    local nid = p.netid or p.netID or p.net_id or 0
    sendPktRaw({
        type = 0,
        flags = keKiri and 0x10 or 0x00,
        netID = nid,
        posX = x,
        posY = y,
        x = x,
        y = y,
    })
end

local function dropItem(itemID, amount, arahKiri)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    if arahKiri ~= nil then
        hadapArah(arahKiri)
        sleepMs(150)
    end
    sendPkt(2, "action|drop\n|itemID|" .. itemID)
    sleepMs(150)
    sendPkt(2, "action|dialog_return\ndialog_name|drop_item\nitemID|" .. itemID .. "|\ncount|" .. amount)
end

local function jalankanDropWL(totalWL, label, arahKiri)
    totalWL = math.max(0, math.floor(tonumber(totalWL) or 0))
    if totalWL <= 0 then log("`4Jumlah drop 0."); return false end
    local sebelum = isiWL()
    local needDL = math.floor(totalWL / 100)
    local needWL = totalWL % 100
    if needWL > 0 and invCount(WL) < needWL and invCount(DL) > 0 then
        wear(DL)
        sleepMs(150)
    end
    local bgl = math.floor(needDL / 100)
    local dl = needDL % 100
    local wl = needWL
    log(string.format("`2Dropping `w%d `2wls and `w%d `2dls%s", wl, dl, bgl > 0 and (" + " .. bgl .. " bgl") or ""))
    if bgl > 0 then
        dropItem(BGL, bgl, arahKiri)
        catat(logDrop, "Drop `2" .. bgl .. "x `w" .. namaLock[BGL])
        sleepMs(150)
    end
    if dl > 0 then
        dropItem(DL, dl, arahKiri)
        catat(logDrop, "Drop `2" .. dl .. "x `w" .. namaLock[DL])
        sleepMs(150)
    end
    if wl > 0 then
        dropItem(WL, wl, arahKiri)
        catat(logDrop, "Drop `2" .. wl .. "x `w" .. namaLock[WL])
        sleepMs(150)
    end
    sleepMs(150)
    if label then overlay("`2" .. label .. ": " .. totalWL .. " WL") end
    return isiWL() < sebelum
end

local function dropWLSmart(totalWL, label, arahKiri)
    if sedangDrop then
        msg("Drop masih jalan, tunggu sebentar.")
        return
    end
    sedangDrop = true
    runAsync(function()
        local ok, err = pcall(function()
            jalankanDropWL(totalWL, label, arahKiri)
        end)
        sleepMs(150)
        sedangDrop = false
        if not ok then msg("Error drop: " .. tostring(err)) end
    end)
end

local function dropSatuanSmart(itemID, namaLockSingkat, rawArg, label)
    if sedangDrop then
        msg("Drop masih jalan, tunggu sebentar.")
        return
    end
    local argStr = tostring(rawArg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if argStr == "" then
        log("`4Wajib isi jumlah: " .. (itemID == DL and HOTKEYS.dd or HOTKEYS.bd) .. " <jumlah>")
        return
    end
    local n = math.floor(tonumber(argStr) or 0)
    local punya = invCount(itemID)
    if n <= 0 or n > punya then
        log("`4Jumlah tidak valid / melebihi stok (" .. punya .. ").")
        return
    end
    sedangDrop = true
    runAsync(function()
        local ok, err = pcall(function()
            log(string.format("`2Dropping `w%d `2%s", n, namaLockSingkat))
            dropItem(itemID, n, nil)
            catat(logDrop, "Drop `2" .. n .. "x `w" .. (namaLock[itemID] or namaLockSingkat))
            sleepMs(150)
            if label then overlay("`2" .. label .. ": " .. n .. " " .. namaLockSingkat) end
        end)
        sleepMs(150)
        sedangDrop = false
        if not ok then msg("Error " .. namaLockSingkat .. ": " .. tostring(err)) end
    end)
end

local function pindahKeTile(tx, ty)
    if type(FindPath) ~= "function" then return end
    pcall(FindPath, tx, ty)
    local batas = nowClock() + 3.5
    while nowClock() < batas do
        local p = getLocal()
        if p then
            local px = math.floor((p.posX or 0) // 32)
            local py = math.floor((p.posY or 0) // 32)
            if math.abs(px - tx) <= 1 and math.abs(py - ty) <= 1 then
                break
            end
        end
        sleepMs(180)
    end
    sleepMs(200)
end

local function dropTaxHere(total)
    if sedangDrop then
        msg("Masih ada proses drop, tunggu sebentar.")
        return
    end
    total = math.floor(tonumber(total) or 0)
    if total <= 0 then
        msg("Belum ada taruhan. Ketik " .. HOTKEYS.tp .. " dulu.")
        return
    end
    local keep = math.ceil(total * (TAX / 100))
    local hasil = total - keep
    if hasil < 1 then
        msg("Jumlah setelah tax terlalu kecil (< 1 WL).")
        return
    end
    if isiWL() < hasil then
        msg("Saldo WL/DL/BGL tidak cukup untuk drop " .. hasil .. " WL (punya " .. isiWL() .. ").")
        return
    end
    overlay(string.format("[TAX %d%%] Taken %d WL | Keep %d WL | [PAY] %d WL", TAX, total, keep, hasil))
    sedangDrop = true
    runAsync(function()
        local ok, err = pcall(function()
            local sebelum = isiWL()
            local berkurang = jalankanDropWL(hasil, "DT", nil)
            local sesudah = isiWL()
            if berkurang and sesudah < sebelum then
                pot = 0
                msg("Total " .. total .. " WL, tax " .. keep .. ", drop " .. hasil .. " (di tempat)")
            else
                msg("Drop DT belum terverifikasi berkurang; pot TIDAK di-reset.")
            end
        end)
        sleepMs(150)
        sedangDrop = false
        if not ok then msg("Error DT: " .. tostring(err)) end
    end)
end

local function dropTaxedSlot(n, total)
    if sedangDrop then
        msg("Masih ada proses drop, tunggu sebentar.")
        return
    end
    local keep = math.ceil(total * (TAX / 100))
    local hasil = total - keep
    if hasil < 1 then
        msg("Jumlah setelah tax terlalu kecil (< 1 WL).")
        return
    end
    if isiWL() < hasil then
        msg("Saldo WL/DL/BGL tidak cukup untuk drop " .. hasil .. " WL (punya " .. isiWL() .. ").")
        return
    end
    local keKiri = true
    overlay(string.format("[TAX %d%%] Taken %d WL | Keep %d WL | [PAY] %d WL", TAX, total, keep, hasil))
    sedangDrop = true
    runAsync(function()
        local ok, err = pcall(function()
            local t = pos[n]
            local kandidat = {}
            if t then
                table.insert(kandidat, { x = t.x,     y = t.y })
                table.insert(kandidat, { x = t.x - 1, y = t.y })
                table.insert(kandidat, { x = t.x + 1, y = t.y })
                table.insert(kandidat, { x = t.x,     y = t.y - 1 })
            end
            local sebelum = isiWL()
            local berkurang = false
            if #kandidat > 0 then
                for i, c in ipairs(kandidat) do
                    pindahKeTile(c.x, c.y)
                    if jalankanDropWL(hasil, "D" .. n, keKiri) and isiWL() < sebelum then
                        berkurang = true
                        msg("Total " .. total .. " WL, tax " .. keep .. ", drop " .. hasil .. " (Room " .. n .. " #" .. i .. ")")
                        break
                    end
                    msg("Tile terhalang door/blok, coba geser...")
                end
            else
                berkurang = jalankanDropWL(hasil, "D" .. n, keKiri) and isiWL() < sebelum
                if berkurang then msg("Total " .. total .. " WL, tax " .. keep .. ", drop " .. hasil) end
            end
            if berkurang then
                pot = 0
            else
                msg("Drop D" .. n .. " gagal/belum terverifikasi; pot TIDAK di-reset.")
            end
        end)
        sleepMs(150)
        sedangDrop = false
        if not ok then msg("Error drop: " .. tostring(err)) end
    end)
end

local function simpanPos(n)
    local p = getLocal()
    if not p then return end
    pos[n] = { x = math.floor((p.posX or 0) // 32), y = math.floor((p.posY or 0) // 32) }
    msg("Room " .. n .. " saved: " .. pos[n].x .. ", " .. pos[n].y)
end

local function ambil(n)
    local t = pos[n]
    if not t then
        msg("Posisi " .. n .. " belum ada.")
        return
    end
    local total = 0
    local objs = (type(getObjectList) == "function" and getObjectList()) or {}
    for _, o in pairs(objs) do
        if type(o) == "table" and type(o.pos) == "table" then
            local ox = math.floor(((o.pos.x or 0) + 10) / 32)
            local oy = math.floor(((o.pos.y or 0) + 10) / 32)
            local nilai = ({ [242] = 1, [1796] = 100, [7188] = 10000 })[o.itemid]
            if nilai and ox == t.x and oy == t.y then
                sendPktRaw({ type = 11, value = o.id, x = o.pos.x, y = o.pos.y })
                total = total + (tonumber(o.amount) or 0) * nilai
            end
        end
    end
    msg("SP" .. n .. ": coba ambil " .. total .. " WL")
end

local function dropSemua()
    if sedangDrop then
        msg("Masih ada proses drop, tunggu sebentar.")
        return
    end
    sedangDrop = true
    runAsync(function()
        local ok, err = pcall(function()
            local ada = false
            for _, l in ipairs(LOCKS) do
                local jml = invCount(l.id)
                if jml > 0 then
                    ada = true
                    msg("Drop " .. jml .. " " .. l.nama)
                    dropItem(l.id, jml, nil)
                    catat(logDrop, "Drop `2" .. jml .. "x `w" .. (namaLock[l.id] or l.nama))
                    sleepMs(150)
                end
            end
            if not ada then msg("Tidak ada lock di inventory") end
        end)
        sleepMs(150)
        sedangDrop = false
        if not ok then msg("Error DAW: " .. tostring(err)) end
    end)
end

local function isCooldown(key)
    local t = nowClock()
    local prev = lastCmdAt[key] or -999
    if (t - prev) < CMD_COOLDOWN_SEC then return true end
    lastCmdAt[key] = t
    return false
end

local function normalizeCmd(raw)
    raw = tostring(raw or ""):lower():gsub("%s+", "")
    if raw == "" then return "" end
    if raw:sub(1, 1) ~= "/" then raw = "/" .. raw end
    return raw
end

local function matchHotkey(text, keyName)
    local alias = HOTKEYS[keyName]
    if not alias or alias == "" then return nil end
    local lowText = tostring(text or ""):lower()
    local lowAlias = tostring(alias):lower()
    if lowText == lowAlias then return "" end
    local prefix = lowAlias .. " "
    if lowText:sub(1, #prefix) == prefix then
        return text:sub(#lowAlias + 1):gsub("^%s+", ""):gsub("%s+$", "")
    end
    return nil
end

local function getPlayersSafe()
    local fn = getPlayerList or GetPlayerList or getPlayers or GetPlayers
    if type(fn) ~= "function" then return {} end
    local ok, list = pcall(fn)
    return (ok and type(list) == "table") and list or {}
end

local function applyHiddenNames(enable)
    if not isInActiveWorld() then return end
    local okM, me = pcall(getLocal)
    if not okM then me = nil end
    local myNetID = me and (me.netid or me.netID or me.net_id)
    if myNetID ~= nil then
        sendVar({
            v1 = "OnNameChanged",
            v2 = enable and HIDDEN_TAG or (me.name or me.nick or ""),
        }, myNetID)
    end
    for _, pl in pairs(getPlayersSafe()) do
        if type(pl) == "table" then
            local nid = pl.netid or pl.netID or pl.net_id
            if nid ~= nil then
                sendVar({
                    v1 = "OnNameChanged",
                    v2 = enable and HIDDEN_TAG or (pl.name or pl.nick or ""),
                }, nid)
            end
        end
    end
end

-- overlay teks otomatis tiap 2 menit
local OVERLAY_TEKS = "Faqq`1Proxy `9: https://discord.gg/TprN3BVEk"
local OVERLAY_INTERVAL_MS = 2 * 60 * 1000
local overlayStarted = false

local function mulaiOverlay()
    sendVar({ v1 = "OnTextOverlay", v2 = OVERLAY_TEKS })
    if overlayStarted then return end
    overlayStarted = true
    runAsync(function()
        while true do
            sleepMs(OVERLAY_INTERVAL_MS)
            sendVar({ v1 = "OnTextOverlay", v2 = OVERLAY_TEKS })
        end
    end)
end

local function dialog(baris)
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local function namaDariLink(url)
    return url:match("^https?://") and url:gsub("^https?://", ""):gsub("/+$", "") or url
end

local tombolDC = "add_url_button|dc|`9" .. namaDariLink(DISCORD) .. "``|noflags|" .. DISCORD .. "|Buka link ini?|0|0|"

local function menuKey(pesan)
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`0Faqq`1Proxy `9Lisence`|left|242|",
        "add_spacer|small|",
        "add_midtext|`9Enter your license key to unlock all features.|left|",
        "add_smalltext|`9Register Your GrowId in discord (#getkey) before activating.|left|",
        "add_smalltext|`9Don't have a key? Buy one here|left|",
        tombolDC,
        "add_textbox|" .. (pesan or "Masukkan key kamu untuk lanjut.") .. "|left|",
        "add_text_input|key|Key:||30|",
        "add_spacer|small|",
        "end_dialog|menu_key|Cancel|Activate|",
        "add_quick_exit|"
    })
end

local function simpanWorld()
    if type(GetWorldName) ~= "function" then return end
    local ok, w = pcall(GetWorldName)
    if ok and type(w) == "string" and w ~= "" and w:upper() ~= "EXIT" then
        worldLama = w
    end
end

local function daftarItem(baris, judul, jumlah)
    local urut = {}
    for id, n in pairs(jumlah) do urut[#urut + 1] = { id, n } end
    table.sort(urut, function(a, b) return a[2] > b[2] end)
    baris[#baris + 1] = "add_label|small|`9" .. judul .. "``|left|"
    for _, d in ipairs(urut) do
        baris[#baris + 1] = "add_label_with_icon|small|" .. growtopia.getItemName(d[1]) .. " : `2" .. d[2] .. "``|left|" .. d[1] .. "|"
    end
    baris[#baris + 1] = "add_spacer|small|"
end

local function growscan()
    growtopia.sendDialog(table.concat({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Growscan Menu|left|6016|",
        "add_spacer|small|",
        "add_button|blok|`9World Blocks``|noflags|0|0|",
        "add_button|float|`9Floating Items``|noflags|0|0|",
        "end_dialog|menu_scan|Tutup||",
        "add_quick_exit|"
    }, "\n"))
end

local function hasilScan(floating)
    local baris = { "set_default_color|`o" }
    if floating then
        local jatuh = {}
        local okO, objs = pcall(function() return type(getObjectList) == "function" and getObjectList() or {} end)
        if okO and type(objs) == "table" then
            for _, o in pairs(objs) do
                if type(o) == "table" and o.itemid then
                    jatuh[o.itemid] = (jatuh[o.itemid] or 0) + (tonumber(o.amount) or 0)
                end
            end
        end
        baris[#baris + 1] = "add_label|big|`2FLOATING ITEMS``|left|"
        daftarItem(baris, "Item jatuh", jatuh)
    else
        local blok, bg = {}, {}
        local okT, tiles = pcall(function() return type(getTiles) == "function" and getTiles() or {} end)
        if okT and type(tiles) == "table" then
            for _, t in pairs(tiles) do
                if type(t) == "table" then
                    if (t.fg or 0) > 0 then blok[t.fg] = (blok[t.fg] or 0) + 1 end
                    if (t.bg or 0) > 0 then bg[t.bg] = (bg[t.bg] or 0) + 1 end
                end
            end
        end
        baris[#baris + 1] = "add_label|big|`2WORLD BLOCKS``|left|"
        daftarItem(baris, "Foreground", blok)
        daftarItem(baris, "Background", bg)
    end
    baris[#baris + 1] = "add_button|kembali|Kembali|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_scan|Tutup||"
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local function menuLog(judul, daftar, balik)
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2" .. judul .. "``|left|1796|",
        "add_spacer|small|",
    }
    if #daftar == 0 then
        baris[#baris + 1] = "add_textbox|Belum ada catatan.|left|"
    else
        for _, b in ipairs(daftar) do
            baris[#baris + 1] = "add_smalltext|" .. b .. "|left|"
        end
    end
    baris[#baris + 1] = "add_spacer|small|"
    baris[#baris + 1] = "add_button|" .. balik .. "|`2Kembali``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_logdetail|Tutup||"
    dialog(baris)
end

local function wrenchPlayer(netid)
    sendPacket(2, "action|wrench\n|netid|" .. netid)
end

local modeWrench

local function gantiMode(mode)
    if modeWrench == mode then modeWrench = nil else modeWrench = mode end
    LogToConsole("[Proxy] Wrench mode: " .. (modeWrench or "OFF"))
end

local function wrenchOtomatis(isi)
    if not (login and modeWrench) then return false end
    local netid = isi:match("embed_data|netID|(%d+)")
    local dialogName = isi:match("end_dialog|([^|]+)|")
    local saya = getLocal()
    if not (netid and dialogName) or (saya and tonumber(netid) == saya.netID) then return false end
    for tombol, label in isi:gmatch("add_button|([^|]*)|([^|]*)|") do
        local teks = label:gsub("`.", ""):lower()
        if teks:find(modeWrench, 1, true) and not teks:find("un" .. modeWrench, 1, true) then
            sendPacket(2, "action|dialog_return\ndialog_name|" .. dialogName .. "\nnetID|" .. netid .. "|\nbuttonClicked|" .. tombol)
            return true
        end
    end
    LogToConsole("[Proxy] Tombol " .. modeWrench .. " tidak ada di dialog ini")
    return false
end

local HOTKEY_ORDER = { "sp1", "sp2", "tp", "d1", "d2", "dt", "daw", "cd", "dd", "bd", "tax" }

local function simpanHotkeysDariDialog(pkt)
    for _, k in ipairs(HOTKEY_ORDER) do
        local v = pkt:match("\nhk_" .. k .. "|([^\n]*)")
        if v then
            v = v:gsub("|", ""):gsub("%s+", "")
            local norm = normalizeCmd(v)
            HOTKEYS[k] = (norm == "" or norm == "/") and DEFAULT_HOTKEYS[k] or norm
        end
    end
    local taxVal = pkt:match("\nhk_tax_pct|([^\n]*)")
    if taxVal then
        local angka = tonumber((taxVal:gsub(",", ".")))
        if angka and angka >= 0 and angka <= 100 then TAX = angka end
    end
    simpanPrefHost()
end

local function jalankanHotkeyLangsung(keyName)
    local alias = HOTKEYS[keyName] or DEFAULT_HOTKEYS[keyName] or ("/" .. keyName)
    if keyName == "sp1" then
        simpanPos(1)
    elseif keyName == "sp2" then
        simpanPos(2)
    elseif keyName == "tp" then
        if menghitung or sedangDrop then
            msg("Tunggu, proses /tp atau drop masih berjalan")
            return
        end
        menghitung = true
        pot = 0
        runAsync(function()
            local ok, err = pcall(function()
                local sebelum = isiWL()
                ambil(1)
                ambil(2)
                sleepMs(1500)
                pot = math.max(isiWL() - sebelum, 0)
                msg("Total terkumpul: " .. pot .. " WL")
            end)
            menghitung = false
            if not ok then msg("Error /tp: " .. tostring(err)) end
        end)
    elseif keyName == "d1" then
        if pot > 0 then dropTaxedSlot(1, pot) else msg("Belum ada taruhan. Klik TP / ketik " .. HOTKEYS.tp .. " dulu.") end
    elseif keyName == "d2" then
        if pot > 0 then dropTaxedSlot(2, pot) else msg("Belum ada taruhan. Klik TP / ketik " .. HOTKEYS.tp .. " dulu.") end
    elseif keyName == "dt" then
        if pot > 0 then dropTaxHere(pot) else msg("Belum ada taruhan. Klik TP / ketik " .. HOTKEYS.tp .. " dulu.") end
    elseif keyName == "daw" then
        dropSemua()
    elseif keyName == "cd" then
        local n = invCount(WL)
        if n > 0 then dropWLSmart(n, "CD", nil) else msg("WL inventory kosong.") end
    elseif keyName == "dd" then
        dropSatuanSmart(DL, "DL", "", "DD")
    elseif keyName == "bd" then
        dropSatuanSmart(BGL, "BGL", "", "BD")
    elseif keyName == "tax" then
        msg("Tax saat ini: " .. TAX .. "% (pakai " .. alias .. " <0-100> untuk ubah)")
    end
end

local function menuHotkeys()
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Hotkeys Menu|left|18|",
        "add_textbox|Klik tombol aksi untuk langsung jalan, atau edit alias lalu tekan Simpan.|left|",
        "add_smalltext|Save: `2" .. (worldSave or "-") .. "`` | Host: `2" .. (worldHost or "-") .. "`` | Pot: `2" .. tostring(pot) .. " WL`` | Tax: `2" .. tostring(TAX) .. "%``|left|",
        "add_button|run_setsave|`9Set Save``|noflags|0|0|",
        "add_button|run_save|`2Warp Save``|noflags|0|0|",
        "add_button|run_sethost|`9Set Host``|noflags|0|0|",
        "add_button|run_host|`2Warp Host``|noflags|0|0|",
        "add_button|run_hidden|`3Hidden: " .. (hiddenMode and "`2ON``" or "`4OFF``") .. "|noflags|0|0|",
        "add_spacer|small|",
        "add_text_input|hk_tax_pct|Tax %:|" .. tostring(TAX) .. "|10|",
    }
    for _, k in ipairs(HOTKEY_ORDER) do
        baris[#baris + 1] = "add_text_input|hk_" .. k .. "|" .. string.upper(k) .. ":|" .. (HOTKEYS[k] or "") .. "|24|"
        baris[#baris + 1] = "add_button|run_hk_" .. k .. "|`2Jalankan " .. string.upper(k) .. " (" .. (HOTKEYS[k] or "") .. ")``|noflags|0|0|"
    end
    baris[#baris + 1] = "add_spacer|small|"
    baris[#baris + 1] = "add_button|reset_hk|`4Reset Default``|noflags|0|0|"
    baris[#baris + 1] = "add_button|bk0|`9Kembali ke Menu``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_hotkeys|Tutup|Simpan|"
    baris[#baris + 1] = "add_quick_exit|"
    dialog(baris)
end

local function menuWorldMod()
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Wrench Options|left|32|",
        "add_spacer|small|",
        "add_button|wpull|Wrench Pull: " .. (modeWrench == "pull" and "`2ON``" or "`4OFF``") .. "|noflags|0|0|",
        "add_button|wban|Wrench Ban: " .. (modeWrench == "ban" and "`2ON``" or "`4OFF``") .. "|noflags|0|0|",
        "add_spacer|small|",
    }
    local saya = getLocal()
    local ada = false
    for _, p in pairs(getPlayersSafe()) do
        local pid = p and (p.netID or p.netid or p.net_id)
        local myId = saya and (saya.netID or saya.netid or saya.net_id)
        if pid and (not myId or pid ~= myId) then
            ada = true
            local pname = tostring(p.name or p.nick or "Player"):gsub("`.", "")
            baris[#baris + 1] = "add_button|wr" .. tostring(pid) .. "|`9Wrench: `w" .. pname .. "``|noflags|0|0|"
        end
    end
    if not ada then baris[#baris + 1] = "add_textbox|Tidak ada pemain lain di world ini.|left|" end
    baris[#baris + 1] = "add_spacer|small|"
    baris[#baris + 1] = "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_wmod|Tutup||"
    baris[#baris + 1] = "add_quick_exit|"
    dialog(baris)
end

local function menuLogs()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Logs Lock|left|1436|",
        "add_spacer|small|",
        "add_button|logdrop|`9Logs Drop Lock``|noflags|0|0|",
        "add_button|logcollect|`9Logs Collect Lock``|noflags|0|0|",
        "add_spacer|small|",
        "add_button|bk0|`2Back To Menu``|noflags|0|0|",
        "end_dialog|menu_logs|Close||",
        "add_quick_exit|"
    })
end

local showGems = false
local jumlahLock = {}
for _, id in ipairs({ WL, DL, BGL }) do jumlahLock[id] = growtopia.checkInventoryCount(id) end

local function cekCollectLock()
    for _, id in ipairs({ WL, DL, BGL }) do
        local skrg = growtopia.checkInventoryCount(id)
        local lama = jumlahLock[id] or 0
        if skrg > lama and login then
            catat(logCollect, "Collect `2+" .. (skrg - lama) .. "x `w" .. namaLock[id])
        end
        jumlahLock[id] = skrg
    end
end

local menunggu = false

local function onBreak(pkt)
    if type(pkt) ~= "table" or menunggu then return false end
    if not (login and pkt.type == 3 and pkt.value == 18) then return false end
    menunggu = true
    runThread(function()
        sleep(1000)
        cekCollectLock()
        menunggu = false
    end)
    return false
end

local pemukul = {}

local function onPaket(pkt)
    if type(pkt) == "table" and (pkt.type == 3 or pkt.type == 8) then
        pemukul[pkt.px .. ":" .. pkt.py] = pkt.netid
    end
    return false
end

-- [Diganti] Show Gems lama dihapus dan digantikan oleh ImGui Show Gems (/gems & /sg)

local function status(nyala)
    return nyala and "`2ON``" or "`4OFF``"
end

local showCollect = true
local gemsLama
local autoWl, autoBgl = false, false
local loopWl = false

local function mulaiAutoWl()
    if loopWl then return end
    loopWl = true
    runThread(function()
        while true do
            sleep(1000)
            if autoWl and login and growtopia.checkInventoryCount(WL) >= 100 then
                sendPacketRaw(false, { type = 10, value = WL })
            end
        end
    end)
end

local function tukarBgl(isi)
    if not (autoBgl and login and isi:find("end_dialog|telephone", 1, true)) then return false end
    local x = isi:match("embed_data|x|(%d+)")
    local y = isi:match("embed_data|y|(%d+)")
    if not (x and y) or growtopia.checkInventoryCount(DL) < 100 then return false end
    sendPacket(2, "action|dialog_return\ndialog_name|telephone\nnum|53785|\nx|" .. x .. "|\ny|" .. y .. "|\nbuttonClicked|bglconvert")
    LogToConsole("[Proxy] Tukar 100 DL ke BGL")
    return true
end

local debugVariant = false

local function onGems(var)
    if type(var) ~= "table" then return false end
    if autoHideDropUI and sedangDrop and var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
        if var.v2:find("drop_item") or var.v2:find("How many to drop") or (var.v2:find("drop") and (var.v2:find("242") or var.v2:find("1796") or var.v2:find("7188"))) then
            return true
        end
    end
    if hiddenMode and var.v1 == "OnNameChanged" then
        var.v2 = HIDDEN_TAG
        return false
    end
    if debugVariant and var.v1 then
        LogToConsole("[Debug] " .. tostring(var.v1) .. " | v2=" .. tostring(var.v2))
    end
    if var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
        return wrenchOtomatis(var.v2) or tukarBgl(var.v2)
    end
-- [Diganti] OnSetBux talkbubble digantikan oleh Bubble Gems (ondraw)
    return false
end

local function menuOpsi()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Options|left|242|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. status(autoMe) .. "|noflags|0|0|",
        "add_button|sg|Angka Gems: " .. status(angkaGemsEnabled) .. "|noflags|0|0|",
        "add_button|bgems|Bubble Gems: " .. status(bubbleGemsEnabled) .. "|noflags|0|0|",
        "add_button|aacc|Auto Access: " .. status(autoAccessEnabled) .. "|noflags|0|0|",
        "add_button|awl|Auto WL ke DL: " .. status(autoWl) .. "|noflags|0|0|",
        "add_button|abgl|Auto BGL Telephone: " .. status(autoBgl) .. "|noflags|0|0|",
        "add_button|hk_menu|`1Buka Hotkeys (Klik/Edit)``|noflags|0|0|",
        "end_dialog|menu_opsi|Close||",
        "add_quick_exit|"
    })
end

local function menuCommand()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|Faqq`1Proxy|left|1790|",
        "add_spacer|small|",
        "add_label_with_icon|small|`1Helper Commands|left|3802|",
        "add_smalltext|`9/setsave `1- setting world save|left|",
        "add_smalltext|`9/sethost `1- setting world host|left|",
        "add_smalltext|`9/save `1- go to save world|left|",
        "add_smalltext|`9/host `1- go to host world|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`1Host & Drop Commands|left|1796|",
        "add_smalltext|`9/sp1 `1- Set pos 1|left|",
        "add_smalltext|`9/sp2 `1- Set pos 2 |left|",
        "add_smalltext|`9/d1 `1- Drop room 1|left|",
        "add_smalltext|`9/d2 `1- Drop room 2|left|",
        "add_smalltext|`9/dt  `1- Drop use Tax |left|",
        "add_smalltext|`9/tax `1 Set Tax % |left|",
        "add_smalltext|`9/cd [ amount ] `1- costum drop|left|",
        "add_smalltext|`9/dd [ amount ] `1- drop DL|left|",
        "add_smalltext|`9/bd [ amount ] `1- drop BGL|left|",
        "add_smalltext|`9/daw [ amount ] `1- Drop all lock|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`1Another Command|left|32|",
        "add_smalltext|`9/hotkeys `1- edit/reset hotkeys|left|",
        "add_smalltext|`9/hidden [on|off] `1- mask names|left|",
        "add_smalltext|`9/Option `1- Open option menu|left|",
        "add_smalltext|`9/sg `1- Show Gems |left|",
        "add_smalltext|`9/gems `1- Cek semua gems |left|",
        "add_smalltext|`9/access `1- Auto Access (alias /acces) |left|",
        "add_smalltext|`9/ame `1- Auto /me message|left|",
        "add_spacer|small|",
        tombolDC,
        "add_button|bk0|Back Menu|noflags|0|0|",
        "end_dialog|menu_cmd|Tutup||",
        "add_quick_exit|"
    })
end

local function menu()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|Faqq`1Proxy ``|left|1790|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Proxy By `1FaqEvolve `0- `2Beta `9Edition|left|3802|",
        tombolDC,
        "add_spacer|small|",
        "text_scaling_string|SubsToIptxtxD",
        "add_button_with_icon|cmd|`2MainMenu``|staticGreenFrame|1790|",
        "add_button_with_icon|gscan|GrowScan``|staticGreenFrame|6016|",
        "add_button_with_icon|logs|Logs``|staticGreenFrame|1436|",
        "add_button_with_icon|wmod|Wrench``|staticGreenFrame|32|",
        "add_button_with_icon|opsi|Option``|staticGreenFrame|242|",
        "add_button_with_icon|hk|Hotkeys``|staticGreenFrame|18|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_spacer|small|",
        "end_dialog|menu_proxy|Close||",
        "add_quick_exit|"
    })
end

local function printHotkeys()
    local list = {}
    for _, k in ipairs(HOTKEY_ORDER) do
        table.insert(list, k .. "=" .. (HOTKEYS[k] or ""))
    end
    msg("Hotkeys: " .. table.concat(list, " | "))
    msg("Ubah: /hotkeys <aksi> <cmd_baru>  |  Reset: /hotkeys reset")
end

local function handleHotkeysCmd(arg)
    arg = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "" then
        menuHotkeys()
        printHotkeys()
        return
    end
    if arg:lower() == "reset" then
        for k, v in pairs(DEFAULT_HOTKEYS) do HOTKEYS[k] = v end
        simpanPrefHost()
        msg("Semua hotkey di-reset ke default.")
        return
    end
    local keyName, newCmd = arg:match("^(%S+)%s+(.+)$")
    keyName = tostring(keyName or ""):lower()
    if not DEFAULT_HOTKEYS[keyName] then
        msg("Aksi tidak dikenal. Pakai: sp1, sp2, tp, d1, d2, dt, daw, cd, dd, bd, tax")
        return
    end
    newCmd = normalizeCmd(newCmd:match("^%S+") or "")
    if newCmd == "" or newCmd == "/" then
        msg("Format: /hotkeys <aksi> <cmd_baru>")
        return
    end
    for k, v in pairs(HOTKEYS) do
        if k ~= keyName and v == newCmd then
            msg("Peringatan: " .. newCmd .. " sudah dipakai hotkey " .. k)
        end
    end
    HOTKEYS[keyName] = newCmd
    simpanPrefHost()
    msg("Hotkey " .. keyName .. " diubah menjadi " .. HOTKEYS[keyName])
end

local function extractCmdText(pkt)
    if type(pkt) ~= "string" then return nil end
    local teks = pkt:match("action|input%s*[\r\n]+|?text|([^\r\n]*)")
        or pkt:match("|?text|([^\r\n]+)")
        or pkt:match("^%s*(/%S.-)%s*$")
    if not teks then return nil end
    teks = teks:gsub("^%s+", ""):gsub("%s+$", "")
    if teks == "" then return nil end
    return teks
end




local function isInActiveWorld()
    if type(GetWorldName) ~= "function" then return true end
    local ok, w = pcall(GetWorldName)
    if not ok or type(w) ~= "string" then return false end
    w = w:gsub("^%s+", ""):gsub("%s+$", "")
    return w ~= "" and w:upper() ~= "EXIT" and w:upper() ~= "NONE"
end

local function resetWorldCache()
    if type(duniaGems) ~= "nil" then duniaGems = nil end
    if type(kenalGems) ~= "nil" then kenalGems = nil end
    if type(angkaFloating) == "table" then angkaFloating = {} end
    if type(pemukul) == "table" then pemukul = {} end
end
_G.resetWorldCache = resetWorldCache

local function onCommand(pktType, pkt)
    if not pkt then return false end

    if pkt:find("dialog_name|menu_key", 1, true) then
        local key = pkt:match("\nkey|([^\n]*)")
        runThread(function()
            if keyValid(key) then
                login = true
                gemsLama = (type(getGems) == "function" and (pcall(getGems) and getGems() or 0)) or 0
                local me = getLocal(); if me then sendVariant({ v1 = "OnTalkBubble", v2 = me.netID or me.netid, v3 = "`2Proxy Faqq Loader Run" }) end
                LogToConsole("`2Proxy Faqq Loader Run")
                mulaiOverlay()
                menu()
            else
                menuKey("`4Key salah atau GrowID tidak cocok.``")
            end
        end)
        return true
    end
    if pkt:find("dialog_name|menu_mod_quick", 1, true) and login then
        local klik = pkt:match("buttonClicked|([^|]+)")
        if klik == "bk0" then
            menu()
        elseif klik == "mm_hk_edit" then
            menuHotkeys()
        elseif klik and klik:match("^mm_(.+)$") then
            local act = klik:match("^mm_(.+)$")
            faqqRunModAction(act)
        end
        return true
    end
    if pkt:find("dialog_name|menu_proxy", 1, true) then
        if login and pkt:find("buttonClicked|opsi", 1, true) then menuOpsi()
        elseif login and pkt:find("buttonClicked|cmd", 1, true) then menuCommand()
        elseif login and pkt:find("buttonClicked|gscan", 1, true) then growscan()
        elseif login and pkt:find("buttonClicked|logs", 1, true) then menuLogs()
        elseif login and pkt:find("buttonClicked|hk", 1, true) then menuHotkeys()
        elseif login and pkt:find("buttonClicked|wmod", 1, true) then menuWorldMod() end
        return true
    end
    if pkt:find("dialog_name|menu_wmod", 1, true) and login then
        if pkt:find("buttonClicked|bk0", 1, true) then menu()
        elseif pkt:find("buttonClicked|wpull", 1, true) then gantiMode("pull"); menuWorldMod()
        elseif pkt:find("buttonClicked|wban", 1, true) then gantiMode("ban"); menuWorldMod()
        else
            local netid = pkt:match("buttonClicked|wr(%-?%d+)")
            if netid then wrenchPlayer(tonumber(netid)) end
        end
        return true
    end
    if pkt:find("dialog_name|menu_logs", 1, true) then
        if login and pkt:find("buttonClicked|logdrop", 1, true) then menuLog("LOGS DROP LOCK", logDrop, "bkL")
        elseif login and pkt:find("buttonClicked|logcollect", 1, true) then menuLog("LOGS COLLECT LOCK", logCollect, "bkL")
        elseif login and pkt:find("buttonClicked|bk0", 1, true) then menu() end
        return true
    end
    if pkt:find("dialog_name|menu_logdetail", 1, true) then
        if login and pkt:find("buttonClicked|bkL", 1, true) then menuLogs() end
        return true
    end
    if pkt:find("dialog_name|menu_cmd", 1, true) then
        if login and pkt:find("buttonClicked|bk0", 1, true) then menu() end
        return true
    end
    if pkt:find("dialog_name|menu_opsi", 1, true) then
        if login and pkt:find("buttonClicked|ame", 1, true) then autoMe = not autoMe; menuOpsi()
        elseif login and pkt:find("buttonClicked|sg", 1, true) then angkaGemsEnabled = not angkaGemsEnabled; showGems = angkaGemsEnabled; menuOpsi()
        elseif login and pkt:find("buttonClicked|bgems", 1, true) then bubbleGemsEnabled = not bubbleGemsEnabled; menuOpsi()
        elseif login and pkt:find("buttonClicked|aacc", 1, true) then autoAccessEnabled = not autoAccessEnabled; menuOpsi()
        elseif login and pkt:find("buttonClicked|awl", 1, true) then autoWl = not autoWl; mulaiAutoWl(); menuOpsi()
        elseif login and pkt:find("buttonClicked|abgl", 1, true) then autoBgl = not autoBgl; menuOpsi()
        elseif login and pkt:find("buttonClicked|hk_menu", 1, true) then menuHotkeys() end
        return true
    end
    if pkt:find("dialog_name|menu_scan", 1, true) then
        if login and pkt:find("buttonClicked|blok", 1, true) then hasilScan(false)
        elseif login and pkt:find("buttonClicked|float", 1, true) then hasilScan(true)
        elseif login and pkt:find("buttonClicked|kembali", 1, true) then growscan() end
        return true
    end
    if pkt:find("dialog_name|menu_hotkeys", 1, true) and login then
        simpanHotkeysDariDialog(pkt)
        local klik = pkt:match("buttonClicked|([^|]+)")
        if klik == "reset_hk" then
            for k, v in pairs(DEFAULT_HOTKEYS) do HOTKEYS[k] = v end
            simpanPrefHost()
            msg("Semua hotkey di-reset ke default.")
            menuHotkeys()
        elseif klik == "bk0" then
            menu()
        elseif klik == "run_setsave" then
            local w = GetWorldName()
            if not w or w == "" or w == "EXIT" then msg("Kamu belum masuk world")
            else worldSave = w; simpanPrefHost(); msg("World save diset ke: " .. worldSave) end
            menuHotkeys()
        elseif klik == "run_save" then
            if not worldSave or worldSave == "" then msg("World save belum diset.")
            else simpanWorld(); growtopia.warpTo(worldSave) end
        elseif klik == "run_sethost" then
            local w = GetWorldName()
            if not w or w == "" or w == "EXIT" then msg("Kamu belum masuk world")
            else worldHost = w; simpanPrefHost(); msg("World host diset ke: " .. worldHost) end
            menuHotkeys()
        elseif klik == "run_host" then
            if not worldHost or worldHost == "" then msg("World host belum diset.")
            else simpanWorld(); growtopia.warpTo(worldHost) end
        elseif klik == "run_hidden" then
            hiddenMode = not hiddenMode
            applyHiddenNames(hiddenMode)
            msg("Hidden Name: " .. (hiddenMode and "`2ON``" or "`4OFF``"))
            menuHotkeys()
        elseif klik and klik:match("^run_hk_(.+)$") then
            local k = klik:match("^run_hk_(.+)$")
            jalankanHotkeyLangsung(k)
        else
            msg("Hotkeys & Tax tersimpan (" .. TAX .. "%).")
        end
        return true
    end

    if pkt:find("action|quit_to_exit", 1, true) then
        simpanWorld()
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return false
    end
    if pkt:find("action|join_request", 1, true) then
        simpanWorld()
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return false
    end

    local teks = extractCmdText(pkt)
    if not teks then return false end

    if not login then
        if teks:lower() == "/proxy" then menuKey(); return true end
        if teks:sub(1, 1) == "/" and type(LogToConsole) == "function" then
            pcall(LogToConsole, "[`9Faqq`1Proxy`0] Belum login key. Ketik /proxy untuk aktivasi.")
        end
        return false
    end

    local lowTeks = teks:lower()
    if lowTeks == "/proxy" then menu(); return true end
    if lowTeks == "/modmenu" or lowTeks == "/mm" or lowTeks == "/hkbar" then menuModQuickBar(); return true end
    if lowTeks == "/debug" then
        debugVariant = not debugVariant
        LogToConsole("[`9Faqq`1Proxy`0] Debug variant " .. (debugVariant and "ON" or "OFF"))
        return true
    end
    if lowTeks == "/option" or lowTeks == "/options" then menuOpsi(); return true end
    if lowTeks == "/sg" then
        angkaGemsEnabled = not angkaGemsEnabled
        showGems = angkaGemsEnabled
        local me = getLocal()
        if me then sendVar({ v1 = "OnTalkBubble", v2 = me.netID or me.netid, v3 = angkaGemsEnabled and "`2Angka gems ON" or "`4Angka gems OFF" }) end
        return true
    end
    if lowTeks == "/gems" then
        tampilCekGems()
        return true
    end
    if lowTeks == "/access" or lowTeks == "/acces" then
        autoAccessEnabled = not autoAccessEnabled
        msg("Auto Access: " .. (autoAccessEnabled and "`2ON``" or "`4OFF``"))
        return true
    end
    if lowTeks == "/ame" then autoMe = not autoMe; LogToConsole("[`9Faqq`1Proxy`0] Auto /me " .. (autoMe and "ON" or "OFF")); return true end

    if autoMe and teks ~= "" and teks:sub(1, 1) ~= "/" then
        sendPacket(2, "action|input\n|text|/me " .. teks)
        return true
    end

    -- /hidden
    local hiddenArg = teks:match("^/hidden%s*(.-)%s*$")
    if hiddenArg ~= nil then
        if isCooldown("hidden") then return true end
        local sub = hiddenArg:lower()
        if sub == "on" then hiddenMode = true
        elseif sub == "off" then hiddenMode = false
        else hiddenMode = not hiddenMode end
        applyHiddenNames(hiddenMode)
        msg("Hidden Name: " .. (hiddenMode and "`2ON (" .. HIDDEN_TAG .. "`2)" or "`4OFF"))
        return true
    end

    -- /hotkeys
    local hkArg = teks:match("^/hotkeys%s*(.-)%s*$")
    if hkArg ~= nil then
        if isCooldown("hotkeys") then return true end
        handleHotkeysCmd(hkArg)
        return true
    end

    -- /setsave & /save
    if lowTeks == "/setsave" then
        local w = GetWorldName()
        if not w or w == "" or w == "EXIT" then
            msg("Kamu belum masuk world")
        else
            worldSave = w
            simpanPrefHost()
            msg("World save diset ke: " .. worldSave)
        end
        return true
    end
    if lowTeks == "/save" then
        if not worldSave or worldSave == "" then
            msg("World save belum diset. Pakai /setsave dulu.")
        else
            simpanWorld()
            growtopia.warpTo(worldSave)
        end
        return true
    end

    -- /sethost & /host
    if lowTeks == "/sethost" then
        local w = GetWorldName()
        if not w or w == "" or w == "EXIT" then
            msg("Kamu belum masuk world")
        else
            worldHost = w
            simpanPrefHost()
            msg("World host diset ke: " .. worldHost)
        end
        return true
    end
    if lowTeks == "/host" then
        if not worldHost or worldHost == "" then
            msg("World host belum diset. Pakai /sethost dulu.")
        else
            simpanWorld()
            growtopia.warpTo(worldHost)
        end
        return true
    end

    -- /daw
    if matchHotkey(teks, "daw") ~= nil then
        if isCooldown("daw") then return true end
        dropSemua()
        return true
    end

    -- /cd, /dd, /bd (logika baru)
    local cdArg = matchHotkey(teks, "cd")
    if cdArg ~= nil then
        if isCooldown("cd") then return true end
        local n = tonumber(cdArg)
        if not n or n <= 0 then log("`4Format: " .. HOTKEYS.cd .. " <wl>"); return true end
        if isiWL() < math.floor(n) then log("`4Saldo lock tidak cukup (" .. isiWL() .. " WL)."); return true end
        dropWLSmart(n, "CD", nil)
        return true
    end

    local ddArg = matchHotkey(teks, "dd")
    if ddArg ~= nil then
        if isCooldown("dd") then return true end
        dropSatuanSmart(DL, "DL", ddArg, "DD")
        return true
    end

    local bdArg = matchHotkey(teks, "bd")
    if bdArg ~= nil then
        if isCooldown("bd") then return true end
        dropSatuanSmart(BGL, "BGL", bdArg, "BD")
        return true
    end

    -- guard proses /tp /d1 /d2 /dt
    if (menghitung or sedangDrop) and (
        matchHotkey(teks, "tp") ~= nil or
        matchHotkey(teks, "d1") ~= nil or
        matchHotkey(teks, "d2") ~= nil or
        matchHotkey(teks, "dt") ~= nil
    ) then
        msg("Tunggu, proses /tp atau drop masih berjalan")
        return true
    end

    -- /tp
    if matchHotkey(teks, "tp") ~= nil then
        if isCooldown("tp") then return true end
        menghitung = true
        pot = 0
        runAsync(function()
            local ok, err = pcall(function()
                local sebelum = isiWL()
                ambil(1)
                ambil(2)
                sleepMs(1500)
                pot = math.max(isiWL() - sebelum, 0)
                msg("Total terkumpul: " .. pot .. " WL")
            end)
            menghitung = false
            if not ok then msg("Error /tp: " .. tostring(err)) end
        end)
        return true
    end

    -- /tax
    local taxArg = matchHotkey(teks, "tax")
    if taxArg ~= nil then
        if isCooldown("tax") then return true end
        if taxArg ~= "" then
            local angka = tonumber((taxArg:gsub(",", ".")))
            if not angka or angka < 0 or angka > 100 then
                msg("Tax harus angka 0 sampai 100")
                return true
            end
            TAX = angka
            simpanPrefHost()
        end
        msg("Tax set to: " .. TAX .. "%")
        return true
    end

    -- /sp1 & /sp2
    if matchHotkey(teks, "sp1") ~= nil then
        if isCooldown("sp1") then return true end
        simpanPos(1)
        return true
    end
    if matchHotkey(teks, "sp2") ~= nil then
        if isCooldown("sp2") then return true end
        simpanPos(2)
        return true
    end

    -- /d1, /d2, /dt
    local d1Arg = matchHotkey(teks, "d1")
    if d1Arg ~= nil then
        if isCooldown("d1") then return true end
        local jml = tonumber(d1Arg)
        if jml and jml > 0 then dropTaxedSlot(1, jml)
        elseif pot > 0 then dropTaxedSlot(1, pot)
        else msg("Belum ada taruhan. Ketik " .. HOTKEYS.tp .. " dulu.") end
        return true
    end

    local d2Arg = matchHotkey(teks, "d2")
    if d2Arg ~= nil then
        if isCooldown("d2") then return true end
        local jml = tonumber(d2Arg)
        if jml and jml > 0 then dropTaxedSlot(2, jml)
        elseif pot > 0 then dropTaxedSlot(2, pot)
        else msg("Belum ada taruhan. Ketik " .. HOTKEYS.tp .. " dulu.") end
        return true
    end

    local dtArg = matchHotkey(teks, "dt")
    if dtArg ~= nil then
        if isCooldown("dt") then return true end
        local jml = tonumber(dtArg)
        if jml and jml > 0 then dropTaxHere(jml)
        elseif pot > 0 then dropTaxHere(pot)
        else msg("Belum ada taruhan. Ketik " .. HOTKEYS.tp .. " dulu.") end
        return true
    end

    if lowTeks == "/res" or lowTeks == "/respawn" then
        sendPacket(2, "action|respawn")
        return true
    end

    local labelSave = teks:match("^/save%s+(%S+)$") or teks:match("^/setsave%s+(%S+)$")
    if labelSave then
        local w = GetWorldName()
        if not w or w == "" or w == "EXIT" then
            LogToConsole("[`9Faqq`1Proxy`0] Kamu belum masuk world")
        else
            bookmark[labelSave] = w
            LogToConsole("[`9Faqq`1Proxy`0] Tersimpan: " .. labelSave .. " -> " .. w)
        end
        return true
    end

    local labelGoto = teks:match("^/goto%s+(%S+)$")
    if labelGoto then
        local w = bookmark[labelGoto]
        if not w then
            LogToConsole("[`9Faqq`1Proxy`0] Bookmark '" .. labelGoto .. "' tidak ada")
        else
            simpanWorld()
            growtopia.warpTo(w)
        end
        return true
    end

    if lowTeks == "/gs" or lowTeks == "/growscan" then growscan(); return true end

    local world = teks:match("^/wp%s+(%w+)$")
    if lowTeks == "/back" then
        world = worldLama
        if not world then
            LogToConsole("[`9Faqq`1Proxy`0] Belum ada world sebelumnya")
            return true
        end
    end
    if world then
        simpanWorld()
        growtopia.warpTo(world)
        return true
    end
    return false
end

local function onCommandWrapper(a, b)
    local pktType, pkt
    if type(a) == "string" and b == nil then
        pktType, pkt = 2, a
    elseif type(a) == "table" and b == nil then
        pktType, pkt = 2, a.text or a.pkt or a.data
    else
        pktType, pkt = a, b
    end
    if type(pkt) ~= "string" then return false end

    local teks = extractCmdText(pkt)
    if teks and teks:lower() == "/proxy" then
        if not login then
            menuKey()
        else
            menu()
        end
        return true
    end

    local ok, res = pcall(onCommand, pktType, pkt)
    if ok then return res == true end
    if type(LogToConsole) == "function" then
        pcall(LogToConsole, "[`9Faqq`1Proxy`0] Error command: " .. tostring(res))
    end
    return false
end

local function registerHookSafe(fn, lowerName, upperName)
    local registered = false
    if type(addHook) == "function" then
        pcall(removeHook, lowerName)
        if pcall(addHook, fn, lowerName) then
            registered = true
        end
    end
    if type(AddHook) == "function" then
        pcall(AddHook, upperName, fn)
        pcall(AddHook, fn, upperName)
        registered = true
    end
    return registered
end


-- =========================================================
-- GrowLauncher ModMenu / Floating Quick-Bar Bridge (faqq)
-- =========================================================
local MODMENU_ITEMS = {
    { id = "sp1",    label = "Set SP1",          cmd = "/sp1",    desc = "Simpan posisi Room 1" },
    { id = "sp2",    label = "Set SP2",          cmd = "/sp2",    desc = "Simpan posisi Room 2" },
    { id = "tp",     label = "Take (/tp)",       cmd = "/tp",     desc = "Ambil lock Room 1 & 2" },
    { id = "d1",     label = "Bayar D1",         cmd = "/d1",     desc = "Drop tax Room 1" },
    { id = "d2",     label = "Bayar D2",         cmd = "/d2",     desc = "Drop tax Room 2" },
    { id = "dt",     label = "Bayar DT",         cmd = "/dt",     desc = "Drop tax di tempat" },
    { id = "daw",    label = "Drop Semua (/daw)",cmd = "/daw",    desc = "Drop semua lock" },
    { id = "cd10",   label = "CD 10 WL",         cmd = "/cd 10",  desc = "Custom drop 10 WL" },
    { id = "dd1",    label = "DD 1 DL",          cmd = "/dd 1",   desc = "Drop 1 DL" },
    { id = "bd1",    label = "BD 1 BGL",         cmd = "/bd 1",   desc = "Drop 1 BGL" },
    { id = "hidden", label = "Toggle Hidden",    cmd = "/hidden", desc = "Samarkan nama player" },
}

local function faqqRunModAction(actionId)
    local id = tostring(actionId or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if id == "set_sp1" or id == "setsp1" or id == "sp1" then
        jalankanHotkeyLangsung("sp1"); return true
    elseif id == "set_sp2" or id == "setsp2" or id == "sp2" then
        jalankanHotkeyLangsung("sp2"); return true
    elseif id == "take" or id == "take_tp" or id == "tp" then
        jalankanHotkeyLangsung("tp"); return true
    elseif id == "bayar_d1" or id == "bayard1" or id == "d1" then
        jalankanHotkeyLangsung("d1"); return true
    elseif id == "bayar_d2" or id == "bayard2" or id == "d2" then
        jalankanHotkeyLangsung("d2"); return true
    elseif id == "bayar_dt" or id == "bayardt" or id == "dt" then
        jalankanHotkeyLangsung("dt"); return true
    elseif id == "drop_semua" or id == "dropsemua" or id == "daw" then
        jalankanHotkeyLangsung("daw"); return true
    elseif id == "cd10" or id == "cd_10" then
        if isiWL() >= 10 then dropWLSmart(10, "CD", nil) else msg("Saldo lock kurang dari 10 WL.") end
        return true
    elseif id == "dd1" or id == "dd_1" then
        dropSatuanSmart(DL, "DL", "1", "DD"); return true
    elseif id == "bd1" or id == "bd_1" then
        dropSatuanSmart(BGL, "BGL", "1", "BD"); return true
    elseif id == "hidden" or id == "toggle_hidden" then
        hiddenMode = not hiddenMode
        applyHiddenNames(hiddenMode)
        msg("Hidden Name: " .. (hiddenMode and "`2ON``" or "`4OFF``"))
        return true
    end
    return false
end

local function menuModQuickBar()
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,175|",
        "set_border_color|46,204,113,255|",
        "add_label_with_icon|big|`2ModMenu Quick Hotkeys|left|18|",
        "add_smalltext|`9Pot: `2" .. tostring(pot) .. " WL`` | Tax: `2" .. tostring(TAX) .. "%`` | Save: `2" .. (worldSave or "-") .. "`` | Host: `2" .. (worldHost or "-") .. "``|left|",
        "add_spacer|small|",
    }
    for _, item in ipairs(MODMENU_ITEMS) do
        baris[#baris + 1] = "add_button|mm_" .. item.id .. "|`2" .. item.label .. " `7(" .. item.cmd .. ")``|noflags|0|0|"
    end
    baris[#baris + 1] = "add_spacer|small|"
    baris[#baris + 1] = "add_button|mm_hk_edit|`9Edit Hotkeys``|noflags|0|0|"
    baris[#baris + 1] = "add_button|bk0|`9Menu Utama``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_mod_quick|Tutup||"
    baris[#baris + 1] = "add_quick_exit|"
    dialog(baris)
end

-- Expose global bridge untuk launcher / mod menu callback
faqqModMenu = {
    items = MODMENU_ITEMS,
    run = faqqRunModAction,
    open = menuModQuickBar,
}
onModMenuClick = faqqRunModAction

pcall(function()
    if type(growtopia) == "table" then
        growtopia.faqqModMenu = faqqModMenu
        if type(growtopia.registerModMenu) == "function" then
            growtopia.registerModMenu("FaqqProxy", MODMENU_ITEMS, faqqRunModAction)
        elseif type(growtopia.setModMenuItems) == "function" then
            growtopia.setModMenuItems(MODMENU_ITEMS)
        end
    end
end)


-- =========================================================
-- Fitur Tambahan: Bubble Gems, ImGui Show Gems, Auto Access, Prefix Console
-- =========================================================
local bubbleGemsEnabled = true
local angkaGemsEnabled = true
local autoAccessEnabled = true
local prefixConsoleEnabled = true

-- [1] Bubble Gems (ondraw -> chat +X Gems anti-spam)
local BUBBLE_JEDA_MS = 500
local BUBBLE_COOLDOWN_MS = 5000
local gemsTerakhir = (type(getGems) == "function" and (pcall(getGems) and getGems() or 0)) or 0
local gemsTerkumpul = 0
local waktuAmbilGems = 0
local waktuKirimBubble = 0

local function cekBubbleGems()
    if not (login and bubbleGemsEnabled and isInActiveWorld()) then return end
    if type(getGems) ~= "function" then return end
    local okG, gVal = pcall(getGems)
    local sekarang = (okG and tonumber(gVal)) or 0
    local now = getTimeSafe()
    if login then
        for _, id in ipairs({ WL, DL, BGL }) do
            local skrg = invCount(id)
            local lama = jumlahLock[id] or 0
            if skrg > lama then
                catat(logCollect, "Take `2+" .. (skrg - lama) .. "x `w" .. namaLock[id], namaSaya())
            end
            jumlahLock[id] = skrg
        end
    end
    if sekarang > gemsTerakhir then
        gemsTerkumpul = gemsTerkumpul + (sekarang - gemsTerakhir)
        waktuAmbilGems = now
    end
    gemsTerakhir = sekarang
    if gemsTerkumpul > 0 and (now - waktuAmbilGems) >= BUBBLE_JEDA_MS and (now - waktuKirimBubble) >= BUBBLE_COOLDOWN_MS then
        if type(growtopia) == "table" and type(growtopia.sendChat) == "function" then
            pcall(growtopia.sendChat, "+" .. math.floor(gemsTerkumpul) .. " Gems")
        end
        waktuKirimBubble = now
        gemsTerkumpul = 0
    end
end

-- [2] ImGui Show Gems + /gems + /sg
local angkaFloating = {}
local LEBAR_LAYAR, TINGGI_LAYAR
local SKALA_720, GESER_X_720, GESER_Y_720 = 2.4, 0, -20
local UKURAN_ANGKA = 2.2
local LEBAR_WORLD = 3200
local DURASI_ANGKA, MASUK_ANGKA, KELUAR_ANGKA = 1500, 250, 400
local kenalGems, duniaGems, scanGemsTerakhir, masukDuniaGems = nil, nil, 0, 0
local frameUkurGems = 0
local gagalGambarGems = false

local function pantauGemsImGui()
    local now = getTimeSafe()
    if now - scanGemsTerakhir < 100 then return end
    scanGemsTerakhir = now

    if not isInActiveWorld() then
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return
    end
    local okW, nama = pcall(GetWorldName)
    nama = (okW and type(nama) == "string") and nama or ""
    if nama ~= duniaGems then
        duniaGems, kenalGems, angkaFloating, masukDuniaGems = nama, nil, {}, now
    end

    local sekarang, baru = {}, {}
    local objs = {}
    if type(getObjectList) == "function" then
        local okO, resO = pcall(getObjectList)
        if okO and type(resO) == "table" then objs = resO end
    end
    for _, obj in pairs(objs) do
        if type(obj) == "table" and obj.itemid == 112 and type(obj.pos) == "table" then
            sekarang[obj.id] = obj.amount
            if kenalGems and not kenalGems[obj.id] then
                local tx = math.floor((obj.pos.x + 10) / 32)
                local ty = math.floor((obj.pos.y + 10) / 32)
                local key = tx .. ":" .. ty
                local g = baru[key] or { total = 0, n = 0, sx = 0, sy = 0 }
                g.total, g.n = g.total + obj.amount, g.n + 1
                g.sx, g.sy = g.sx + obj.pos.x + 10, g.sy + obj.pos.y + 10
                baru[key] = g
            end
        end
    end
    kenalGems = sekarang

    if not angkaGemsEnabled or (now - masukDuniaGems) < 3000 then return end
    for key, g in pairs(baru) do
        local total, mulai = g.total, now
        local lama = angkaFloating[key]
        if lama and (now - lama.mulai) < 500 then
            total, mulai = total + (tonumber(lama.teks) or 0), lama.mulai
        end
        angkaFloating[key] = { wx = g.sx / g.n, wy = g.sy / g.n, teks = tostring(total), mulai = mulai }
    end
end

local function ukurLayarGems()
    if type(ImGui) ~= "table" then return end
    local F = ImGui.WindowFlags
    ImGui.SetNextWindowPos(ImVec2(100000, 100000), ImGui.Cond.Once)
    ImGui.Begin("ukur_layar", true, F.NoDecoration + F.NoBackground + F.NoInputs)
    local x, y = ImGui.GetWindowPos()
    ImGui.End()
    if type(x) ~= "number" then x, y = x.x, x.y end

    frameUkurGems = frameUkurGems + 1
    if frameUkurGems < 3 then return end
    if x > 400 and x < 8000 and y > 200 and y < 5000 then
        LEBAR_LAYAR, TINGGI_LAYAR = x + 19, y + 19
    elseif frameUkurGems > 30 then
        LEBAR_LAYAR, TINGGI_LAYAR = 1600, 720
    end
end

local function gambarGemsImGui()
    if not login or type(ImGui) ~= "table" then return end
    if not isInActiveWorld() then
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return
    end
    pantauGemsImGui()
    if not TINGGI_LAYAR then ukurLayarGems(); return end
    local okMe, me = pcall(getLocal)
    if not okMe or not me or type(me.pos) ~= "table" then return end
    local r = TINGGI_LAYAR / 720
    local SKALA, GESER_X, GESER_Y = SKALA_720 * r, GESER_X_720 * r, GESER_Y_720 * r
    local F = ImGui.WindowFlags
    local flags = F.NoDecoration + F.AlwaysAutoResize + F.NoBackground + F.NoInputs
    local separuh = LEBAR_LAYAR / 2 / SKALA
    local kamX = math.max(separuh, math.min(me.pos.x + 10, LEBAR_WORLD - separuh))
    local now = getTimeSafe()

    if not isInActiveWorld() then
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return
    end
    for key, a in pairs(angkaFloating) do
        if (not angkaGemsEnabled and not a.durasi) or (now - a.mulai) > (a.durasi or DURASI_ANGKA) then
            angkaFloating[key] = nil
        else
            local x = LEBAR_LAYAR / 2 + (a.wx - kamX) * SKALA + GESER_X
            local y = TINGGI_LAYAR / 2 + (a.wy - (me.pos.y + 15)) * SKALA + GESER_Y
            local umur = now - a.mulai
            local alpha, naik, besar = 1, 0, UKURAN_ANGKA
            if umur < MASUK_ANGKA then
                local t = umur / MASUK_ANGKA
                alpha = t
                naik = -30 * r * (1 - t) * (1 - t)
                besar = UKURAN_ANGKA * (0.5 + 0.5 * t + math.sin(t * math.pi) * 0.25)
            elseif umur > (a.durasi or DURASI_ANGKA) - KELUAR_ANGKA then
                local t = (umur - ((a.durasi or DURASI_ANGKA) - KELUAR_ANGKA)) / KELUAR_ANGKA
                alpha = math.max(0, 1 - t)
                naik = 40 * r * t * t
            end
            local lapis = {
                { "bayang_", 3 * r, ImVec4(0, 0, 0, alpha * 0.7) },
                { "gems_",   0,     ImVec4(1, 0, 1, alpha) },
            }
            for _, l in ipairs(lapis) do
                ImGui.SetNextWindowPos(ImVec2(x + l[2], y - naik + l[2]), 0, ImVec2(0.5, 0.5))
                ImGui.Begin(l[1] .. key, true, flags)
                ImGui.SetWindowFontScale(besar * r)
                ImGui.TextColored(l[3], a.teks)
                ImGui.End()
            end
        end
    end
end

local function gambarGemsAman()
    if gagalGambarGems then return end
    local ok, err = pcall(gambarGemsImGui)
    if not ok then
        gagalGambarGems = true
        msg("`4Gagal gambar angka: " .. tostring(err))
    end
end

function tampilCekGems()
    if not isInActiveWorld() then return end
    local tile = {}
    local objs = {}
    if type(getObjectList) == "function" then
        local okO, resO = pcall(getObjectList)
        if okO and type(resO) == "table" then objs = resO end
    end
    for _, obj in pairs(objs) do
        if type(obj) == "table" and obj.itemid == 112 and type(obj.pos) == "table" then
            local tx = math.floor((obj.pos.x + 10) / 32)
            local ty = math.floor((obj.pos.y + 10) / 32)
            local key = "cek" .. tx .. ":" .. ty
            local g = tile[key] or { total = 0, n = 0, sx = 0, sy = 0 }
            g.total, g.n = g.total + obj.amount, g.n + 1
            g.sx, g.sy = g.sx + obj.pos.x + 10, g.sy + obj.pos.y + 10
            tile[key] = g
        end
    end
    local now = getTimeSafe()
    for key, g in pairs(tile) do
        angkaFloating[key] = { wx = g.sx / g.n, wy = g.sy / g.n, teks = tostring(g.total), mulai = now, durasi = 4000 }
    end
end

-- [3] Auto Access + [4] Prefix Console (digabung ke OnVariant)
local ACCESS_WAIT_MS = 0
local CONSOLE_PREFIX = "`o[ `1Https://linktr.ee/FaqqProxy `o] "

local function onExtraVariant(var)
    if type(var) ~= "table" then return false end
    if var.v1 == "OnRequestWorldSelectMenu" then
        if type(resetWorldCache) == "function" then pcall(resetWorldCache) end
        return false
    end

    if autoAccessEnabled and var.v1 == "OnConsoleMessage" then
        local teks = tostring(var.v2 or "")
        if teks:find("wants to add you to") and teks:find("Wrench yourself to accept") and not teks:find("CP:") then
            ACCESS_WAIT_MS = getTimeSafe()
            runAsync(function()
                sleepMs(500)
                local me = getLocal()
                if me then
                    sendPkt(2, "action|wrench\n|netid|" .. tostring(me.netID or me.netid))
                end
            end)
        end
    elseif autoAccessEnabled and var.v1 == "OnDialogRequest" and (getTimeSafe() - ACCESS_WAIT_MS < 5000) then
        local d = tostring(var.v2 or "")
        local me = getLocal()
        if d:find("acceptlock") and me then
            sendPkt(2, "action|dialog_return\ndialog_name|popup\nnetID|" .. tostring(me.netID or me.netid) .. "\nbuttonClicked|acceptlock\n")
            return true
        end
        if d:find("acceptaccess") then
            sendPkt(2, "action|dialog_return\ndialog_name|acceptaccess\n")
            ACCESS_WAIT_MS = 0
            msg("`2[Auto Access] Access diterima")
            return true
        end
    end

    if var.v1 == "OnConsoleMessage" and login then
        local raw = tostring(var.v2 or ""):gsub("`.", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local function isLockItem(itemStr)
            local low = tostring(itemStr or ""):lower()
            return low:find("world lock", 1, true)
                or low:find("diamond lock", 1, true)
                or low:find("blue gem lock", 1, true)
                or low:match("%f[%a]wls?%f[%A]")
                or low:match("%f[%a]dls?%f[%A]")
                or low:match("%f[%a]bgls?%f[%A]")
        end
        local function normLockName(itemStr)
            local low = tostring(itemStr or ""):lower()
            if low:find("blue gem lock", 1, true) or low:match("%f[%a]bgls?%f[%A]") then return "Blue Gem Lock" end
            if low:find("diamond lock", 1, true) or low:match("%f[%a]dls?%f[%A]") then return "Diamond Lock" end
            if low:find("world lock", 1, true) or low:match("%f[%a]wls?%f[%A]") then return "World Lock" end
            return itemStr:gsub("%.$", "")
        end

        local dName, dQty, dItem = raw:match("^([%w_%.%-]+)%s+dropped%s+(%d+)%s+(.+)$")
        if dName and dQty and dItem and isLockItem(dItem) then
            catat(logDrop, "Drop `2" .. dQty .. "x `w" .. normLockName(dItem), dName)
        end

        local cName, cQty, cItem =
            raw:match("^([%w_%.%-]+)%s+collected%s+(%d+)%s+(.+)$")
            or raw:match("^([%w_%.%-]+)%s+picked%s+up%s+(%d+)%s+(.+)$")
            or raw:match("^([%w_%.%-]+)%s+received%s+(%d+)%s+(.+)$")
            or raw:match("^([%w_%.%-]+)%s+took%s+(%d+)%s+(.+)$")
        if cName and cQty and cItem and isLockItem(cItem) then
            catat(logCollect, "Take `2+" .. cQty .. "x `w" .. normLockName(cItem), cName)
        else
            local qtyOnly, itemOnly =
                raw:match("^Collected%s+(%d+)%s+(.+)$")
                or raw:match("^Picked%s+up%s+(%d+)%s+(.+)$")
                or raw:match("^You%s+collected%s+(%d+)%s+(.+)$")
            if qtyOnly and itemOnly and isLockItem(itemOnly) then
                catat(logCollect, "Take `2+" .. qtyOnly .. "x `w" .. normLockName(itemOnly), namaSaya())
            end
        end
    end

    if var.v1 == "OnConsoleMessage" then
        prefixConsoleEnabled = true
        local isiMsg = tostring(var.v2 or "")
        -- Hapus token [ value ] liar jika ada
        isiMsg = isiMsg:gsub("%[ ?value ?%]%s*", "")
        if not isiMsg:find("linktr.ee/FaqqProxy", 1, true) and not isiMsg:find("%[ Faqq`9Proxy`0 %]", 1, true) and not isiMsg:find("%[FaqqProxy%]", 1, true) then
            local tag, isi = isiMsg:match("^(CP:.-CT:%[.-%]_)(.*)$")
            var.v2 = tag and (tag .. CONSOLE_PREFIX .. isi) or (CONSOLE_PREFIX .. isiMsg)
        else
            var.v2 = isiMsg
        end
    end

    return false
end

local origOnGems = onGems
onGems = function(var)
    if onExtraVariant(var) then return true end
    return origOnGems(var)
end

registerHookSafe(cekBubbleGems, "ondraw", "OnDraw")
registerHookSafe(gambarGemsAman, "ondrawimgui", "OnDrawImGui")
if type(applyHook) == "function" then pcall(applyHook) end

registerHookSafe(onCommandWrapper, "onsendpacket", "OnSendPacket")
registerHookSafe(onBreak, "onsendpacketraw", "OnSendPacketRaw")
registerHookSafe(onPaket, "ongamepacket", "OnGamePacket")
registerHookSafe(onGems, "onvariant", "OnVariant")

local function tampilkanBalance()
    local wl = growtopia.checkInventoryCount(WL) or 0
    local dl = growtopia.checkInventoryCount(DL) or 0
    local bgl = growtopia.checkInventoryCount(BGL) or 0
    local total = wl + dl * 100 + bgl * 10000
    LogToConsole("[`9Faqq`1Proxy`0] `2Balance kamu:`0 " .. wl .. "`9 WL, `0" .. dl .. "` eDL, `0" .. bgl .. " `qBGL (`2" .. total .. " LOCK`)")
end


-- ===== Tombol di mod menu (GrowLauncher UserInterface / onvalue) =====
local function initHostModMenu()
    if type(UserInterface) ~= "table" or type(UserInterface.new) ~= "function" then
        return
    end
    local ok, err = pcall(function()
        local ui = UserInterface.new("Posisi Host", "Star")
        ui:addButton("Set SP1", "ph_sp1")
        ui:addButton("Set SP2", "ph_sp2")
        ui:addButton("Take (/tp)", "ph_tp")
        ui:addButton("Bayar D1", "ph_d1")
        ui:addButton("Bayar D2", "ph_d2")
        ui:addButton("Drop Tax (/dt)", "ph_dt")
        ui:addButton("Drop Semua (/daw)", "ph_daw")
        ui:addInputString("Tax %", tostring(TAX), "Tax", "contoh 2,5", "Edit", "ph_tax")

        if type(addCategory) == "function" then
            addCategory("Host", "Star")
        end
        if type(addIntoModule) == "function" then
            addIntoModule(ui:generateJSON(), "Host")
        end
    end)
    if not ok and type(LogToConsole) == "function" then
        pcall(LogToConsole, "[`9Faqq`1Proxy`0] ModMenu UI skip/err: " .. tostring(err))
    end
end

if type(addHook) == "function" then
    pcall(addHook, function(valType, name, value)
        if type(name) ~= "string" then return end
        local cmd = name:match("^ph_(%w+)$")
        if not cmd then return end
        if cmd == "tax" then
            local raw = tostring(value or ""):gsub(",", "."):gsub("[^%d%.]", "")
            local angka = tonumber(raw)
            if angka and angka >= 0 and angka <= 100 then
                TAX = angka
                simpanPrefHost()
                msg("Tax set to: " .. TAX .. "%")
            else
                msg("Tax harus angka 0 sampai 100")
            end
            return
        end
        if not login then
            msg("Login key dulu pakai /proxy.")
            return
        end
        if cmd == "sp1" then
            if not isCooldown("sp1") then simpanPos(1) end
        elseif cmd == "sp2" then
            if not isCooldown("sp2") then simpanPos(2) end
        elseif cmd == "tp" then
            if not isCooldown("tp") then jalankanHotkeyLangsung("tp") end
        elseif cmd == "d1" then
            if not isCooldown("d1") then jalankanHotkeyLangsung("d1") end
        elseif cmd == "d2" then
            if not isCooldown("d2") then jalankanHotkeyLangsung("d2") end
        elseif cmd == "dt" then
            if not isCooldown("dt") then jalankanHotkeyLangsung("dt") end
        elseif cmd == "daw" then
            if not isCooldown("daw") then dropSemua() end
        end
    end, "onvalue")
end

pcall(initHostModMenu)

pcall(tampilkanBalance)
sendVar({ v1 = "OnTextOverlay", v2 = OVERLAY_TEKS })
pcall(menuKey)
if type(LogToConsole) == "function" then
    pcall(LogToConsole, "[`9Faqq`1Proxy`0] Loader siap. Ketik /proxy untuk membuka menu.")
end

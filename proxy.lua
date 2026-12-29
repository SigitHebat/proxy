-- link RAW keys.txt
local KEYS_URL = "https://raw.githubusercontent.com/SigitHebat/proxy/main/keys.txt"

-- ganti dengan link invite Discord milikmu
local DISCORD = "https://discord.gg/288duph7S"
local PROMO_TEXT = "proxy made by faqq join discord"
local PROMO_INTERVAL_MENIT = 3 -- ubah ke 5 atau 10 (menit)

local login = false

local WL, DL, BGL = 242, 1796, 7188

-- TEMA PANEL HIJAU
local PANEL_THEME = {
    bg = "set_bg_color|10|28|18|235|",
    border = "set_border_color|46|204|113|255|",
    line = "`2────────────────────────``",
}

-- nama tanpa kode warna dan gelar Dr.
local function namaSaya()
    local saya = getLocal()
    if not saya then return "" end
    local nama = saya.name:gsub("`.", ""):gsub("^Dr%.", "")
    return (nama:match("%w+") or ""):lower()
end

local function keyValid(key)
    local res = fetch(KEYS_URL .. "?t=" .. tostring(getTime()))
    if type(res) == "table" then res = res.content or res.body end
    if type(res) ~= "string" or type(key) ~= "string" or key == "" then return false end
    for baris in res:gmatch("[^\r\n]+") do
        -- format: KEY:growid:discordid
        local k, growid = baris:match("^([^:]+):([^:]*)")
        if k == key and growid ~= "" and growid:lower() == namaSaya() then return true end
    end
    return false
end

local function overlay(teks)
    local ok = pcall(sendVariant, { v1 = "OnTextOverlay", v2 = tostring(teks) })
    if not ok and growtopia and type(growtopia.sendVariant) == "function" then
        pcall(growtopia.sendVariant, { v1 = "OnTextOverlay", v2 = tostring(teks) })
    end
end

local function balon(teks)
    local saya = getLocal()
    if saya then
        sendVariant({ v1 = "OnTalkBubble", v2 = saya.netID, v3 = teks })
    end
end

local function cukup(id, jumlah)
    if growtopia.checkInventoryCount(id) >= jumlah then return true end
    LogToConsole("[Proxy] " .. growtopia.getItemName(id) .. " tidak cukup")
    return false
end

local function drop(daftar)
    -- cek semua dulu, supaya tidak drop setengah
    for _, d in ipairs(daftar) do
        if d[2] > 0 and not cukup(d[1], d[2]) then return end
    end
    runThread(function()
        for _, d in ipairs(daftar) do
            if d[2] > 0 then
                growtopia.confirmDropItem(d[1], d[2])
                sleep(700)
            end
        end
    end)
end

local function pecahLock(total)
    total = math.max(0, math.floor(tonumber(total) or 0))
    return total // 10000, (total % 10000) // 100, total % 100
end

local function totalLockInv()
    local ok, inv = pcall(getInventory)
    if ok and type(inv) == "table" then
        local wl, dl, bgl = 0, 0, 0
        for _, it in pairs(inv) do
            local id = tonumber(it.id)
            local amt = tonumber(it.amount or it.count) or 0
            if id == WL then wl = wl + amt
            elseif id == DL then dl = dl + amt
            elseif id == BGL then bgl = bgl + amt end
        end
        if (wl + dl + bgl) > 0 then
            return wl + (dl * 100) + (bgl * 10000)
        end
    end
    local c = growtopia.checkInventoryCount
    return c(WL) + (c(DL) * 100) + (c(BGL) * 10000)
end

-- ==========================================
-- STATE POSISI, TAX & HASIL /tp (TANPA PINDAH)
-- ==========================================
local pos1, pos2 = nil, nil
local taxPersen = 5
local taken1, taken2, takenTotal = 0, 0, 0

local function posisiTile()
    local saya = getLocal()
    if not saya then return nil, nil end
    local p = saya.pos or saya
    local x = p.x or saya.posX
    local y = p.y or saya.posY
    if not x or not y then return nil, nil end
    if x > 200 then x = math.floor((x + 10) / 32) else x = math.floor(x) end
    if y > 200 then y = math.floor((y + 15) / 32) else y = math.floor(y) end
    return x, y
end

local function ambilDiTitik(titik)
    if not titik then return 0 end
    local sebelum = totalLockInv()
    local diambil = false

    -- Coba ambil langsung dari objectList di sekitar tile tanpa menggerakkan karakter
    if type(getObjectList) == "function" then
        local ok, objs = pcall(getObjectList)
        if ok and type(objs) == "table" then
            for _, o in pairs(objs) do
                if o and o.pos and (o.itemid == WL or o.itemid == DL or o.itemid == BGL) then
                    local ox = math.floor((o.pos.x + 10) / 32)
                    local oy = math.floor((o.pos.y + 10) / 32)
                    if math.abs(ox - titik.x) <= 2 and math.abs(oy - titik.y) <= 2 then
                        local pkt = {
                            type = 11,
                            value = o.oid or o.id or 0,
                            posX = o.pos.x,
                            posY = o.pos.y,
                        }
                        if type(sendPacketRaw) == "function" then
                            pcall(sendPacketRaw, false, pkt)
                            diambil = true
                        end
                    end
                end
            end
        end
    end

    -- Fallback collect tanpa findPath agar karakter tidak ikut pindah
    if not diambil then
        if type(collect) == "function" then
            pcall(collect, 3)
        elseif type(Collect) == "function" then
            pcall(Collect, 3)
        elseif growtopia and type(growtopia.collect) == "function" then
            pcall(growtopia.collect)
        end
    end

    sleep(450)
    return math.max(0, totalLockInv() - sebelum)
end

local function potongTax(jumlah)
    jumlah = math.max(0, math.floor(tonumber(jumlah) or 0))
    local cut = math.floor(jumlah * (taxPersen / 100))
    return jumlah - cut, cut
end

local function takeSemuaPos()
    if not pos1 and not pos2 then
        LogToConsole("[Proxy] Set dulu /sp1 dan /sp2")
        overlay("`4Set dulu /sp1 dan /sp2``")
        return
    end
    runThread(function()
        taken1 = pos1 and ambilDiTitik(pos1) or 0
        taken2 = pos2 and ambilDiTitik(pos2) or 0
        takenTotal = taken1 + taken2
        local bersih, cut = potongTax(takenTotal)
        local teks = string.format(
            "[ TAX %d%% ] Taken %d WL (P1:%d P2:%d) | Keep %d WL | [ PAY ] %d WL",
            taxPersen, takenTotal, taken1, taken2, cut, bersih
        )
        LogToConsole("[Proxy] " .. teks)
        overlay("`2" .. teks .. "``")
    end)
end

local function dropSlotTax(slot, jumlahOverride)
    local titik = (slot == 1) and pos1 or pos2
    if not titik then
        LogToConsole("[Proxy] pos " .. slot .. " belum di-set. Pakai /sp" .. slot)
        overlay("`4Pos " .. slot .. " belum diset``")
        return
    end
    local dasar = tonumber(jumlahOverride)
    if not dasar or dasar <= 0 then
        dasar = (slot == 1) and taken1 or taken2
        if dasar <= 0 then dasar = takenTotal end
    end
    dasar = math.max(0, math.floor(dasar))
    if dasar <= 0 then
        LogToConsole("[Proxy] Belum ada lock hasil /tp untuk w" .. slot .. " (atau pakai /w" .. slot .. " JUMLAH)")
        overlay("`4Belum ada hasil /tp untuk w" .. slot .. "``")
        return
    end

    local bersih, cut = potongTax(dasar)
    local b, d, w = pecahLock(bersih)

    runThread(function()
        local info = string.format("[ TAX %d%% ] Taken %d WL | Keep %d WL\n[ PAY ] %d WL", taxPersen, dasar, cut, bersih)
        overlay("`2" .. info .. "``")
        LogToConsole(string.format("[Proxy] w%d: %d WL (Tax %d%%: -%d) -> Drop %d BGL, %d DL, %d WL", slot, dasar, taxPersen, cut, b, d, w))
        drop({ {BGL, b}, {DL, d}, {WL, w} })
    end)
end

-- ==========================================
-- OVERLAY OTOMATIS (5 / 10 MENIT, TANPA COMMAND)
-- ==========================================
local promoTimerStarted = false

local function mulaiTimerPromo()
    if promoTimerStarted then return end
    promoTimerStarted = true
    runThread(function()
        while true do
            local intervalMs = math.max(1, tonumber(PROMO_INTERVAL_MENIT) or 5) * 60 * 1000
            sleep(intervalMs)
            overlay("`2" .. PROMO_TEXT .. "``")
            LogToConsole("[Proxy] " .. PROMO_TEXT .. " [" .. DISCORD .. "]")
        end
    end)
end

local autoMe = false

local function dialog(baris)
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local tombolDC = "add_url_button|dc|`2https://discord.gg/288duph7S``|noflags|" .. DISCORD .. "|Buka Discord?|0|0|"

local function menuKey(pesan)
    dialog({
        "set_default_color|`w",
        PANEL_THEME.bg,
        PANEL_THEME.border,
        "add_label_with_icon|big|`2FAQQ PROXY LOGIN``|left|7188|",
        "add_textbox|" .. PANEL_THEME.line .. "|left|",
        "add_spacer|small|",
        "add_textbox|" .. (pesan or "`wMasukkan key kamu untuk lanjut.``") .. "|left|",
        "add_text_input|key|`2Key:``||30|",
        "add_spacer|small|",
        tombolDC,
        "add_spacer|small|",
        "end_dialog|menu_key|Tutup|`2Masuk``|",
        "add_quick_exit|"
    })
end

local worldLama

local function simpanWorld()
    local w = GetWorldName()
    if w and w ~= "" and w ~= "EXIT" then worldLama = w end
end

local function daftarItem(baris, judul, jumlah)
    local urut = {}
    for id, n in pairs(jumlah) do urut[#urut + 1] = { id, n } end
    table.sort(urut, function(a, b) return a[2] > b[2] end)
    baris[#baris + 1] = "add_label|small|`2" .. judul .. "``|left|"
    for _, d in ipairs(urut) do
        baris[#baris + 1] = "add_label_with_icon|small|" .. growtopia.getItemName(d[1]) .. " : `2" .. d[2] .. "``|left|" .. d[1] .. "|"
    end
    baris[#baris + 1] = "add_spacer|small|"
end

local function growscan()
    growtopia.sendDialog(table.concat({
        "set_default_color|`w",
        PANEL_THEME.bg,
        PANEL_THEME.border,
        "add_label_with_icon|big|`2GROWSCAN``|left|6016|",
        "add_textbox|" .. PANEL_THEME.line .. "|left|",
        "add_spacer|small|",
        "add_button|blok|`2World Blocks``|noflags|0|0|",
        "add_button|float|`2Floating Items``|noflags|0|0|",
        "add_spacer|small|",
        "end_dialog|menu_scan|Tutup||",
        "add_quick_exit|"
    }, "\n"))
end

local function hasilScan(floating)
    local baris = {
        "set_default_color|`w",
        PANEL_THEME.bg,
        PANEL_THEME.border,
    }
    if floating then
        local jatuh = {}
        for _, o in pairs(getObjectList()) do
            jatuh[o.itemid] = (jatuh[o.itemid] or 0) + o.amount
        end
        baris[#baris + 1] = "add_label|big|`2FLOATING ITEMS``|left|"
        baris[#baris + 1] = "add_textbox|" .. PANEL_THEME.line .. "|left|"
        daftarItem(baris, "Item jatuh", jatuh)
    else
        local blok, bg = {}, {}
        for _, t in pairs(getTiles()) do
            if t.fg > 0 then blok[t.fg] = (blok[t.fg] or 0) + 1 end
            if t.bg > 0 then bg[t.bg] = (bg[t.bg] or 0) + 1 end
        end
        baris[#baris + 1] = "add_label|big|`2WORLD BLOCKS``|left|"
        baris[#baris + 1] = "add_textbox|" .. PANEL_THEME.line .. "|left|"
        daftarItem(baris, "Foreground", blok)
        daftarItem(baris, "Background", bg)
    end
    baris[#baris + 1] = "add_button|kembali|`2Kembali``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_scan|Tutup||"
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local showGems = false

local function gemsDi(x, y)
    local total = 0
    for _, o in pairs(getObjectList()) do
        -- 112 = Gems
        if o.itemid == 112 and math.floor((o.pos.x + 10) / 32) == x and math.floor((o.pos.y + 10) / 32) == y then
            total = total + o.amount
        end
    end
    return total
end

local function onBreak(pkt)
    -- type 3 + value 18 = blok hancur oleh pukulan
    local saya = getLocal()
    if showGems and pkt.type == 3 and pkt.value == 18 and saya and pkt.netid == saya.netID then
        local x, y, id = pkt.px, pkt.py, saya.netID
        local awal = gemsDi(x, y)
        runThread(function()
            sleep(400)
            local dapat = gemsDi(x, y) - awal
            if dapat > 0 then
                sendVariant({ v1 = "OnTalkBubble", v2 = id, v3 = "`2" .. dapat .. " Gems``" })
            end
        end)
    end
    return false
end

local function status(nyala)
    return nyala and "`2ON``" or "`4OFF``"
end

-- ==========================================
-- FIX SHOW COLLECT GEMS (OnSetBux + Console)
-- ==========================================
local showCollect = true
local gemsLama = nil
local lastGemAt = 0
local lastGemAmt = 0

local function tampilCollectGems(jumlah)
    local n = math.floor(tonumber(jumlah) or 0)
    if not login or not showCollect or n <= 0 then return end

    local sekarang = (type(getTime) == "function" and tonumber(getTime()))
        or (os and os.clock and os.clock() * 1000)
        or 0

    -- cegah teks dobel kalau OnSetBux & OnConsoleMessage datang barengan
    if n == lastGemAmt and sekarang > 0 and (sekarang - lastGemAt) < 150 then
        return
    end
    lastGemAmt = n
    lastGemAt = sekarang

    local teks = "`2Collect +" .. n .. " Gems``"
    balon(teks)
    LogToConsole(teks)
    overlay("`2+" .. n .. " Gems``")
end

local function onGems(var)
    if type(var) ~= "table" then return false end

    if var.v1 == "OnSetBux" then
        local baru = tonumber(var.v2)
        if baru then
            if gemsLama == nil then
                gemsLama = baru
            elseif baru > gemsLama then
                tampilCollectGems(baru - gemsLama)
                gemsLama = baru
            else
                gemsLama = baru
            end
        end
    elseif var.v1 == "OnConsoleMessage" then
        local msg = tostring(var.v2 or "")
        local g = msg:match("Collected%s*%+?(%d+)%s*[Gg]ems")
        if g then
            tampilCollectGems(g)
        end
    end

    return false
end

local function menuOpsi()
    dialog({
        "set_default_color|`w",
        PANEL_THEME.bg,
        PANEL_THEME.border,
        "add_label_with_icon|big|`2PENGATURAN PROXY``|left|242|",
        "add_textbox|" .. PANEL_THEME.line .. "|left|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. status(autoMe) .. "|noflags|0|0|",
        "add_button|sg|Show Gems: " .. status(showGems) .. "|noflags|0|0|",
        "add_button|cg|Collect Gems Text: " .. status(showCollect) .. "|noflags|0|0|",
        "add_textbox|`2Overlay Promo: `wOtomatis tiap " .. PROMO_INTERVAL_MENIT .. " menit``|left|",
        "add_spacer|small|",
        "end_dialog|menu_opsi|Tutup||",
        "add_quick_exit|"
    })
end

local function fmtPos(p)
    return p and (p.x .. "," .. p.y) or "belum set"
end

local function menu()
    dialog({
        "set_default_color|`w",
        PANEL_THEME.bg,
        PANEL_THEME.border,
        "add_label_with_icon|big|`2FAQQ PROXY BETA``|left|7188|",
        "add_textbox|`7Tax: `2" .. taxPersen .. "%  `7|  Taken: `2" .. takenTotal .. " WL``|left|",
        "add_textbox|" .. PANEL_THEME.line .. "|left|",
        "add_label_with_icon|small|`2POSISI & TAX``|left|242|",
        "add_smalltext|`2/sp1 `w(" .. fmtPos(pos1) .. ")  |  `2/sp2 `w(" .. fmtPos(pos2) .. ")``|left|",
        "add_smalltext|`2/tp `w- take lock di sp1 & sp2``|left|",
        "add_smalltext|`2/w1 `w[jml]  |  `2/w2 `w[jml] - drop hasil -tax``|left|",
        "add_smalltext|`2/tax `w<0-100>  |  `wOverlay: " .. PROMO_INTERVAL_MENIT .. "m (auto)``|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`2DROP LOCK``|left|1796|",
        "add_smalltext|/dd `w<jml> ``|left",
        "add_smalltext|/bd `w<jml>``|left|",
        "add_smalltext|/cd `w<jml>``|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`2LAINNYA``|left|6016|",
        "add_smalltext|/wp `w<world>``|left|",
        "add_smalltext|/back ``|left|", 
        "add_smalltext|/gs``|left|",
        "add_smalltext|/option``|left|",
        "add_smalltext|/proxy``|left|",
        "add_spacer|small|",
        "add_button|opsi|`4Options`|noflags|0|0|",
        tombolDC,
        "add_spacer|small|",
        "end_dialog|menu_proxy|Tutup||",
        "add_quick_exit|"
    })
end

-- return true = chat tidak dikirim ke server
local function onCommand(type, pkt)
    -- tombol di panel
    if pkt:find("dialog_name|menu_key", 1, true) then
        local key = pkt:match("\nkey|([^\n]*)")
        runThread(function()
            if keyValid(key) then
                login = true
                local okG, gNow = pcall(getGems)
                gemsLama = okG and tonumber(gNow) or nil
                balon("`2Proxy Faqq Loader Run")
                LogToConsole("`2Proxy Faqq Loader Run")
                overlay("`2Proxy Faqq Loader Run``")
                menu()
            else
                menuKey("`4Key salah atau GrowID tidak cocok.``")
            end
        end)
        return true
    end
    if pkt:find("dialog_name|menu_proxy", 1, true) then
        if login and pkt:find("buttonClicked|opsi", 1, true) then
            menuOpsi()
        end
        return true
    end
    if pkt:find("dialog_name|menu_opsi", 1, true) then
        if login and pkt:find("buttonClicked|ame", 1, true) then
            autoMe = not autoMe
            menuOpsi()
        elseif login and pkt:find("buttonClicked|sg", 1, true) then
            showGems = not showGems
            menuOpsi()
        elseif login and pkt:find("buttonClicked|cg", 1, true) then
            showCollect = not showCollect
            menuOpsi()
        end
        return true
    end

    if pkt:find("dialog_name|menu_scan", 1, true) then
        if login and pkt:find("buttonClicked|blok", 1, true) then
            hasilScan(false)
        elseif login and pkt:find("buttonClicked|float", 1, true) then
            hasilScan(true)
        elseif login and pkt:find("buttonClicked|kembali", 1, true) then
            growscan()
        end
        return true
    end

    -- catat world saat pindah lewat menu game
    if pkt:find("action|join_request", 1, true) or pkt:find("action|quit_to_exit", 1, true) then
        simpanWorld()
        return false
    end

    local teks = pkt:match("action|input\n|?text|([^\n]*)")
    if not teks then return false end

    if not login then
        if teks == "/proxy" then
            menuKey()
            return true
        end
        return false
    end

    if teks == "/proxy" then
        menu()
        return true
    end

    if teks == "/option" or teks == "/options" then
        menuOpsi()
        return true
    end

    if teks == "/sg" then
        showGems = not showGems
        LogToConsole("[Proxy] Show gems " .. (showGems and "ON" or "OFF"))
        return true
    end

    if teks == "/ame" then
        autoMe = not autoMe
        LogToConsole("[Proxy] Auto /me " .. (autoMe and "ON" or "OFF"))
        return true
    end

    if teks == "/sp1" then
        local x, y = posisiTile()
        if x then
            pos1 = { x = x, y = y }
            LogToConsole("[Proxy] pos 1 diset ke " .. x .. "," .. y)
            overlay("`2Pos 1: " .. x .. "," .. y .. "``")
        else
            LogToConsole("[Proxy] Gagal baca posisi")
        end
        return true
    end

    if teks == "/sp2" then
        local x, y = posisiTile()
        if x then
            pos2 = { x = x, y = y }
            LogToConsole("[Proxy] pos 2 diset ke " .. x .. "," .. y)
            overlay("`2Pos 2: " .. x .. "," .. y .. "``")
        else
            LogToConsole("[Proxy] Gagal baca posisi")
        end
        return true
    end

    if teks == "/tp" then
        takeSemuaPos()
        return true
    end

    local taxVal = teks:match("^/tax%s+(%d+%.?%d*)%%?$")
    if taxVal then
        local n = tonumber(taxVal)
        if n and n >= 0 and n <= 100 then
            taxPersen = n
            LogToConsole("[Proxy] Tax diset ke " .. taxPersen .. "%")
            overlay("`2Tax diset ke " .. taxPersen .. "%``")
        else
            LogToConsole("[Proxy] Format: /tax 0-100")
        end
        return true
    end

    local wSlot, wAmt = teks:match("^/w([12])%s*(%d*)$")
    if wSlot then
        dropSlotTax(tonumber(wSlot), tonumber(wAmt))
        return true
    end

    -- chat biasa diubah jadi /me; command (diawali /) dibiarkan
    if autoMe and teks ~= "" and teks:sub(1, 1) ~= "/" then
        sendPacket(2, "action|input\n|text|/me " .. teks)
        return true
    end

    local cmd, angka = teks:match("^/(%a+)%s+(%d+)$")
    local n = tonumber(angka)
    if n and cmd == "dd" then
        drop({ {DL, n} })
        return true
    elseif n and cmd == "bd" then
        drop({ {BGL, n} })
        return true
    elseif n and cmd == "cd" then
        -- 1 BGL = 10000 WL, 1 DL = 100 WL
        drop({ {BGL, n // 10000}, {DL, n % 10000 // 100}, {WL, n % 100} })
        return true
    end

    if teks == "/gs" or teks == "/growscan" then
        growscan()
        return true
    end

    local world = teks:match("^/wp%s+(%w+)$")
    if teks == "/back" then
        world = worldLama
        if not world then
            LogToConsole("[Proxy] Belum ada world sebelumnya")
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

removeHook("onsendpacket")
addHook(onCommand, "onsendpacket")
removeHook("ongamepacket")
addHook(onBreak, "ongamepacket")
removeHook("onvariant")
addHook(onGems, "onvariant")
mulaiTimerPromo()
menuKey()

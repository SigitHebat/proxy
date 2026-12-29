-- link RAW keys.txt
local KEYS_URL = "https://raw.githubusercontent.com/SigitHebat/proxy/main/keys.txt"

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

-- ganti dengan link invite Discord milikmu
local DISCORD = "https://discord.gg/KODEKAMU"
local login = false

local WL, DL, BGL = 242, 1796, 7188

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
-- STATE POSISI, TAX & HASIL /tp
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

local function gerakKe(titik)
    if not titik then return false end
    if type(findPath) == "function" then
        pcall(findPath, titik.x, titik.y)
        return true
    elseif type(FindPath) == "function" then
        pcall(FindPath, titik.x, titik.y)
        return true
    end
    return false
end

local function ambilArea()
    if type(collect) == "function" then
        pcall(collect, 3)
    elseif type(Collect) == "function" then
        pcall(Collect, 3)
    elseif growtopia and type(growtopia.collect) == "function" then
        pcall(growtopia.collect)
    end
end

local function potongTax(jumlah)
    jumlah = math.max(0, math.floor(tonumber(jumlah) or 0))
    local cut = math.floor(jumlah * (taxPersen / 100))
    return jumlah - cut, cut
end

local function takePos(slot)
    local titik = (slot == 1) and pos1 or pos2
    if not titik then
        LogToConsole("[Proxy] pos " .. slot .. " belum di-set. Pakai /sp" .. slot)
        return 0
    end
    local asalX, asalY = posisiTile()
    local sebelum = totalLockInv()
    gerakKe(titik)
    sleep(450)
    ambilArea()
    sleep(450)
    local dapat = math.max(0, totalLockInv() - sebelum)
    if asalX and asalY then
        gerakKe({ x = asalX, y = asalY })
        sleep(250)
    end
    return dapat
end

local function takeSemuaPos()
    if not pos1 and not pos2 then
        LogToConsole("[Proxy] Set dulu /sp1 dan /sp2")
        return
    end
    runThread(function()
        taken1 = pos1 and takePos(1) or 0
        taken2 = pos2 and takePos(2) or 0
        takenTotal = taken1 + taken2
        local bersih, cut = potongTax(takenTotal)
        LogToConsole(string.format(
            "[Proxy] /tp -> Pos1: %d | Pos2: %d | Total: %d | Tax %d%% (-%d) = %d WL",
            taken1, taken2, takenTotal, taxPersen, cut, bersih
        ))
    end)
end

local function dropSlotTax(slot, jumlahOverride)
    local titik = (slot == 1) and pos1 or pos2
    if not titik then
        LogToConsole("[Proxy] pos " .. slot .. " belum di-set. Pakai /sp" .. slot)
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
        return
    end

    local bersih, cut = potongTax(dasar)
    local b, d, w = pecahLock(bersih)
    local asalX, asalY = posisiTile()

    runThread(function()
        gerakKe(titik)
        sleep(450)
        LogToConsole(string.format("[Proxy] w%d: %d WL (Tax %d%%: -%d) -> Drop %d BGL, %d DL, %d WL", slot, dasar, taxPersen, cut, b, d, w))
        drop({ {BGL, b}, {DL, d}, {WL, w} })
        sleep(900)
        if asalX and asalY then
            gerakKe({ x = asalX, y = asalY })
        end
    end)
end

local autoMe = false

local function dialog(baris)
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local tombolDC = "add_url_button|dc|`9>> GABUNG DISCORD <<``|noflags|" .. DISCORD .. "|Buka Discord?|0|0|"

local function menuKey(pesan)
    dialog({
        "set_default_color|`o",
        "add_label_with_icon|big|`2LOGIN PROXY``|left|242|",
        "add_spacer|small|",
        "add_textbox|" .. (pesan or "Masukkan key kamu untuk lanjut.") .. "|left|",
        "add_text_input|key|Key:||30|",
        "add_spacer|small|",
        tombolDC,
        "end_dialog|menu_key|Tutup|Masuk|",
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
    baris[#baris + 1] = "add_label|small|`9" .. judul .. "``|left|"
    for _, d in ipairs(urut) do
        baris[#baris + 1] = "add_label_with_icon|small|" .. growtopia.getItemName(d[1]) .. " : `2" .. d[2] .. "``|left|" .. d[1] .. "|"
    end
    baris[#baris + 1] = "add_spacer|small|"
end

local function growscan()
    growtopia.sendDialog(table.concat({
        "set_default_color|`o",
        "add_label_with_icon|big|`2GROWSCAN``|left|6016|",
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
        for _, o in pairs(getObjectList()) do
            jatuh[o.itemid] = (jatuh[o.itemid] or 0) + o.amount
        end
        baris[#baris + 1] = "add_label|big|`2FLOATING ITEMS``|left|"
        daftarItem(baris, "Item jatuh", jatuh)
    else
        local blok, bg = {}, {}
        for _, t in pairs(getTiles()) do
            if t.fg > 0 then blok[t.fg] = (blok[t.fg] or 0) + 1 end
            if t.bg > 0 then bg[t.bg] = (bg[t.bg] or 0) + 1 end
        end
        baris[#baris + 1] = "add_label|big|`2WORLD BLOCKS``|left|"
        daftarItem(baris, "Foreground", blok)
        daftarItem(baris, "Background", bg)
    end
    baris[#baris + 1] = "add_button|kembali|Kembali|noflags|0|0|"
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

local showCollect = true
local gemsLama

local function balon(teks)
    local saya = getLocal()
    if saya then
        sendVariant({ v1 = "OnTalkBubble", v2 = saya.netID, v3 = teks })
    end
end

-- OnSetBux dikirim server setiap jumlah gems berubah
local function onGems(var)
    if var.v1 == "OnSetBux" then
        local baru = tonumber(var.v2)
        if baru and gemsLama and baru > gemsLama and showCollect and login then
            local teks = "`2Collect +" .. (baru - gemsLama) .. " Gems``"
            balon(teks)
            LogToConsole(teks)
        end
        gemsLama = baru or gemsLama
    end
    return false
end

local function menuOpsi()
    dialog({
        "set_default_color|`o",
        "add_label_with_icon|big|`2PENGATURAN``|left|242|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. status(autoMe) .. "|noflags|0|0|",
        "add_button|sg|Show Gems: " .. status(showGems) .. "|noflags|0|0|",
        "add_button|cg|Collect Gems Text: " .. status(showCollect) .. "|noflags|0|0|",
        "end_dialog|menu_opsi|Tutup||",
        "add_quick_exit|"
    })
end

local function fmtPos(p)
    return p and (p.x .. "," .. p.y) or "belum set"
end

local function menu()
    dialog({
        "set_default_color|`o",
        "add_label_with_icon|big|`2MENU PROXY``|left|7188|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Posisi & Tax (" .. taxPersen .. "%)``|left|242|",
        "add_smalltext|/sp1 (" .. fmtPos(pos1) .. ") | /sp2 (" .. fmtPos(pos2) .. ")|left|",
        "add_smalltext|/tp - take all lock di sp1 & sp2 (taken: " .. takenTotal .. ")|left|",
        "add_smalltext|/w1 [jumlah] | /w2 [jumlah] - drop hasil -tax|left|",
        "add_smalltext|/tax ANGKA - set tax % (contoh: /tax 5)|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Drop Lock``|left|1796|",
        "add_smalltext|/dd JUMLAH - drop Diamond Lock|left|",
        "add_smalltext|/bd JUMLAH - drop Blue Gem Lock|left|",
        "add_smalltext|/cd TOTALWL - drop gabungan|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Lainnya``|left|242|",
        "add_smalltext|/wp NAMAWORLD - masuk world|left|",
        "add_smalltext|/option - ON/OFF fitur|left|",
        "add_smalltext|/back - kembali ke world sebelumnya|left|",
        "add_smalltext|/gs atau /growscan - scan world|left|",
        "add_smalltext|/proxy - buka menu ini|left|",
        "add_spacer|small|",
        "add_button|opsi|`9Pengaturan ON/OFF``|noflags|0|0|",
        tombolDC,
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
                gemsLama = getGems()
                balon("`2Proxy Faqq Loader Run")
                LogToConsole("`2Proxy Faqq Loader Run")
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
menuKey()

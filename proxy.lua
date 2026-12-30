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

local LOG_MAX = 15
local logDrop, logCollect = {}, {}

local function catat(daftar, teks)
    table.insert(daftar, 1, "`7(" .. os.date("%H:%M") .. ")`` " .. teks)
    while #daftar > LOG_MAX do table.remove(daftar) end
end

local namaLock = { [WL] = "World Lock", [DL] = "Diamond Lock", [BGL] = "Blue Gem Lock" }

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
                catat(logDrop, "Drop `2" .. d[2] .. "x `w" .. (namaLock[d[1]] or growtopia.getItemName(d[1])))
                sleep(700)
            end
        end
    end)
end

local autoMe = false

-- overlay teks otomatis tiap 5 menit
local OVERLAY_TEKS = "`2FaqqProxy `0: https://discord.gg/288duph7S"
local OVERLAY_INTERVAL_MS = 5 * 60 * 1000
local overlayStarted = false

local function mulaiOverlay()
    if overlayStarted then return end
    overlayStarted = true
    runThread(function()
        while true do
            sleep(OVERLAY_INTERVAL_MS)
            sendVariant({ v1 = "OnTextOverlay", v2 = OVERLAY_TEKS })
        end
    end)
end

local function dialog(baris)
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local function namaDariLink(url)
    local nama = url:match("^https?://") and url:gsub("^https?://", ""):gsub("/+$", "") or url
    return nama
end

local tombolDC = "add_url_button|dc|`9" .. namaDariLink(DISCORD) .. "``|noflags|" .. DISCORD .. "|Buka link ini?|0|0|"

local function menuKey(pesan)
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2LOGIN PROXY``|left|242|",
        "add_spacer|small|",
        "add_textbox|" .. (pesan or "Masukkan key kamu untuk lanjut.") .. "|left|",
        "add_text_input|key|Key:||30|",
        "add_spacer|small|",
        "add_smalltext|`wDont have the keys? Get the key at (`2#GetKeys``)``|left|",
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
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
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

local function menuWorldMod()
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2WORLD MOD``|left|32|",
        "add_spacer|small|",
        "add_textbox|Pilih pemain untuk buka menu wrench (Kick/Ban/Pull asli game). Hanya berfungsi kalau kamu owner world ini.|left|",
        "add_spacer|small|",
    }
    local saya = getLocal()
    local ada = false
    for _, p in pairs(getPlayerList()) do
        if not saya or p.netID ~= saya.netID then
            ada = true
            baris[#baris + 1] = "add_button|wr" .. p.netID .. "|`9Wrench: `w" .. p.name:gsub("`.", "") .. "``|noflags|0|0|"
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
        "add_label_with_icon|big|`2LOGS``|left|1796|",
        "add_spacer|small|",
        "add_button|logdrop|`9Logs Drop Lock``|noflags|0|0|",
        "add_button|logcollect|`9Logs Collect Lock``|noflags|0|0|",
        "add_spacer|small|",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|menu_logs|Tutup||",
        "add_quick_exit|"
    })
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

-- dikirim client ke server saat memukul: {type=3, value=18, px, py}
local function balon(teks)
    local saya = getLocal()
    if saya then
        sendVariant({ v1 = "OnTalkBubble", v2 = saya.netID, v3 = teks })
    end
end

local jumlahLock = {}
for _, id in ipairs({WL, DL, BGL}) do jumlahLock[id] = growtopia.checkInventoryCount(id) end

local function onInv(var)
    if var.v1 ~= "OnSetItemStateExAll" and var.v1 ~= "OnSendItemStateMsg" then return false end
    return false
end

local function cekCollectLock()
    for _, id in ipairs({WL, DL, BGL}) do
        local skrg = growtopia.checkInventoryCount(id)
        local lama = jumlahLock[id] or 0
        if skrg > lama and login then
            catat(logCollect, "Collect `2+" .. (skrg - lama) .. "x `w" .. namaLock[id])
        end
        jumlahLock[id] = skrg
    end
end

local function onBreak(flag, pkt)
    if not (login and pkt.type == 3 and pkt.value == 18) then return false end
    local x, y = pkt.px, pkt.py
    local awal = showGems and gemsDi(x, y) or 0
    runThread(function()
        sleep(500)
        if showGems then
            local dapat = gemsDi(x, y) - awal
            if dapat > 0 then balon("`2+" .. dapat .. " Gems``") end
        end
        cekCollectLock()
    end)
    return false
end

local function status(nyala)
    return nyala and "`2ON``" or "`4OFF``"
end

local showCollect = true
local gemsLama

-- OnSetBux dikirim server setiap jumlah gems berubah
local debugVariant = false

local function onGems(var)
    if debugVariant and var.v1 then
        LogToConsole("[Debug] " .. tostring(var.v1) .. " | v2=" .. tostring(var.v2))
    end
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
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2PENGATURAN``|left|242|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. status(autoMe) .. "|noflags|0|0|",
        "add_button|sg|Show Gems: " .. status(showGems) .. "|noflags|0|0|",
        "add_button|cg|Collect Gems Text: " .. status(showCollect) .. "|noflags|0|0|",
        "end_dialog|menu_opsi|Tutup||",
        "add_quick_exit|"
    })
end

local function menuCommand()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2COMMAND LIST``|left|32|",
        "add_spacer|small|",
        "add_label|small|`9Drop Lock``|left|",
        "add_smalltext|/dd JUMLAH - drop Diamond Lock|left|",
        "add_smalltext|/bd JUMLAH - drop Blue Gem Lock|left|",
        "add_smalltext|/cd TOTALWL - drop gabungan|left|",
        "add_spacer|small|",
        "add_label|small|`9Lainnya``|left|",
        "add_smalltext|/wp NAMAWORLD - masuk world|left|",
        "add_smalltext|/back - kembali ke world sebelumnya|left|",
        "add_smalltext|/ame - auto /me ON/OFF|left|",
        "add_spacer|small|",
        "add_button|bk0|`2Kembali ke Menu``|noflags|0|0|",
        "end_dialog|menu_cmd|Tutup||",
        "add_quick_exit|"
    })
end

local function menu()
    dialog({
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`2FAQQ PROXY``|left|7188|",
        "add_spacer|small|",
        "text_scaling_string|SubsToIptxtxD",
        "add_button_with_icon|cmd|`2Command``|staticGreenFrame|5956|",
        "add_button_with_icon|gscan|`2GrowScan``|staticGreenFrame|6016|",
        "add_button_with_icon|logs|`2Logs``|staticGreenFrame|1796|",
        "add_button_with_icon|wmod|`2World Mod``|staticGreenFrame|32|",
        "add_button_with_icon|opsi|`2Option``|staticGreenFrame|242|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_spacer|small|",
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
                mulaiOverlay()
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
        elseif login and pkt:find("buttonClicked|cmd", 1, true) then
            menuCommand()
        elseif login and pkt:find("buttonClicked|gscan", 1, true) then
            growscan()
        elseif login and pkt:find("buttonClicked|logs", 1, true) then
            menuLogs()
        elseif login and pkt:find("buttonClicked|wmod", 1, true) then
            menuWorldMod()
        end
        return true
    end
    if pkt:find("dialog_name|menu_wmod", 1, true) and login then
        if pkt:find("buttonClicked|bk0", 1, true) then
            menu()
        else
            local netid = pkt:match("buttonClicked|wr(%-?%d+)")
            if netid then wrenchPlayer(tonumber(netid)) end
        end
        return true
    end
    if pkt:find("dialog_name|menu_logs", 1, true) then
        if login and pkt:find("buttonClicked|logdrop", 1, true) then
            menuLog("LOGS DROP LOCK", logDrop, "bkL")
        elseif login and pkt:find("buttonClicked|logcollect", 1, true) then
            menuLog("LOGS COLLECT LOCK", logCollect, "bkL")
        elseif login and pkt:find("buttonClicked|bk0", 1, true) then
            menu()
        end
        return true
    end
    if pkt:find("dialog_name|menu_logdetail", 1, true) then
        if login and pkt:find("buttonClicked|bkL", 1, true) then
            menuLogs()
        end
        return true
    end
    if pkt:find("dialog_name|menu_cmd", 1, true) then
        if login and pkt:find("buttonClicked|bk0", 1, true) then
            menu()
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

    if teks == "/debug" then
        debugVariant = not debugVariant
        LogToConsole("[Proxy] Debug variant " .. (debugVariant and "ON" or "OFF"))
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
removeHook("onsendpacketraw")
addHook(onBreak, "onsendpacketraw")
removeHook("onvariant")
addHook(onGems, "onvariant")
menuKey()

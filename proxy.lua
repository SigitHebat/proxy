-- Ganti dengan link RAW keys.txt milikmu
local KEYS_URL = "https://raw.githubusercontent.com/USERNAME/REPO/main/keys.txt"

local function keyValid(key)
    local res = fetch(KEYS_URL .. "?t=" .. tostring(getTime()))
    if type(res) == "table" then res = res.content or res.body end
    if type(res) ~= "string" or type(key) ~= "string" or key == "" then return false end
    for baris in res:gmatch("[^\r\n]+") do
        if baris == key then return true end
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
    local blok, bg, jatuh = {}, {}, {}
    for _, t in pairs(getTiles()) do
        if t.fg > 0 then blok[t.fg] = (blok[t.fg] or 0) + 1 end
        if t.bg > 0 then bg[t.bg] = (bg[t.bg] or 0) + 1 end
    end
    for _, o in pairs(getObjectList()) do
        jatuh[o.itemid] = (jatuh[o.itemid] or 0) + o.amount
    end
    local baris = { "set_default_color|`o", "add_label|big|`2GROWSCAN``|left|" }
    daftarItem(baris, "Foreground", blok)
    daftarItem(baris, "Background", bg)
    daftarItem(baris, "Item jatuh", jatuh)
    baris[#baris + 1] = "end_dialog|menu_scan|Tutup||"
    growtopia.sendDialog(table.concat(baris, "\n"))
end

local function menu()
    dialog({
        "set_default_color|`o",
        "add_label_with_icon|big|`2MENU PROXY``|left|7188|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Drop Lock``|left|1796|",
        "add_smalltext|/dd JUMLAH - drop Diamond Lock|left|",
        "add_smalltext|/bd JUMLAH - drop Blue Gem Lock|left|",
        "add_smalltext|/cd TOTALWL - drop gabungan|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`9Lainnya``|left|242|",
        "add_smalltext|/wp NAMAWORLD - masuk world|left|",
        "add_smalltext|/back - kembali ke world sebelumnya|left|",
        "add_smalltext|/gs atau /growscan - scan world|left|",
        "add_smalltext|/proxy - buka menu ini|left|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. (autoMe and "`2ON``" or "`4OFF``") .. "|noflags|0|0|",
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
                menu()
            else
                menuKey("`4Key salah, coba lagi.``")
            end
        end)
        return true
    end
    if pkt:find("dialog_name|menu_proxy", 1, true) then
        if login and pkt:find("buttonClicked|ame", 1, true) then
            autoMe = not autoMe
            menu()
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
menuKey()

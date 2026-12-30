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
local DISCORD = "https://discord.gg/TprN3BVEk"
local login = false

local WL, DL, BGL = 242, 1796, 7188

local LOG_MAX = 100
local logDrop, logCollect = {}, {}

local function catat(daftar, teks)
    table.insert(daftar, 1, "`7(" .. os.date("%H:%M") .. ")`` " .. teks)
    while #daftar > LOG_MAX do table.remove(daftar) end
end

local namaLock = { [WL] = "World Lock", [DL] = "Diamond Lock", [BGL] = "Blue Gem Lock" }

local function cukup(id, jumlah)
    if growtopia.checkInventoryCount(id) >= jumlah then return true end
    LogToConsole("[`9Faqq`1Proxy `0] " .. growtopia.getItemName(id) .. " tidak cukup")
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
local OVERLAY_TEKS = "Faqq`1Proxy `9: https://discord.gg/TprN3BVEk"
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
        "add_label_with_icon|big|`0Faqq`1Proxy `9Lisence`|left|242|",
        "add_spacer|small|",
        "add_midtext|`9Enter your license key to unlock all features.|left|",
        "add_smalltext|`9Register Your GrowId in discord (#getkey) before activating.|left|",
        "add_smalltext|`9Don't have a key? Buy one here|left|",
        tombolDC,
        "add_textbox|" .. (pesan or "Masukkan key kamu untuk lanjut.") .. "|left|",
        "add_text_input|key|Key:||30|",
        "add_spacer|small|",
        --add_smalltext|`wDont have the keys? Get the key at (`2#GetKeys``)``|left|",
        --"add_spacer|small|",
       -- tombolDC,
        "end_dialog|menu_key|Cancel|Activate|",
        "add_quick_exit|"
    })
end

local worldLama
local bookmark = {}  -- hilang kalau script di-restart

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

local modeWrench  -- nil, "pull", atau "ban"

local function gantiMode(mode)
    if modeWrench == mode then modeWrench = nil else modeWrench = mode end
    LogToConsole("[Proxy] Wrench mode: " .. (modeWrench or "OFF"))
end

-- nama tombol dibaca dari dialog wrench asli, jadi tidak ditebak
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

local slot = { "/gs", "/back", "/res", "/dd 1", "", "" }
local pref
pcall(function()
    pref = require("preferences")
    pref:new("faqq_shortcut")
    pref:load()
    for i = 1, #slot do slot[i] = pref:get("s" .. i, slot[i]) end
end)

local function simpanSlot(pkt)
    for i = 1, #slot do
        local v = pkt:match("\ns" .. i .. "|([^\n]*)")
        if v then slot[i] = v:gsub("|", "") end
    end
    pcall(function()
        for i = 1, #slot do pref:set("s" .. i, slot[i]) end
        pref:save()
    end)
end

local function menuShortcut()
    local baris = {
        "set_default_color|`o",
        "set_bg_color|0,0,0,165|",
        "set_border_color|255,255,255,255|",
        "add_label_with_icon|big|`1Shortcut Menu|left|18|",
        "add_textbox|Ketik command di kotak, lalu tekan Jalankan.|left|",
    }
    for i = 1, #slot do
        baris[#baris + 1] = "add_text_input|s" .. i .. "|" .. i .. ":|" .. slot[i] .. "|40|"
        baris[#baris + 1] = "add_button|run" .. i .. "|`2Jalankan " .. i .. "``|noflags|0|0|"
    end
    baris[#baris + 1] = "add_button|bk0|`9Kembali ke Menu``|noflags|0|0|"
    baris[#baris + 1] = "end_dialog|menu_short|Tutup|Simpan|"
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
        --"add_textbox|Pilih pemain untuk buka menu wrench (Kick/Ban/Pull asli game). Hanya berfungsi kalau kamu owner world ini.|left|",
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

local menunggu = false

-- pukulanmu sendiri: hanya untuk mencatat lock yang terambil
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

-- siapa yang terakhir memukul tiap petak
local pemukul = {}

local function onPaket(pkt)
    if type(pkt) == "table" and (pkt.type == 3 or pkt.type == 8) then
        pemukul[pkt.px .. ":" .. pkt.py] = pkt.netid
    end
    return false
end

local function hitungGems()
    local hasil = {}
    for _, o in pairs(getObjectList()) do
        if o.itemid == 112 then
            local k = math.floor((o.pos.x + 10) / 32) .. ":" .. math.floor((o.pos.y + 10) / 32)
            hasil[k] = (hasil[k] or 0) + o.amount
        end
    end
    return hasil
end

local loopGems = false

local function mulaiShowGems()
    if loopGems then return end
    loopGems = true
    runThread(function()
        local world, lama
        while true do
            sleep(150)
            local w = GetWorldName()
            local baru = hitungGems()
            -- pindah world: gems yang sudah ada tidak dihitung
            if showGems and w == world and lama then
                for k, total in pairs(baru) do
                    local tambah = total - (lama[k] or 0)
                    local saya = getLocal()
                    if tambah > 0 and saya then
                        sendVariant({ v1 = "OnTalkBubble", v2 = pemukul[k] or saya.netID, v3 = "`#" .. tambah })
                    end
                end
            end
            world, lama = w, baru
        end
    end)
end

local function status(nyala)
    return nyala and "`2ON``" or "`4OFF``"
end

local showCollect = true
local gemsLama

-- OnSetBux dikirim server setiap jumlah gems berubah
local autoWl, autoBgl = false, false
local loopWl = false

-- 100 WL -> 1 DL: sama seperti mengetuk World Lock di inventory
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

-- saat dialog telephone muncul, langsung tukar 100 DL -> 1 BGL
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
    if debugVariant and var.v1 then
        LogToConsole("[Debug] " .. tostring(var.v1) .. " | v2=" .. tostring(var.v2))
    end
    if var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
        return wrenchOtomatis(var.v2) or tukarBgl(var.v2)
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
        "add_label_with_icon|big|`1Options|left|242|",
        "add_spacer|small|",
        "add_button|ame|Auto /me: " .. status(autoMe) .. "|noflags|0|0|",
        "add_button|sg|Show Gems: " .. status(showGems) .. "|noflags|0|0|",
        "add_button|cg|Collect Gems Text: " .. status(showCollect) .. "|noflags|0|0|",
        "add_button|awl|Auto WL ke DL: " .. status(autoWl) .. "|noflags|0|0|",
        "add_button|abgl|Auto BGL Telephone: " .. status(autoBgl) .. "|noflags|0|0|",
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
        "add_label_with_icon|small|`1Helper Commands|left|3802",
        "add_smalltext|`9/setsave `1- setting world save|left|",
        "add_smalltext|`9/sethost `1- setting world host|left|",
        "add_smalltext|`9/save `1- go to save world|left|",
        "add_smalltext|`9/host `1 - go to host world|left|",
       -- "add_smalltext||left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`1Drop Command|left|1796|",
        "add_smalltext|`9/cd [ amount ] `1- Drop count lock|left|",
        "add_smalltext|`9/dd [ amount ] `1- Drop Diamond Lock|left|",
        "add_smalltext|`9/bd [ amount ] `1- Drop Blue gem Lock|left|",
        "add_spacer|small|",
        "add_label_with_icon|small|`1Another Command|left|32|",
        "add_smalltext|`9/Option `1- Open option menu|left|",
        "add_smalltext|`9/sg `1- Show Gems |left|",
        "add_smalltext|`9/ame `1- Auto /me message|left|",
        "add_spacer|small|",
        "add_smalltext|`9Thankyou For using FaqqProxy|left|",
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
        "add_button_with_icon|short|Shortcut``|staticGreenFrame|18|",
        "add_button_with_icon||END_LIST|noflags|0||",
        "add_spacer|small|",
        --TombolDC,
        "end_dialog|menu_proxy|Close||",
        "add_quick_exit|"
    })
end

-- return true = chat tidak dikirim ke server
local function onCommand(type, pkt)
    if not pkt then return false end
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
                mulaiShowGems()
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
        elseif login and pkt:find("buttonClicked|short", 1, true) then
            menuShortcut()
        elseif login and pkt:find("buttonClicked|wmod", 1, true) then
            menuWorldMod()
        end
        return true
    end
    if pkt:find("dialog_name|menu_wmod", 1, true) and login then
        if pkt:find("buttonClicked|bk0", 1, true) then
            menu()
        elseif pkt:find("buttonClicked|wpull", 1, true) then
            gantiMode("pull")
            menuWorldMod()
        elseif pkt:find("buttonClicked|wban", 1, true) then
            gantiMode("ban")
            menuWorldMod()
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
        elseif login and pkt:find("buttonClicked|awl", 1, true) then
            autoWl = not autoWl
            mulaiAutoWl()
            menuOpsi()
        elseif login and pkt:find("buttonClicked|abgl", 1, true) then
            autoBgl = not autoBgl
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

    if pkt:find("dialog_name|menu_short", 1, true) and login then
        simpanSlot(pkt)
        local n = tonumber(pkt:match("buttonClicked|run(%d+)"))
        if pkt:find("buttonClicked|bk0", 1, true) then
            menu()
        elseif n and slot[n] and slot[n] ~= "" and not slot[n]:match("^/s%d") then
            local kirim = "action|input\n|text|" .. slot[n]
            if not onCommand(2, kirim) then sendPacket(2, kirim) end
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
        LogToConsole("[`9Faqq`1Proxy`0] Debug variant " .. (debugVariant and "ON" or "OFF"))
        return true
    end

    if teks == "/option" or teks == "/options" then
        menuOpsi()
        return true
    end

    if teks == "/sg" then
        showGems = not showGems
        LogToConsole("[`9Faqq`1Proxy`0] Show gems " .. (showGems and "ON" or "OFF"))
        return true
    end

    if teks == "/ame" then
        autoMe = not autoMe
        LogToConsole("[`9Faqq`1Proxy`0] Auto /me " .. (autoMe and "ON" or "OFF"))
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

    if teks == "/shortcut" then
        menuShortcut()
        return true
    end

    if teks == "/wpull" or teks == "/wban" then
        gantiMode(teks:sub(3))
        return true
    end

    local n = tonumber(teks:match("^/s(%d)$"))
    if n and slot[n] then
        if slot[n] ~= "" and not slot[n]:match("^/s%d") then
            local kirim = "action|input\n|text|" .. slot[n]
            if not onCommand(2, kirim) then sendPacket(2, kirim) end
        end
        return true
    end

    if teks == "/daw" then
        drop({ { WL, growtopia.checkInventoryCount(WL) },
               { DL, growtopia.checkInventoryCount(DL) },
               { BGL, growtopia.checkInventoryCount(BGL) } })
        return true
    end

    if teks == "/res" or teks == "/respawn" then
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

    if teks == "/gs" or teks == "/growscan" then
        growscan()
        return true
    end

    local world = teks:match("^/wp%s+(%w+)$")
    if teks == "/back" then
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

removeHook("onsendpacket")
addHook(onCommand, "onsendpacket")
removeHook("onsendpacketraw")
addHook(onBreak, "onsendpacketraw")
removeHook("ongamepacket")
addHook(onPaket, "ongamepacket")
removeHook("onvariant")
addHook(onGems, "onvariant")
local function tampilkanBalance()
    local wl = growtopia.checkInventoryCount(WL) or 0
    local dl = growtopia.checkInventoryCount(DL) or 0
    local bgl = growtopia.checkInventoryCount(BGL) or 0
    local total = wl + dl * 100 + bgl * 10000
    LogToConsole("[`9Faqq`1Proxy`0] `2Balance kamu:`0 " .. wl .. "`9 WL, `0" .. dl .. "` eDL, `0"  .. bgl .. " `qBGL (`2" .. total .. " LOCK`)")
end

tampilkanBalance()
menuKey()

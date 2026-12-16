script_name("ArzGoalTracker")
script_authors("FunPay - Alexsander997")
script_description("Трекер целей и задач с графической статистикой и уведомлениями в Telegram для Arizona RP")
script_version("1.3.7")

require "lib.moonloader"
require "lib.sampfuncs"

local sampev = require "samp.events"
local imgui = require "mimgui"
local encoding = require "encoding"
local effil = require "effil"
local fa = require "fAwesome6"
local ffi = require "ffi"
local vkeys = require "vkeys"
local dlstatus = require("moonloader").download_status

local has_dk, dkjson = pcall(require, "dkjson")
local has_cj, cjson = pcall(require, "cjson")
local json_ok = has_dk or (type(encodeJson) == "function") or has_cj
local json = {
    encode = function(tbl, opts)
        if has_dk and dkjson and dkjson.encode then
            return dkjson.encode(tbl, opts)
        elseif type(encodeJson) == "function" then
            return encodeJson(tbl)
        elseif has_cj and cjson and cjson.encode then
            return cjson.encode(tbl)
        end
        return nil
    end,
    decode = function(str)
        if has_dk and dkjson and dkjson.decode then
            return dkjson.decode(str)
        elseif type(decodeJson) == "function" then
            return decodeJson(str)
        elseif has_cj and cjson and cjson.decode then
            return cjson.decode(str)
        end
        return nil
    end
}

encoding.default = "CP1251"
local u8 = encoding.UTF8

local CONFIG_DIR = getWorkingDirectory() .. "\\config\\"
local CONFIG_PATH = CONFIG_DIR .. "ArzGoalTracker.json"
local SCRIPT_VERSION = "1.3.7"
local UPDATE_URL = "https://raw.githubusercontent.com/LoyderskiYy/ArzGoalTracker/refs/heads/main/version.json"

local COLOR_SWATCHES = {
    { name = "Изумрудный", accent = {0.10, 0.90, 0.57, 1.0} },
    { name = "Красный",    accent = {0.90, 0.22, 0.21, 1.0} },
    { name = "Синий",      accent = {0.20, 0.55, 0.95, 1.0} },
    { name = "Фиолетовый", accent = {0.62, 0.30, 0.92, 1.0} },
    { name = "Оранжевый",  accent = {0.95, 0.60, 0.10, 1.0} },
    { name = "Голубой",    accent = {0.08, 0.78, 0.88, 1.0} }
}

local ATMOSPHERE_THEMES = {
    { name = "Изумруд",    accent = {0.10, 0.90, 0.57, 1.0}, bg = {0.075, 0.075, 0.075, 0.97} },
    { name = "Киберпанк",  accent = {0.92, 0.24, 0.72, 1.0}, bg = {0.075, 0.060, 0.115, 0.97} },
    { name = "Luxury",     accent = {0.96, 0.75, 0.18, 1.0}, bg = {0.085, 0.078, 0.062, 0.97} },
    { name = "Кровавый",   accent = {0.92, 0.20, 0.25, 1.0}, bg = {0.105, 0.055, 0.065, 0.97} },
    { name = "Арктика",    accent = {0.20, 0.75, 0.98, 1.0}, bg = {0.060, 0.080, 0.110, 0.97} }
}

local INCOME_SOURCES_LIST = {
    { key = "payday",           name = "Пейдей",              desc = "Зарплата и депозит в PayDay",    icon = "MONEY_BILL",     color = {0.20, 0.80, 0.35} },
    { key = "farm",             name = "Ферма",               desc = "Лён, Хлопок, Ткань, Вода",       icon = "LEAF",           color = {0.45, 0.85, 0.25} },
    { key = "mine",             name = "Шахта",               desc = "Камень, Металл, Руды",           icon = "HAMMER",         color = {0.90, 0.60, 0.15} },
    { key = "sawmill",          name = "Лесопилка",           desc = "Дрова, Древесина",               icon = "TREE",           color = {0.15, 0.75, 0.55} },
    { key = "taxi",             name = "Такси",               desc = "Оплата заказов клиентами",       icon = "TAXI",           color = {0.92, 0.78, 0.18} },
    { key = "incass",           name = "Инкассатор",          desc = "Обслуживание банкоматов",        icon = "MONEY_CHECK",    color = {0.25, 0.70, 0.92} },
    { key = "rent",             name = "Аренда / Market",     desc = "Сдача в аренду и Item Market",   icon = "CART_SHOPPING",  color = {0.88, 0.28, 0.55} },
    { key = "personal_account", name = "Личные счета (1-6)",  desc = "Пополнение личных счетов",       icon = "BUILDING_COLUMNS", color = {0.58, 0.40, 0.95} },
    { key = "shop_sell",        name = "Продажа товаров",     desc = "Продаёт свои ресурсы в лавке",   icon = "STORE",          color = {0.25, 0.85, 0.70} },
    { key = "buyer_sell",       name = "Продажа скупу",       desc = "Продаём товары в лавку скупам",  icon = "HAND_HOLDING_DOLLAR", color = {0.95, 0.48, 0.25} },
    { key = "az_coins",         name = "AZ-Coins",            desc = "PayDay, VIP, Монеты, Пенсия",    icon = "COINS",          color = {0.95, 0.72, 0.15}, isAZ = true },
    { key = "other",            name = "Нефть / Прочее",      desc = "Бочки с нефтью, чаевые",         icon = "FIRE",           color = {0.60, 0.45, 0.90} }
}

local SUB_PARSERS = {
    payday = {
        { key = "payday_salary",   name = "Зарплата (PayDay)",        desc = "Учитывает основную зарплату организации в PayDay" },
        { key = "payday_deposit",  name = "Депозит (PayDay)",         desc = "Учитывает проценты с банковского депозита" },
        { key = "payday_dividend", name = "Дивидендный договор",      desc = "Учитывает выплаты по дивидендному договору" }
    },
    incass = {
        { key = "incass_atm",      name = "Обслуживание банкоматов",  desc = "Учитывает оплату за пополнение банкоматов" },
        { key = "incass_stocks",   name = "Акции инкассатора",        desc = "Учитывает стоимость акций, полученных при работе" }
    },
    farm = {
        { key = "farm_flax",       name = "Лён",                      desc = "Учитывает собранный лён по рыночной цене" },
        { key = "farm_cotton",     name = "Хлопок",                   desc = "Учитывает собранный хлопок по рыночной цене" },
        { key = "farm_tkan",       name = "Редкая ткань",             desc = "Учитывает выпадение редкой ткани на ферме" },
        { key = "farm_water",      name = "Вода",                     desc = "Учитывает собранную воду на ферме" },
        { key = "farm_dye",        name = "Краситель",                desc = "Учитывает выпадение красителя на ферме" }
    },
    mine = {
        { key = "mine_stone",      name = "Камень",                   desc = "Учитывает добытый камень по рыночной цене" },
        { key = "mine_metal",      name = "Металл",                   desc = "Учитывает добытый металл по рыночной цене" },
        { key = "mine_bronze",     name = "Бронза",                   desc = "Учитывает добытую бронзу по рыночной цене" },
        { key = "mine_silver",     name = "Серебро",                  desc = "Учитывает добытое серебро по рыночной цене" },
        { key = "mine_gold",       name = "Золото",                   desc = "Учитывает добытое золото по рыночной цене" }
    },
    sawmill = {
        { key = "saw_firewood",    name = "Дрова",                    desc = "Учитывает добытые дрова на лесопилке" },
        { key = "saw_quality",     name = "Качественная древесина",   desc = "Учитывает редкую качественную древесину" }
    },
    taxi = {
        { key = "taxi_order",      name = "Оплата заказов такси",     desc = "Учитывает доход за выполненные заказы" }
    },
    rent = {
        { key = "rent_itemmarket", name = "Item Market",              desc = "Учитывает доход от сдачи предметов через маркет" },
        { key = "rent_direct",     name = "Прямая аренда",            desc = "Учитывает прямую сдачу аксессуаров и авто игрокам" }
    },
    personal_account = {
        { key = "acc_deposit",     name = "Пополнение счетов №1-№6",  desc = "Учитывает переводы на личные банковские счета" }
    },
    shop_sell = {
        { key = "shop_sell_msg",   name = "Продажа в лавке",          desc = "Учитывает выручку от продажи товаров в своей лавке" }
    },
    buyer_sell = {
        { key = "buyer_sell_msg",  name = "Продажа скупу",            desc = "Учитывает выручку от продажи товаров скупщикам" }
    },
    az_coins = {
        { key = "az_roulette",   name = "AZ с рулеток",                desc = "Учитывает AZ-коины и талоны AZ, выпавшие в рулетках" },
        { key = "az_payday",     name = "PayDay (донат-счёт)",          desc = "Учитывает AZ, начисляемые в PayDay на донат-счёт" },
        { key = "az_vip",        name = "VIP / ADD бонусы",             desc = "Учитывает дополнительные AZ от VIP-статуса" },
        { key = "az_pension",    name = "Пенсия администратора",        desc = "Учитывает пенсию бывшего администратора в AZ" },
        { key = "az_coins_item", name = "Монеты Контейнера / Таксиста", desc = "Учитывает AZ COINS, поступающие с монет" },
        { key = "az_mafia",      name = "Монета Новой Мафии",           desc = "Учитывает AZ за Монету Новой Мафии" }
    },
    other = {
        { key = "other_oil",       name = "Нефтевышки",               desc = "Учитывает доход от продажи бочек с нефтью" },
        { key = "other_work",      name = "Прочие работы и чаевые",   desc = "Учитывает чаевые и прочие системные выплаты" }
    }
}
local DEFAULT_CONFIG = {
    goals = {
        { id = 1, title = "Заработать 50.000.000$ за день", description = "Фарм и PayDay", deadline = "", period = "day", type = "auto", current = 0, target = 50000000, milestones = {}, history = {} },
        { id = 2, title = "Выполнить 15 рейсов", description = "Ежедневная норма", deadline = "", period = "day", type = "manual", current = 0, target = 15, milestones = {}, history = {} },
        { id = 3, title = "Заработать 1.000.000.000$ за неделю", description = "Крупная цель", deadline = "", period = "week", type = "auto", current = 0, target = 1000000000, milestones = {}, history = {} }
    },
    nextId = 4,
    lastReset = {
        day = os.date("%Y-%m-%d"),
        week = os.date("%Y-%W"),
        month = os.date("%Y-%m")
    },
    autoReset = true,
    autoUpdate = true,
    viewMode = "cards",
    incomeSources = {
        payday = true,
        taxi = true,
        incass = true,
        farm = true,
        sawmill = true,
        mine = true,
        rent = true,
        personal_account = true,
        shop_sell = true,
        buyer_sell = true,
        az_coins = true,
        other = true
    },
    ui = {
        accent = {0.10, 0.90, 0.57, 1.0},
        bg = {0.075, 0.075, 0.075, 0.97},
        alpha = 0.97,
        rounding = 8.0,
        hudEnabled = true,
        hudX = 30,
        hudY = 350,
        smoothMenu = true,
        smoothOpen = true,
        showInVC = false,
        vcRate = 100,
        showPdTimer = true,
        autoViceTheme = true,
        hotkeyEnabled = true,
        hotkeyKey = 0x47,
        hotkeyAlt = true,
        hudStyle = 1,
        hudLocked = false,
        hudAlpha = 0.92,
        hudWidth = 320,
        barStyle = 1,
        uiScale = 1.0,
        soundEnabled = true
    },
    telegram = {
        token = "",
        chatId = "",
        notifyComplete = true,
        notifyMilestones = true,
        notifyBigIncome = true,
        bigIncomeThreshold = 5000000
    },
    subParsers = {},
    stats = {
        totalMoney = 0,
        totalAZ = 0,
        totalOps = 0,
        allSources = {},
        byDay = {},
        bestDay = { date = "", money = 0 }
    },
    defaultStockPrice = 150000
}

local cfg = {}
local sessionIncome = 0
local sessionAZ = 0
local rouletteActive = false
local windowAnimAlpha = 0.0
local sidebarAnimY = nil
local lastFrameClock = os.clock()
local updateStatusText = "Не проверялось"
local updateAvailable = nil
local updateChecking = false
local sessionBySource = {}
local sessionEvents = {}
local sessionStartClock = os.clock()
local statsPeriodTab = 1
local statsFilterSources = {}
local expandedStatsDays = {}
local expandedStatsSources = {}
local statsAnimProgress = 0.0
local chartsAnimProgress = 0.0
local fontBig = nil
local animCardH = {}
local animGoalPct = {}
local profilePopupOpen = false
local avatarHoveredGlobal = false
local mainWinPos = imgui.ImVec2(100, 100)
local mainWinSize = imgui.ImVec2(920, 560)
local waitingForHotkey = false
local serverIconsCache = {}
local currentTab = 1
local settingsSubTab = 1
local expandedGoals = {}

local showWindow = imgui.new.bool(false)
local showAddModal = imgui.new.bool(false)
local showAmountModal = imgui.new.bool(false)
local showParserModal = imgui.new.bool(false)
local showUpdatePrompt = imgui.new.bool(false)
local parserModalSource = nil
local editGoalId = nil
local amountGoalId = nil

local bufTitle = imgui.new.char[128]("")
local bufDesc = imgui.new.char[256]("")
local bufDeadline = imgui.new.char[64]("")
local bufTarget = imgui.new.char[32]("1000000")
local bufPeriod = imgui.new.int(0)
local bufType = imgui.new.int(0)
local bufAllowedSources = {}
local bufAllowedAccounts = {}

local bufAddAmount = imgui.new.char[32]("0")

local bufTgToken = imgui.new.char[128]("")
local bufTgChatId = imgui.new.char[64]("")
local bufBigThreshold = imgui.new.char[32]("5000000")
local bufVcRate = imgui.new.char[16]("100")

local colAccent = imgui.new.float[4](0.10, 0.90, 0.57, 1.0)
local colBg = imgui.new.float[4](0.075, 0.075, 0.075, 0.97)
local sliderAlpha = imgui.new.float(0.97)
local sliderRounding = imgui.new.float(8.0)

local RESOURCE_PRICES = {
    ["Лён"]                    = { price = 15000,  source = "farm",    sub = "farm_flax" },
    ["Хлопок"]                 = { price = 20000,  source = "farm",    sub = "farm_cotton" },
    ["Редкая ткань"]           = { price = 100000, source = "farm",    sub = "farm_tkan" },
    ["Вода"]                   = { price = 30000,  source = "farm",    sub = "farm_water" },
    ["Краситель"]              = { price = 50000,  source = "farm",    sub = "farm_dye" },
    ["Дрова"]                  = { price = 150,    source = "sawmill", sub = "saw_firewood" },
    ["Качественная древесина"] = { price = 200000, source = "sawmill", sub = "saw_quality" },
    ["Камень"]                 = { price = 100000, source = "mine",    sub = "mine_stone" },
    ["Металл"]                 = { price = 320000, source = "mine",    sub = "mine_metal" },
    ["Бронза"]                 = { price = 11000,  source = "mine",    sub = "mine_bronze" },
    ["Серебро"]                = { price = 11000,  source = "mine",    sub = "mine_silver" },
    ["Золото"]                 = { price = 45000,  source = "mine",    sub = "mine_gold" }
}

local STOCKS = {
    [1080]  = { name = "Акция Arizona (AARRP)", ticker = "AARRP" },
    [10235] = { name = "Акция S&P 500 (SPX)", ticker = "SPX" },
    [10236] = { name = "Акция Apple (AAPL)", ticker = "AAPL" },
    [10237] = { name = "Акция Microsoft (MSFT)", ticker = "MSFT" },
    [10238] = { name = "Акция Amazon (AMZN)", ticker = "AMZN" },
    [10239] = { name = "Акция Alphabet (GOOGL)", ticker = "GOOGL" },
    [10240] = { name = "Акция Tesla (TSLA)", ticker = "TSLA" },
    [10241] = { name = "Акция Volkswagen ST (VOWG)", ticker = "VOWG" },
    [10242] = { name = "Акция Mercedes-Benz Group (MBG)", ticker = "MBG" },
    [10243] = { name = "Акция BMW (BMWKY)", ticker = "BMWKY" },
    [10244] = { name = "Акция Toyota (TM)", ticker = "TM" },
    [10245] = { name = "Акция SpaceX (SPACEX)", ticker = "SPACEX" },
    [10246] = { name = "Акция Nvidia (NVDA)", ticker = "NVDA" }
}

local PRICES_URL = "https://script.google.com/macros/s/AKfycbymtP5e8lhxgIGviOX0W2nZ3fSmFYWCceD4m5k1wqQkvrE8srrO3eQx9jL53EeO3ORO/exec?action=prices"
local PRICES_CACHE_PATH = CONFIG_DIR .. "ArzGoalTracker_prices.json"
local remotePrices = {}

local function loadPricesCache()
    if not json_ok then return end
    local f = io.open(PRICES_CACHE_PATH, "r")
    if f then
        local ok, data = pcall(json.decode, f:read("*a"))
        f:close()
        if ok and type(data) == "table" then
            remotePrices = data
        end
    end
end

local function fetchRemotePrices()
    if not json_ok then return end
    if not doesDirectoryExist(CONFIG_DIR) then createDirectory(CONFIG_DIR) end
    local tempFile = CONFIG_DIR .. "arz_prices_tmp.json"
    downloadUrlToFile(PRICES_URL, tempFile, function(id, status)
        if status == dlstatus.STATUS_ENDDOWNLOADDATA then
            local f = io.open(tempFile, "r")
            if f then
                local content = f:read("*a")
                f:close()
                os.remove(tempFile)
                local ok, data = pcall(json.decode, content)
                if ok and type(data) == "table" and next(data) then
                    remotePrices = data
                    local cf = io.open(PRICES_CACHE_PATH, "w")
                    if cf then cf:write(content); cf:close() end
                end
            end
        end
    end)
end

local function compareVersions(v1, v2)
    local function splitVer(v)
        local t = {}
        for num in tostring(v or "0"):gmatch("(%d+)") do
            table.insert(t, tonumber(num))
        end
        return t
    end
    local a, b = splitVer(v1), splitVer(v2)
    local len = math.max(#a, #b)
    for i = 1, len do
        local na, nb = a[i] or 0, b[i] or 0
        if na > nb then return 1 end
        if na < nb then return -1 end
    end
    return 0
end

local function downloadUpdate(info)
    if not info or not info.url or info.url == "" then return end
    if not doesDirectoryExist(CONFIG_DIR) then createDirectory(CONFIG_DIR) end
    local tmpScript = CONFIG_DIR .. "ArzGoalTracker_upd.tmp"
    local reqUrl = info.url .. (info.url:find("?", 1, true) and "&t=" or "?t=") .. os.time()
    updateStatusText = "Скачивание обновления v" .. tostring(info.version) .. "..."
    downloadUrlToFile(reqUrl, tmpScript, function(id, status)
        if status == dlstatus.STATUS_ENDDOWNLOADDATA then
            local f = io.open(tmpScript, "rb")
            if not f then
                updateStatusText = "Ошибка чтения временного файла"
                return
            end
            local content = f:read("*a")
            f:close()
            os.remove(tmpScript)
            if not content or #content < 1000 then
                updateStatusText = "Ошибка: скачан пустой файл"
                return
            end
            if #content < 200 and content:find("404: Not Found", 1, true) then
                updateStatusText = "Ошибка: файл не найден на GitHub (404)"
                return
            end
            if content:sub(1, 3) == "\239\187\191" then content = content:sub(4) end
            if content:find("\208\161\208\186\209\128\208\184\208\191\209\130", 1, true) then
                local res = {}
                local i, len = 1, #content
                while i <= len do
                    local b = content:byte(i)
                    if b < 128 then
                        table.insert(res, string.char(b))
                        i = i + 1
                    elseif b == 208 and i + 1 <= len then
                        local b2 = content:byte(i + 1)
                        if b2 == 129 then table.insert(res, string.char(168))
                        elseif b2 >= 144 and b2 <= 191 then table.insert(res, string.char(b2 + 48))
                        end
                        i = i + 2
                    elseif b == 209 and i + 1 <= len then
                        local b2 = content:byte(i + 1)
                        if b2 == 145 then table.insert(res, string.char(184))
                        elseif b2 >= 128 and b2 <= 143 then table.insert(res, string.char(b2 + 112))
                        end
                        i = i + 2
                    elseif b == 226 and i + 2 <= len then
                        local b2, b3 = content:byte(i + 1), content:byte(i + 2)
                        if b2 == 132 and b3 == 150 then table.insert(res, string.char(185)) -- №
                        elseif b2 == 128 and b3 == 162 then table.insert(res, string.char(149)) -- •
                        elseif b2 == 150 and b3 == 136 then table.insert(res, "#")
                        elseif b2 == 150 and b3 == 145 then table.insert(res, "-")
                        else table.insert(res, "?") end
                        i = i + 3
                    else
                        i = i + 1
                    end
                end
                content = table.concat(res)
            end
            local out, err = io.open(thisScript().path, "wb")
            if out then
                out:write(content)
                out:close()
                sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} Скрипт обновлён до версии {1AE591}v" .. tostring(info.version) .. "{FFFFFF}! Перезагрузка...", -1)
                updateStatusText = "Обновлено до v" .. tostring(info.version)
                lua_thread.create(function()
                    wait(800)
                    thisScript():reload()
                end)
            else
                updateStatusText = "Ошибка записи скрипта: " .. tostring(err)
            end
        elseif status == dlstatus.STATUS_DOWNLOADFAILED then
            updateStatusText = "Ошибка соединения при скачивании"
        end
    end)
end

local function checkForUpdates(manual)
    if updateChecking or not json_ok then return end
    if not doesDirectoryExist(CONFIG_DIR) then createDirectory(CONFIG_DIR) end
    updateChecking = true
    updateStatusText = "Проверка обновлений..."
    local tmpVer = CONFIG_DIR .. "arz_ver_tmp.json"
    local reqUrl = UPDATE_URL .. (UPDATE_URL:find("?", 1, true) and "&t=" or "?t=") .. os.time()
    downloadUrlToFile(reqUrl, tmpVer, function(id, status)
        if status == dlstatus.STATUS_ENDDOWNLOADDATA then
            updateChecking = false
            local f = io.open(tmpVer, "rb")
            if f then
                local content = f:read("*a")
                f:close()
                os.remove(tmpVer)
                local ok, data = pcall(json.decode, content)
                if ok and type(data) == "table" and data.version then
                    if compareVersions(data.version, SCRIPT_VERSION) > 0 then
                        updateAvailable = data
                        updateStatusText = "Доступна новая версия: v" .. tostring(data.version)
                        if cfg.autoUpdate ~= false and not manual then
                            showUpdatePrompt[0] = true
                        elseif manual then
                            showUpdatePrompt[0] = true
                            sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} Доступна версия {1AE591}v" .. tostring(data.version) .. "{FFFFFF}! Обновите в /tck -> Настройки.", -1)
                        end
                    else
                        updateAvailable = nil
                        updateStatusText = "Установлена актуальная версия (v" .. SCRIPT_VERSION .. ")"
                        if manual then
                            sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} У вас актуальная версия v" .. SCRIPT_VERSION, -1)
                        end
                    end
                    return
                end
            end
            updateStatusText = "Не удалось проверить обновления"
        elseif status == dlstatus.STATUS_DOWNLOADFAILED then
            updateChecking = false
            updateStatusText = "Ошибка соединения с GitHub"
        end
    end)
end

local function getStockPrice(itemId)
    local info = STOCKS[itemId]
    if remotePrices then
        local v = tonumber(remotePrices["stock_" .. itemId])
            or (info and tonumber(remotePrices["stock_" .. info.ticker]))
            or tonumber(remotePrices["stock_" .. itemId .. "_week"])
            or (info and tonumber(remotePrices["stock_" .. info.ticker .. "_week"]))
        if v and v > 0 then return v end
    end
    return cfg.defaultStockPrice or 150000
end

local function getFaIcon(name)
    return fa[name] or fa.STAR or ""
end

local function deepCopy(orig)
    local copy
    if type(orig) == "table" then
        copy = {}
        for k, v in next, orig, nil do
            copy[deepCopy(k)] = deepCopy(v)
        end
        setmetatable(copy, deepCopy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end

local function getPayDayTimer()
    local t = os.date("*t")
    local curSec = t.min * 60 + t.sec
    local targetSec = (t.min < 30) and (30 * 60) or (60 * 60)
    local rem = targetSec - curSec
    if rem < 0 then rem = 0 end
    return string.format("%02d:%02d", math.floor(rem / 60), rem % 60), rem
end

local function isViceCityServer()
    local ok, name = pcall(sampGetCurrentServerName)
    if ok and name and name:find("Vice City", 1, true) then
        return true
    end
    return false
end

local function formatMoneyStr(n, forceUnit)
    n = tonumber(n) or 0
    local useVC = (cfg.ui and cfg.ui.showInVC) or (cfg.ui and cfg.ui.autoViceTheme ~= false and isViceCityServer())
    if not forceUnit and useVC then
        local rate = tonumber(cfg.ui.vcRate) or 100
        if rate <= 0 then rate = 100 end
        local vc = math.floor(n / rate)
        local s = tostring(vc)
        local k
        while true do
            s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1.%2")
            if k == 0 then break end
        end
        return s .. " VC$"
    end
    local s = tostring(math.floor(n))
    local k
    while true do
        s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1.%2")
        if k == 0 then break end
    end
    return s .. (forceUnit or "$")
end

local function formatNumber(n)
    n = math.floor(tonumber(n) or 0)
    local formatted = tostring(n)
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1.%2")
        if k == 0 then break end
    end
    return formatted
end

local function stripColors(text)
    return (text or ""):gsub("{%x%x%x%x%x%x}", "")
end

local function parseMoney(str)
    if not str then return 0 end
    local cleaned = str:gsub("[%.%,%s%$]", "")
    return tonumber(cleaned) or 0
end

local function urlEncode(str)
    if not str then return "" end
    str = str:gsub("\n", "\r\n")
    str = str:gsub("([^%w %-%_%.%~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    str = str:gsub(" ", "+")
    return str
end

local function makeTextProgressBar(pct)
    local filled = math.floor((math.min(100, math.max(0, pct)) / 100) * 10 + 0.5)
    local bar = ""
    for i = 1, 10 do
        bar = bar .. (i <= filled and "-" or "-")
    end
    return string.format("%s %d%%", bar, math.floor(pct))
end

local function isSubParserEnabled(key)
    if not key or not cfg.subParsers then return true end
    if cfg.subParsers[key] == nil then return true end
    return cfg.subParsers[key]
end

local function isSourceEnabled(key)
    if key and key:match("^personal_account_") then
        key = "personal_account"
    end
    if not cfg.subParsers then cfg.subParsers = {} end
    if not cfg.stats then cfg.stats = deepCopy(DEFAULT_CONFIG.stats) end
    if not cfg.stats.byDay then cfg.stats.byDay = {} end
    if not cfg.stats.allSources then cfg.stats.allSources = {} end
    if not cfg.stats.bestDay then cfg.stats.bestDay = { date = "", money = 0 } end
    if not cfg.incomeSources then return true end
    if cfg.incomeSources[key] == nil then return true end
    return cfg.incomeSources[key]
end

local function getGoalAccountsStr(goal)
    if not goal.allowedAccounts then return nil end
    local accs = {}
    for i = 1, 6 do
        if goal.allowedAccounts[tostring(i)] then
            table.insert(accs, "№" .. i)
        end
    end
    if #accs == 0 then return nil end
    return table.concat(accs, ", ")
end

local function goalHasWorkSources(goal)
    if not goal.allowedSources then return true end
    for _, s in ipairs(INCOME_SOURCES_LIST) do
        if s.key ~= "personal_account" and goal.allowedSources[s.key] then
            return true
        end
    end
    return false
end

local function isGoalSourceAllowed(goal, sourceKey)
    if not sourceKey then return true end
    if sourceKey:match("^personal_account_") then
        local num = sourceKey:match("(%d+)$")
        if goal.allowedAccounts then
            return goal.allowedAccounts[tostring(num)] == true
        end
        return false
    end
    if not goal.allowedSources then return true end
    if sourceKey == "payday" then
        return goal.allowedSources.payday == true or goal.allowedSources.payday_salary == true or goal.allowedSources.payday_deposit == true
    end
    return goal.allowedSources[sourceKey] == true
end

local function getGoalSourcesLabel(goal)
    if goal.type == "az" then return "AZ-Coins" elseif goal.type ~= "auto" then return "Ручная" end
    local names = {}
    if goal.allowedSources then
        for _, s in ipairs(INCOME_SOURCES_LIST) do
            if s.key ~= "personal_account" and goal.allowedSources[s.key] then
                local cleanName = s.name:match("^[^%(]+"):gsub("%s+$", "")
                table.insert(names, cleanName)
            end
        end
    else
        table.insert(names, "Все заработки")
    end
    if goal.allowedAccounts then
        local accs = {}
        for i = 1, 6 do
            if goal.allowedAccounts[tostring(i)] then
                table.insert(accs, "№" .. i)
            end
        end
        if #accs > 0 then
            table.insert(names, "Счёт " .. table.concat(accs, ","))
        end
    end
    if #names == 0 then return "Нет источников" end
    if #names > 2 then
        return names[1] .. ", " .. names[2] .. " +" .. (#names - 2)
    end
    return table.concat(names, ", ")
end

local function ensureConfigDir()
    if not doesDirectoryExist(CONFIG_DIR) then
        createDirectory(CONFIG_DIR)
    end
end

local function saveConfig()
    if not json_ok then return end
    ensureConfigDir()
    local okEnc, encoded = pcall(json.encode, cfg, { indent = true })
    if not okEnc or type(encoded) ~= "string" or #encoded < 10 then return end

    local tmpPath = CONFIG_PATH .. ".tmp"
    local bakPath = CONFIG_PATH .. ".bak"
    local f = io.open(tmpPath, "wb")
    if f then
        f:write(encoded)
        f:flush()
        f:close()
        if doesFileExist(CONFIG_PATH) then
            os.remove(bakPath)
            os.rename(CONFIG_PATH, bakPath)
        end
        os.rename(tmpPath, CONFIG_PATH)
    end
end

local function loadConfig()
    cfg = deepCopy(DEFAULT_CONFIG)
    if json_ok then
        local paths = { CONFIG_PATH, CONFIG_PATH .. ".bak", CONFIG_PATH .. ".tmp" }
        for _, p in ipairs(paths) do
            local f = io.open(p, "rb")
            if f then
                local content = f:read("*a")
                f:close()
                if content and #content > 5 then
                    local ok, data = pcall(json.decode, content)
                    if ok and type(data) == "table" and data.goals then
                        for k, v in pairs(data) do
                            cfg[k] = v
                        end
                        break
                    end
                end
            end
        end
    end
    if not cfg.subParsers then cfg.subParsers = {} end
    if not cfg.stats then cfg.stats = deepCopy(DEFAULT_CONFIG.stats) end
    if not cfg.stats.byDay then cfg.stats.byDay = {} end
    if not cfg.stats.allSources then cfg.stats.allSources = {} end
    if not cfg.stats.bestDay then cfg.stats.bestDay = { date = "", money = 0 } end
    if not cfg.incomeSources then
        cfg.incomeSources = deepCopy(DEFAULT_CONFIG.incomeSources)
    end
    imgui.StrCopy(bufTgToken, cfg.telegram.token or "")
    imgui.StrCopy(bufTgChatId, cfg.telegram.chatId or "")
    imgui.StrCopy(bufBigThreshold, tostring(cfg.telegram.bigIncomeThreshold or 5000000))
    imgui.StrCopy(bufVcRate, tostring(cfg.ui.vcRate or 100))
    for i = 1, 4 do
        colAccent[i - 1] = cfg.ui.accent[i] or 1.0
        colBg[i - 1] = cfg.ui.bg[i] or 1.0
    end
    sliderAlpha[0] = cfg.ui.alpha or 0.97
    sliderRounding[0] = cfg.ui.rounding or 8.0
end

local function sendTelegramAsync(htmlText)
    local token = cfg.telegram.token
    local chatId = cfg.telegram.chatId
    if not token or token == "" or not chatId or chatId == "" then return end

    local utf8Text = u8(htmlText)
    local encoded = urlEncode(utf8Text)
    local url = string.format(
        "https://api.telegram.org/bot%s/sendMessage?chat_id=%s&parse_mode=HTML&text=%s",
        token, chatId, encoded
    )

    effil.thread(function(reqUrl)
        local ok, requests = pcall(require, "requests")
        if ok then
            pcall(requests.post, reqUrl)
        end
    end)(url)
end

local function notifyGoalProgress(goal, prevPct, newPct)
    if prevPct < 100 and newPct >= 100 and cfg.telegram.notifyComplete then
        local msg = string.format(
            "<b>Цель выполнена!</b>\n\n" ..
            "<b>%s</b>\n" ..
            "Прогресс: <code>%s</code>\n" ..
            "Итог: <b>%s</b> / <b>%s</b>",
            goal.title,
            makeTextProgressBar(100),
            formatNumber(goal.current) .. (goal.type == "auto" and "$" or (goal.type == "az" and " AZ" or "")),
            formatNumber(goal.target) .. (goal.type == "auto" and "$" or (goal.type == "az" and " AZ" or ""))
        )
        sendTelegramAsync(msg)
        if cfg.ui and cfg.ui.soundEnabled ~= false then pcall(addOneOffSound, 0, 0, 0, 1057) end
        return
    end

    if cfg.telegram.notifyMilestones then
        local checkpoints = {25, 50, 75}
        for _, cp in ipairs(checkpoints) do
            if prevPct < cp and newPct >= cp and not goal.milestones[tostring(cp)] then
                goal.milestones[tostring(cp)] = true
                local remain = math.max(0, goal.target - goal.current)
                local unit = goal.type == "auto" and "$" or (goal.type == "az" and " AZ" or "")
                local msg = string.format(
                    "<b>Контрольная точка (%d%%)</b>\n\n" ..
                    "<b>%s</b>\n" ..
                    "<code>%s</code>\n" ..
                    "Текущее: <b>%s%s</b>\n" ..
                    "Осталось: <b>%s%s</b>",
                    cp, goal.title, makeTextProgressBar(newPct),
                    formatNumber(goal.current), unit,
                    formatNumber(remain), unit
                )
                sendTelegramAsync(msg)
            end
        end
    end
end

local function checkAutoReset()
    if not cfg.autoReset then return end
    local curDay = os.date("%Y-%m-%d")
    local curWeek = os.date("%Y-%W")
    local curMonth = os.date("%Y-%m")
    local changed = false

    for _, g in ipairs(cfg.goals) do
        if g.period == "day" and cfg.lastReset.day ~= curDay then
            g.current = 0; g.pendingDeposit = 0; g.milestones = {}; g.history = {}; changed = true
        elseif g.period == "week" and cfg.lastReset.week ~= curWeek then
            g.current = 0; g.pendingDeposit = 0; g.milestones = {}; g.history = {}; changed = true
        elseif g.period == "month" and cfg.lastReset.month ~= curMonth then
            g.current = 0; g.pendingDeposit = 0; g.milestones = {}; g.history = {}; changed = true
        end
    end

    cfg.lastReset.day = curDay
    cfg.lastReset.week = curWeek
    cfg.lastReset.month = curMonth
    if changed then saveConfig() end
end

local function addIncome(amount, source, sourceKey)
    if not amount or amount <= 0 then return end
    if sourceKey and not isSourceEnabled(sourceKey) then return end

    sessionIncome = sessionIncome + amount
    local statKey = (sourceKey and sourceKey:match("^personal_account_")) and "personal_account" or (sourceKey or "other")
    sessionBySource[statKey] = (sessionBySource[statKey] or 0) + amount
    table.insert(sessionEvents, 1, { time = os.date("%H:%M:%S"), source = source or "Доход", amount = amount, key = statKey })
    local todayKey = os.date("%Y-%m-%d")
    cfg.stats = cfg.stats or deepCopy(DEFAULT_CONFIG.stats)
    cfg.stats.byDay[todayKey] = cfg.stats.byDay[todayKey] or { money = 0, az = 0, ops = 0, sources = {} }
    local dayRec = cfg.stats.byDay[todayKey]
    dayRec.money = (dayRec.money or 0) + amount
    dayRec.ops = (dayRec.ops or 0) + 1
    dayRec.sources[statKey] = dayRec.sources[statKey] or { sum = 0, count = 0 }
    dayRec.sources[statKey].sum = dayRec.sources[statKey].sum + amount
    dayRec.sources[statKey].count = dayRec.sources[statKey].count + 1
    dayRec.log = dayRec.log or {}
    table.insert(dayRec.log, 1, { time = os.date("%H:%M:%S"), source = source or "Доход", amount = amount, key = statKey, isAZ = false })
    if #dayRec.log > 50 then table.remove(dayRec.log) end
    cfg.stats.totalMoney = (cfg.stats.totalMoney or 0) + amount
    cfg.stats.totalOps = (cfg.stats.totalOps or 0) + 1
    cfg.stats.allSources[statKey] = cfg.stats.allSources[statKey] or { sum = 0, count = 0 }
    cfg.stats.allSources[statKey].sum = cfg.stats.allSources[statKey].sum + amount
    cfg.stats.allSources[statKey].count = cfg.stats.allSources[statKey].count + 1
    if dayRec.money > (cfg.stats.bestDay.money or 0) then
        cfg.stats.bestDay = { date = os.date("%d.%m.%Y"), money = dayRec.money }
    end
    if #sessionEvents > 12 then table.remove(sessionEvents) end

    if cfg.telegram.notifyBigIncome and amount >= (cfg.telegram.bigIncomeThreshold or 5000000) then
        sendTelegramAsync(string.format(
            "<b>Крупный заработок!</b>\nИсточник: <i>%s</i>\nСумма: <b>+%s$</b>",
            source or "Доход", formatNumber(amount)
        ))
    end

    local updated = false
    for _, g in ipairs(cfg.goals) do
        if g.type == "auto" and g.target > 0 and isGoalSourceAllowed(g, sourceKey) then
            local isAccEvent = sourceKey and sourceKey:match("^personal_account_")
            local accStr = getGoalAccountsStr(g)
            local hasWork = goalHasWorkSources(g)

            if isAccEvent then
                local credit = amount
                if hasWork then
                    credit = math.min(amount, g.pendingDeposit or 0)
                end
                if credit > 0 then
                    if hasWork then
                        g.pendingDeposit = math.max(0, (g.pendingDeposit or 0) - credit)
                    end
                    local prevPct = (g.current / g.target) * 100
                    g.current = g.current + credit
                    g.history = g.history or {}
                    table.insert(g.history, 1, { time = os.date("%H:%M:%S %d.%m"), source = (source or "Счёт") .. (hasWork and " (подтверждено)" or ""), amount = credit })
                    if #g.history > 50 then table.remove(g.history) end
                    notifyGoalProgress(g, prevPct, (g.current / g.target) * 100)
                    updated = true
                end
            elseif accStr then
                g.pendingDeposit = (g.pendingDeposit or 0) + amount
                g.history = g.history or {}
                table.insert(g.history, 1, { time = os.date("%H:%M:%S %d.%m"), source = (source or "Доход") .. " (в копилку)", amount = amount })
                if #g.history > 50 then table.remove(g.history) end
                updated = true
            else
                local prevPct = (g.current / g.target) * 100
                g.current = g.current + amount
                g.history = g.history or {}
                table.insert(g.history, 1, { time = os.date("%H:%M:%S %d.%m"), source = source or "Доход", amount = amount })
                if #g.history > 50 then table.remove(g.history) end
                notifyGoalProgress(g, prevPct, (g.current / g.target) * 100)
                updated = true
            end
        end
    end

    saveConfig()
end

local function addAZ(amount, source)
    if not amount or amount <= 0 then return end
    if not isSourceEnabled("az_coins") then return end
    sessionAZ = sessionAZ + amount
    table.insert(sessionEvents, 1, { time = os.date("%H:%M:%S"), source = (source or "AZ-Coins"), amount = amount, isAZ = true })
    local todayKey = os.date("%Y-%m-%d")
    cfg.stats = cfg.stats or deepCopy(DEFAULT_CONFIG.stats)
    cfg.stats.byDay[todayKey] = cfg.stats.byDay[todayKey] or { money = 0, az = 0, ops = 0, sources = {} }
    local dayRec = cfg.stats.byDay[todayKey]
    dayRec.az = (dayRec.az or 0) + amount
    dayRec.ops = (dayRec.ops or 0) + 1
    dayRec.sources["az_coins"] = dayRec.sources["az_coins"] or { sum = 0, count = 0 }
    dayRec.sources["az_coins"].sum = dayRec.sources["az_coins"].sum + amount
    dayRec.sources["az_coins"].count = dayRec.sources["az_coins"].count + 1
    dayRec.log = dayRec.log or {}
    table.insert(dayRec.log, 1, { time = os.date("%H:%M:%S"), source = source or "AZ-Coins", amount = amount, key = "az_coins", isAZ = true })
    if #dayRec.log > 50 then table.remove(dayRec.log) end
    cfg.stats.totalAZ = (cfg.stats.totalAZ or 0) + amount
    cfg.stats.totalOps = (cfg.stats.totalOps or 0) + 1
    cfg.stats.allSources["az_coins"] = cfg.stats.allSources["az_coins"] or { sum = 0, count = 0 }
    cfg.stats.allSources["az_coins"].sum = cfg.stats.allSources["az_coins"].sum + amount
    cfg.stats.allSources["az_coins"].count = cfg.stats.allSources["az_coins"].count + 1
    if #sessionEvents > 12 then table.remove(sessionEvents) end

    local updated = false
    for _, g in ipairs(cfg.goals) do
        if g.type == "az" and g.target > 0 then
            local prevPct = (g.current / g.target) * 100
            g.current = g.current + amount
            g.history = g.history or {}
            table.insert(g.history, 1, { time = os.date("%H:%M:%S %d.%m"), source = source or "AZ-Coins", amount = amount })
            if #g.history > 50 then table.remove(g.history) end
            notifyGoalProgress(g, prevPct, (g.current / g.target) * 100)
            updated = true
        end
    end
    saveConfig()
end

function sampev.onServerMessage(color, text)
    local clean = stripColors(text)
    if clean:match("^%[%d+%]") or clean:match("^%[.-%]%s*%w+_%w+") then
        return
    end

    local dropAzItemId = tonumber(clean:match("добавлен предмет:?%s*:item(%d+)[:.]"))
    if dropAzItemId == 731 then
        local afterItem = clean:match(":item%d+[:.](.*)$") or ""
        local qty = tonumber(afterItem:match("(%d+)")) or 1
        if rouletteActive then
            if isSubParserEnabled("az_roulette") then
                addAZ(qty, "Рулетки (AZ x" .. qty .. ")")
            end
        else
            if isSubParserEnabled("az_coins_item") then
                addAZ(qty, "Талон AZ Coins x" .. qty)
            end
        end
        return
    end

    if rouletteActive and clean:find("Талон:", 1, true) and clean:find("AZ Coins", 1, true) then
        local perOne = tonumber(clean:match("Талон:%s*%+(%d+)%s*AZ")) or 1
        local qty = tonumber(clean:match("%((%d+)%s*шт%.?%)")) or 1
        if isSubParserEnabled("az_roulette") then
            addAZ(perOne * qty, "Рулетки (AZ x" .. qty .. ")")
        end
        return
    end
    if rouletteActive and clean:find("Вы получили", 1, true) then
        local rAz = clean:match("%+?%s*(%d+)%s*AZ")
        if rAz then
            if isSubParserEnabled("az_roulette") then
                addAZ(tonumber(rAz), "Рулетки (AZ)")
            end
            return
        end
    end

    -- Парсинг AZ-Coins (PayDay, VIP, Монеты, Талоны, Пенсия)
    if clean:find("Баланс на донат", 1, true) then
        local pdAz = clean:match("%+%s*(%d+)%s*AZ")
        if pdAz and isSubParserEnabled("az_payday") then
            addAZ(tonumber(pdAz), "PayDay (AZ)")
        end
        return
    end
    if clean:find("пенсию бывшего администратора", 1, true) then
        local n = clean:match("размере (%d+) AZ")
        if n and isSubParserEnabled("az_pension") then
            addAZ(tonumber(n), "Пенсия (AZ)")
        end
        return
    end
    if clean:find("AZ COINS на баланс аккаунта", 1, true) then
        local n = clean:match("%+(%d+) AZ COINS")
        local lbl = clean:find("Монет Контейнера", 1, true) and "Монеты Контейнера" or (clean:find("Монет таксиста", 1, true) and "Монеты таксиста" or "Монеты (AZ COINS)")
        if n and isSubParserEnabled("az_coins_item") then
            addAZ(tonumber(n), lbl)
        end
        return
    end
    if clean:find("Талон:", 1, true) and clean:find("AZ Coins", 1, true) then
        local perOne = tonumber(clean:match("Талон:%s*%+(%d+)%s*AZ")) or 1
        local qty = tonumber(clean:match("%((%d+)%s*шт%.?%)")) or 1
        if isSubParserEnabled("az_coins_item") then
            addAZ(perOne * qty, "Талон AZ Coins x" .. qty)
        end
        return
    end
    if clean:find("Монету Новой Мафии", 1, true) then
        local n = clean:match("%+(%d+) AZ")
        if n and isSubParserEnabled("az_mafia") then
            addAZ(tonumber(n), "Монета Новой Мафии")
        end
        return
    end
    local azVip = clean:match("Вы получили (%d+) AZ")
    if azVip and not clean:find("донат", 1, true) then
        local vipLabel = clean:match("^%[([^%]]+)%]") or "VIP / Бонус"
        if isSubParserEnabled("az_vip") then
            addAZ(tonumber(azVip), vipLabel .. " (AZ)")
        end
        return
    end

    if clean:find("Общая заработная плата", 1, true) or clean:find("Получено с зарплаты", 1, true) then
        local sal = clean:match("(%d[%d%.%,]*)")
        if sal then
            if isSubParserEnabled("payday_salary") then addIncome(parseMoney(sal), "PayDay (Зарплата)", "payday") end
            return
        end
    end

    if clean:find("Дивидентный договор", 1, true) or clean:find("Дивидендный договор", 1, true) then
        local divSum = clean:match("%+.-(%d[%d%.%,]*)") or clean:match("получили.-(%d[%d%.%,]*)")
        if divSum then
            if isSubParserEnabled("payday_dividend") then addIncome(parseMoney(divSum), "PayDay (Дивидендный договор)", "payday") end
            return
        end
    end

    if clean:find("Текущая сумма на депозите", 1, true) or clean:find("Получено с депозита", 1, true) then
        local dep = clean:match("%+.-(%d[%d%.%,]*)") or clean:match("Получено с депозита.-(%d[%d%.%,]*)")
        if dep then
            if isSubParserEnabled("payday_deposit") then addIncome(parseMoney(dep), "PayDay (Депозит)", "payday") end
            return
        end
    end

    if clean:find("Вы пополнили личный сч", 1, true) then
        local accNum, accSum = clean:match("сч[её]т.-(%d+)%s+на.-(%d[%d%.%,]*)")
        if accNum and accSum then
            if isSubParserEnabled("acc_deposit") then addIncome(parseMoney(accSum), "Личный счёт №" .. accNum, "personal_account_" .. accNum) end
            return
        end
    end

    if clean:find("купил у вас", 1, true) and clean:find("вы получили", 1, true) then
        local sum = clean:match("вы получили.-(%d[%d%.%,]*)%s+от продажи")
        if sum then
            if isSubParserEnabled("shop_sell_msg") then addIncome(parseMoney(sum), "Продажа в лавке", "shop_sell") end
            return
        end
    end

    if clean:find("Вы успешно продали", 1, true) and clean:find("с продажи получили", 1, true) then
        local sum = clean:match("с продажи получили.-(%d[%d%.%,]*)")
        if sum then
            if isSubParserEnabled("buyer_sell_msg") then addIncome(parseMoney(sum), "Продажа скупу", "buyer_sell") end
            return
        end
    end

    local itemMarket = clean:match("^%[Item Market%].+начислено%s*%$?([%d%.%,]+)")
    if itemMarket then
        if isSubParserEnabled("rent_itemmarket") then addIncome(parseMoney(itemMarket), "Item Market", "rent") end
        return
    end
    local rent = clean:match("аренду игроку.+%s([%d%.%,]+)%$?")
    if rent then
        if isSubParserEnabled("rent_direct") then addIncome(parseMoney(rent), "Аренда", "rent") end
        return
    end

    local taxiPaid = clean:match("^%[Такси%] Клиент оплатил:%s*%S-([%d%.]+)")
    if taxiPaid then
        if isSubParserEnabled("taxi_order") then addIncome(parseMoney(taxiPaid), "Такси", "taxi") end
        return
    end
    local incPaid = clean:match("^%[Инкассатор%] Получено за обслуживание банкомата:.-(%d[%d%.]*)")
    if incPaid then
        if isSubParserEnabled("incass_atm") then addIncome(parseMoney(incPaid), "Инкассатор", "incass") end
        return
    end

    local earned = clean:match("Вы заработали%s*%$?([%d%.%,]+)")
        or clean:match("Вы получили%s*%$?([%d%.%,]+)%$?%s+за")
        or clean:match("Вы успешно продали бочку.+%s([%d%.%,]+)%$")
        or clean:match("чаевые в размере%s*%$?([%d%.%,]+)")
    if earned then
        if isSubParserEnabled("other_work") or isSubParserEnabled("other_oil") then addIncome(parseMoney(earned), "Работа / Рейс", "other") end
        return
    end

    local stockItemId = tonumber(clean:match("добавлен предмет:?%s*:item(%d+)[:.]"))
    if stockItemId and STOCKS[stockItemId] then
        local qty = tonumber(clean:match("%((%d+)%s*шт%.?%)")) or tonumber(clean:match("x(%d+)")) or 1
        local price = getStockPrice(stockItemId)
        if isSubParserEnabled("incass_stocks") then addIncome(qty * price, STOCKS[stockItemId].name .. " x" .. qty, "incass") end
        return
    end
    if clean:find("Вы забрали предмет", 1, true) then
        for sId, sInfo in pairs(STOCKS) do
            if clean:find(sInfo.ticker, 1, true) or clean:find(sInfo.name, 1, true) then
                local qty = tonumber(clean:match("%((%d+)%s*шт%.?%)")) or tonumber(clean:match("x(%d+)")) or 1
                if isSubParserEnabled("incass_stocks") then addIncome(qty * getStockPrice(sId), sInfo.name .. " x" .. qty, "incass") end
                return
            end
        end
    end

    for resName, info in pairs(RESOURCE_PRICES) do
        if clean:find(resName, 1, true) and (clean:find("добавлен предмет") or clean:find("получили") or clean:find("собрали") or clean:find("добыли")) then
            local qty = tonumber(clean:match("%((%d+)%s*шт%.?%)")) or tonumber(clean:match("x(%d+)")) or tonumber(clean:match("(%d+)%s*шт")) or 1
            if isSubParserEnabled(info.sub) then addIncome(qty * info.price, resName .. " x" .. qty, info.source) end
            return
        end
    end
end

function sampev.onShowDialog(id, style, title, button1, button2, text)
    if not rouletteActive then return end
    if text:find("Поздравляем с получением:", 1, true) then
        local cleanDlg = stripColors(text)
        local rAz = cleanDlg:match("(%d+)%s*AZ")
        if rAz and isSubParserEnabled("az_roulette") then
            addAZ(tonumber(rAz), "Рулетки (AZ)")
        end
    end
end

function onReceivePacket(id, bs)
    if id == 220 then
        raknetBitStreamReadInt8(bs)
        if raknetBitStreamReadInt8(bs) == 17 then
            raknetBitStreamReadInt32(bs)
            local lenCall = raknetBitStreamReadInt32(bs)
            if lenCall > 0 and lenCall < 16384 then
                local textCall = raknetBitStreamReadString(bs, lenCall)
                local eventCall, dataCall = textCall:match("window%.executeEvent%('([%w.]+)', (.*)%)")
                if eventCall == "event.setActiveView" and dataCall then
                    rouletteActive = dataCall:find("CrateRoulette", 1, true) and true or false
                end
            end
        end
    end
end


local function lerpVal(cur, target, speed, dt)
    return cur + (target - cur) * math.min(1.0, dt * speed)
end


local function getEffectiveAccent()
    if cfg.ui and cfg.ui.autoViceTheme ~= false and isViceCityServer() then
        return 0.88, 0.25, 0.78
    end
    return colAccent[0], colAccent[1], colAccent[2]
end

local function drawGlowRect(dl, p1, p2, rounding, r, g, b, intensity)
    local a = intensity or 0.12
    for layer = 1, 3 do
        local off = layer * 2.0
        local col = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r, g, b, a / layer))
        dl:AddRect(imgui.ImVec2(p1.x - off, p1.y - off), imgui.ImVec2(p2.x + off, p2.y + off), col, rounding + off, 0, 1.5)
    end
end

local function getKeyNameSafe(vk)
    local ok, name = pcall(vkeys.id_to_name, vk)
    if ok and name then return name end
    return "Key " .. tostring(vk)
end

local function getAccentU32(alpha)
    local ar, ag, ab = getEffectiveAccent()
    return imgui.ColorConvertFloat4ToU32(imgui.ImVec4(ar, ag, ab, alpha or 1.0))
end

local function drawPill(dl, pos, text, bgCol, borderCol, textCol)
    local ts = imgui.CalcTextSize(text)
    local w = ts.x + 14
    local h = 20
    dl:AddRectFilled(pos, imgui.ImVec2(pos.x + w, pos.y + h), bgCol, 6.0)
    if borderCol then
        dl:AddRect(pos, imgui.ImVec2(pos.x + w, pos.y + h), borderCol, 6.0, 0, 1.0)
    end
    dl:AddText(imgui.ImVec2(pos.x + 7, pos.y + 3), textCol, text)
    return w
end

local function drawGradientBar(dl, pos, w, h, pct, c1, c2)
    dl:AddRectFilled(pos, imgui.ImVec2(pos.x + w, pos.y + h), 0x26FFFFFF, h / 2)
    if pct > 0 then
        local fillW = math.max(h, w * (math.min(100, pct) / 100))
        local bStyle = (cfg.ui and cfg.ui.barStyle) or 1
        if bStyle == 2 then
            local glowC = bit.bor(bit.band(c1, 0x00FFFFFF), 0x38000000)
            dl:AddRectFilled(imgui.ImVec2(pos.x - 1, pos.y - 2), imgui.ImVec2(pos.x + fillW + 1, pos.y + h + 2), glowC, (h + 4) / 2)
            dl:AddRectFilledMultiColor(pos, imgui.ImVec2(pos.x + fillW, pos.y + h), c1, c2, c2, c1)
        elseif bStyle == 3 then
            dl:AddRectFilled(pos, imgui.ImVec2(pos.x + fillW, pos.y + h), c1, h / 2)
        else
            dl:AddRectFilledMultiColor(pos, imgui.ImVec2(pos.x + fillW, pos.y + h), c1, c2, c2, c1)
        end
    end
end

local function getPeriodMoney(period)
    local cur, tgt = 0, 0
    for _, g in ipairs(cfg.goals) do
        if g.period == period and g.type == "auto" then
            cur = cur + (g.current or 0)
            tgt = tgt + (g.target or 0)
        end
    end
    return cur, tgt
end

local function drawIconBadge(dl, center, radius, iconStr, r, g, b)
    local bgCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r, g, b, 0.16))
    local borderCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r, g, b, 0.55))
    local textCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r, g, b, 1.0))
    dl:AddCircleFilled(center, radius, bgCol, 28)
    dl:AddCircle(center, radius, borderCol, 28, 1.2)
    local ts = imgui.CalcTextSize(iconStr)
    dl:AddText(imgui.ImVec2(center.x - ts.x / 2, center.y - ts.y / 2), textCol, iconStr)
end

local function toggleSwitch(id, stateBool)
    local p = imgui.GetCursorScreenPos()
    local dl = imgui.GetWindowDrawList()
    local w, h = 38, 20
    local r = h / 2
    local clicked = imgui.InvisibleButton("##sw_" .. id, imgui.ImVec2(w, h))
    local on = stateBool[0]
    local bgCol = on and getAccentU32(1.0) or 0xFF333338
    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + h), bgCol, r)
    local knobX = on and (p.x + w - r) or (p.x + r)
    dl:AddCircleFilled(imgui.ImVec2(knobX, p.y + r), r - 2.5, 0xFFFFFFFF, 20)
    if clicked then
        stateBool[0] = not stateBool[0]
    end
    return clicked
end

local function applyStyle()
    local style = imgui.GetStyle()
    local colors = style.Colors
    local clr = imgui.Col
    local ImVec4 = imgui.ImVec4
    local acc = colAccent
    local bg = colBg

    style.WindowTitleAlign = imgui.ImVec2(0.5, 0.5)
    style.ScrollbarSize = 8.0
    style.WindowRounding = sliderRounding[0]
    style.ChildRounding = sliderRounding[0]
    style.FrameRounding = math.max(4.0, sliderRounding[0] - 2.0)
    style.PopupRounding = sliderRounding[0]
    style.FramePadding = imgui.ImVec2(8, 5)
    style.WindowPadding = imgui.ImVec2(0, 0)
    style.ItemSpacing = imgui.ImVec2(8.0, 6.0)
    style.ScrollbarRounding = 4.0
    style.GrabMinSize = 10.0
    style.GrabRounding = 4.0
    style.ButtonTextAlign = imgui.ImVec2(0.5, 0.5)

    colors[clr.Text]                 = ImVec4(0.95, 0.95, 0.95, 1.00)
    colors[clr.TextDisabled]         = ImVec4(0.52, 0.54, 0.56, 1.00)
    colors[clr.WindowBg]             = ImVec4(bg[0], bg[1], bg[2], sliderAlpha[0])
    colors[clr.ChildBg]              = ImVec4(0.10, 0.10, 0.10, 0.00)
    colors[clr.PopupBg]              = ImVec4(0.09, 0.09, 0.09, 0.98)
    colors[clr.Border]               = ImVec4(0.17, 0.18, 0.19, 1.00)
    colors[clr.BorderShadow]         = ImVec4(0.00, 0.00, 0.00, 0.00)
    colors[clr.FrameBg]              = ImVec4(0.14, 0.14, 0.15, 1.00)
    colors[clr.FrameBgHovered]       = ImVec4(0.20, 0.20, 0.22, 1.00)
    colors[clr.FrameBgActive]        = ImVec4(acc[0], acc[1], acc[2], 0.28)
    colors[clr.TitleBg]              = ImVec4(0.05, 0.05, 0.05, 1.00)
    colors[clr.TitleBgActive]        = ImVec4(0.07, 0.07, 0.07, 1.00)
    colors[clr.CheckMark]            = ImVec4(acc[0], acc[1], acc[2], 1.00)
    colors[clr.SliderGrab]           = ImVec4(acc[0], acc[1], acc[2], 0.90)
    colors[clr.SliderGrabActive]     = ImVec4(acc[0], acc[1], acc[2], 1.00)
    colors[clr.Button]               = ImVec4(0.15, 0.16, 0.17, 1.00)
    colors[clr.ButtonHovered]        = ImVec4(acc[0], acc[1], acc[2], 0.30)
    colors[clr.ButtonActive]         = ImVec4(acc[0], acc[1], acc[2], 0.50)
    colors[clr.Header]               = ImVec4(0.16, 0.16, 0.18, 1.00)
    colors[clr.HeaderHovered]        = ImVec4(acc[0], acc[1], acc[2], 0.25)
    colors[clr.HeaderActive]         = ImVec4(acc[0], acc[1], acc[2], 0.45)
    colors[clr.Separator]            = ImVec4(0.16, 0.16, 0.18, 1.00)
    colors[clr.PlotHistogram]        = ImVec4(acc[0], acc[1], acc[2], 0.92)
    colors[clr.ScrollbarBg]          = ImVec4(0.04, 0.04, 0.04, 0.40)
    colors[clr.ScrollbarGrab]        = ImVec4(0.22, 0.22, 0.24, 1.00)
    colors[clr.ScrollbarGrabHovered] = ImVec4(0.32, 0.32, 0.35, 1.00)
    colors[clr.ScrollbarGrabActive]  = ImVec4(acc[0], acc[1], acc[2], 1.00)
end

local function drawRingChart(center, radius, thickness, pct, label, sublabel)
    local dl = imgui.GetWindowDrawList()
    local acc = getAccentU32(1.0)
    local bgCol = 0x1AFFFFFF

    dl:AddCircle(center, radius, bgCol, 48, thickness)
    if pct > 0 then
        local startAngle = -math.pi / 2
        local endAngle = startAngle + (math.min(100, pct) / 100) * (2 * math.pi)
        dl:PathArcTo(center, radius, startAngle, endAngle, 48)
        dl:PathStroke(acc, 0, thickness)
    end

    local pctText = string.format("%d%%", math.floor(pct))
    local ts = imgui.CalcTextSize(pctText)
    dl:AddText(imgui.ImVec2(center.x - ts.x / 2, center.y - ts.y / 2 - 6), 0xFFFFFFFF, pctText)

    local ls = imgui.CalcTextSize(u8(label))
    dl:AddText(imgui.ImVec2(center.x - ls.x / 2, center.y + radius + 10), 0xFFCCCCCC, u8(label))
    if sublabel then
        local ss = imgui.CalcTextSize(u8(sublabel))
        dl:AddText(imgui.ImVec2(center.x - ss.x / 2, center.y + 8), 0xFF999999, u8(sublabel))
    end
end

local function getPeriodStats(period)
    local count, done, sumPct = 0, 0, 0
    for _, g in ipairs(cfg.goals) do
        if g.period == period then
            count = count + 1
            local p = g.target > 0 and math.min(100, (g.current / g.target) * 100) or 0
            sumPct = sumPct + p
            if p >= 100 then done = done + 1 end
        end
    end
    return count, done, count > 0 and (sumPct / count) or 0
end

local function openGoalModal(goal)
    if goal then
        editGoalId = goal.id
        imgui.StrCopy(bufTitle, u8(goal.title))
        imgui.StrCopy(bufDesc, u8(goal.description or ""))
        imgui.StrCopy(bufDeadline, u8(goal.deadline or ""))
        imgui.StrCopy(bufTarget, formatNumber(goal.target))
        bufPeriod[0] = goal.period == "day" and 0 or (goal.period == "week" and 1 or 2)
        bufType[0] = goal.type == "auto" and 0 or (goal.type == "az" and 1 or 2)
        for i = 1, 6 do
            bufAllowedAccounts[i] = goal.allowedAccounts and (goal.allowedAccounts[tostring(i)] == true) or false
        end
        for _, s in ipairs(INCOME_SOURCES_LIST) do
            if goal.allowedSources then
                bufAllowedSources[s.key] = (goal.allowedSources[s.key] == true) or (s.key == "payday" and (goal.allowedSources.payday_salary == true or goal.allowedSources.payday_deposit == true))
            else
                bufAllowedSources[s.key] = true
            end
        end
    else
        editGoalId = nil
        imgui.StrCopy(bufTitle, "")
        imgui.StrCopy(bufDesc, "")
        imgui.StrCopy(bufDeadline, "")
        imgui.StrCopy(bufTarget, "10.000.000")
        bufPeriod[0] = math.min(2, currentTab - 1)
        bufType[0] = 0
        for i = 1, 6 do
            bufAllowedAccounts[i] = false
        end
        for _, s in ipairs(INCOME_SOURCES_LIST) do
            bufAllowedSources[s.key] = true
        end
    end
    showAddModal[0] = true
end

local function openAmountModal(goal)
    amountGoalId = goal.id
    imgui.StrCopy(bufAddAmount, "")
    showAmountModal[0] = true
end

local function renderGoalsTab(period)
    local cnt, done, avgPct = getPeriodStats(period)

    local pCur, pTgt = getPeriodMoney(period)
    local pRemain = math.max(0, pTgt - pCur)

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.09, 0.095, 0.105, 1.0))
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.45))
    imgui.BeginChild("PeriodSummaryCard", imgui.ImVec2(0, 86), true)
    imgui.PopStyleColor(2)

    local sumDl = imgui.GetWindowDrawList()
    local sumSp = imgui.GetCursorScreenPos()
    drawRingChart(imgui.ImVec2(sumSp.x + 42, sumSp.y + 42), 26, 5, avgPct, "", nil)

    imgui.SetCursorPos(imgui.ImVec2(84, 12))
    imgui.TextDisabled("%s", u8("Выполнено целей: " .. done .. " из " .. cnt))
    imgui.SameLine(0, 18)
    imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", u8("За сессию: +") .. formatMoneyStr(sessionIncome) .. (sessionAZ > 0 and (" | +" .. formatNumber(sessionAZ) .. " AZ") or ""))

    imgui.SetCursorPos(imgui.ImVec2(84, 34))
    if pTgt > 0 then
        imgui.TextColored(imgui.ImVec4(0.95, 0.95, 0.98, 1.0), "%s", u8("Накоплено: " .. formatNumber(pCur) .. "$ / " .. formatNumber(pTgt) .. "$"))
        imgui.SameLine(0, 14)
        imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.20, 1.0), "%s", u8("Осталось: " .. formatNumber(pRemain) .. "$"))
    else
        imgui.TextDisabled(u8"Добавьте автоматическую цель, чтобы отслеживать сумму периода")
    end

    imgui.SetCursorPos(imgui.ImVec2(84, 54))
    if imgui.Button(fa.PLUS .. u8" Добавить цель", imgui.ImVec2(145, 26)) then
        openGoalModal(nil)
    end
    imgui.SameLine()
    local viewLabel = cfg.viewMode == "cards" and (fa.TABLE .. u8" Таблица") or ((fa.TABLE_CELLS_LARGE or fa.LIST or "") .. u8" Карточки")
    if imgui.Button(viewLabel, imgui.ImVec2(115, 26)) then
        cfg.viewMode = cfg.viewMode == "cards" and "table" or "cards"
        saveConfig()
    end
    imgui.SameLine()
    if imgui.Button(fa.ROTATE_LEFT .. u8" Сбросить", imgui.ImVec2(115, 26)) then
        for _, g in ipairs(cfg.goals) do
            if g.period == period then
                g.current = 0; g.pendingDeposit = 0; g.milestones = {}; g.history = {}
            end
        end
        saveConfig()
    end
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 4))
    imgui.BeginChild("GoalsList", imgui.ImVec2(0, 0), false)

    if cfg.viewMode == "table" then
        local availW = imgui.GetContentRegionAvail().x
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("GoalsTableWrap", imgui.ImVec2(0, 0), true)
        imgui.PopStyleColor()

        local dl = imgui.GetWindowDrawList()
        local x0 = imgui.GetCursorScreenPos().x
        local cTitle = 14
        local cDesc  = 175
        local cTerm  = 285
        local cProg  = 358
        local cPct   = availW - 185
        local cAct   = availW - 128

        imgui.SetCursorPos(imgui.ImVec2(cTitle, 10))
        imgui.TextDisabled("%s", u8"Цель")
        imgui.SameLine(cDesc);  imgui.TextDisabled("%s", u8"Описание")
        imgui.SameLine(cTerm);  imgui.TextDisabled("%s", u8"Срок")
        imgui.SameLine(cProg);  imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", u8"• Прогресс")
        imgui.SameLine(cPct);   imgui.TextColored(imgui.ImVec4(0.35, 0.72, 0.95, 1.0), "%s", u8"• %")
        imgui.SameLine(cAct);   imgui.TextDisabled("%s", u8"Действия")
        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.Separator()

        local rowIdx = 0
        for idx, g in ipairs(cfg.goals) do
            if g.period == period then
                rowIdx = rowIdx + 1
                local pct = g.target > 0 and math.min(100, (g.current / g.target) * 100) or 0
                local unit = g.type == "auto" and "$" or (g.type == "az" and " AZ" or "")
                local titleTxt = g.title
                if #titleTxt > 20 then titleTxt = titleTxt:sub(1, 18) .. ".." end
                local descText = (g.description and g.description ~= "") and g.description or "-"
                if #descText > 14 then descText = descText:sub(1, 12) .. ".." end
                local dlText = (g.deadline and g.deadline ~= "") and g.deadline or (g.period == "day" and "День" or (g.period == "week" and "Неделя" or "Месяц"))
                local rem = math.max(0, g.target - g.current)

                local rowStart = imgui.GetCursorScreenPos()
                local rowH = 52
                local isRowHov = imgui.IsMouseHoveringRect(imgui.ImVec2(x0 + 4, rowStart.y), imgui.ImVec2(x0 + availW - 4, rowStart.y + rowH), false)
                local rowBg = isRowHov and 0x14FFFFFF or ((rowIdx % 2 == 0) and 0x08FFFFFF or 0x02FFFFFF)
                dl:AddRectFilled(imgui.ImVec2(x0 + 6, rowStart.y + 2), imgui.ImVec2(x0 + availW - 6, rowStart.y + rowH - 2), rowBg, 6.0)
                if isRowHov then
                    dl:AddRect(imgui.ImVec2(x0 + 6, rowStart.y + 2), imgui.ImVec2(x0 + availW - 6, rowStart.y + rowH - 2), getAccentU32(0.45), 6.0, 0, 1.0)
                end

                local dotCol = g.type == "auto" and getAccentU32(1.0) or (g.type == "az" and 0xFFFBBF24 or 0xFF60A5FA)
                dl:AddCircleFilled(imgui.ImVec2(x0 + cTitle + 4, rowStart.y + 17), 3.5, dotCol, 12)

                imgui.SetCursorPos(imgui.ImVec2(cTitle + 13, imgui.GetCursorPosY() + 8))
                imgui.Text("%s", u8(titleTxt))

                imgui.SameLine(cDesc)
                imgui.TextDisabled("%s", u8(descText))

                imgui.SameLine(cTerm)
                local pillPos = imgui.GetCursorScreenPos()
                drawPill(dl, imgui.ImVec2(pillPos.x - 2, pillPos.y - 2), u8(dlText), 0x16FFFFFF, 0x28FFFFFF, 0xFFDDDDDD)

                imgui.SameLine(cProg)
                local progPos = imgui.GetCursorScreenPos()
                local progTxt = string.format("%s / %s%s", formatNumber(g.current), formatNumber(g.target), unit)
                local progCol = pct >= 100 and imgui.ImVec4(0.18, 0.84, 0.45, 1.0) or imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0)
                imgui.TextColored(progCol, "%s", progTxt)
                local barW = math.max(80, cPct - cProg - 16)
                drawGradientBar(dl, imgui.ImVec2(progPos.x, progPos.y + 19), barW, 6, pct, pct >= 100 and 0xFF10B981 or getAccentU32(0.95), pct >= 100 and 0xFF34D399 or 0xFF38BDF8)

                imgui.SameLine(cPct)
                local pctPos = imgui.GetCursorScreenPos()
                local pctStr = string.format("%.1f%%", pct)
                local pBg = pct >= 100 and 0x242ED573 or 0x1E3B82F6
                local pBd = pct >= 100 and 0x772ED573 or 0x663B82F6
                local pTc = pct >= 100 and 0xFF2ED573 or 0xFF60A5FA
                drawPill(dl, imgui.ImVec2(pctPos.x - 4, pctPos.y - 2), pctStr, pBg, pBd, pTc)

                imgui.SameLine(cAct)
                imgui.PushIDInt(g.id)
                local inHud = g.inOverlay == true
                if inHud then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.45)) end
                if imgui.SmallButton(inHud and (fa.EYE or "HUD") or (fa.EYE_SLASH or "HUD")) then
                    g.inOverlay = not inHud
                    saveConfig()
                end
                if inHud then imgui.PopStyleColor() end
                imgui.SameLine(0, 4)
                if imgui.SmallButton(u8"Ввод") then openAmountModal(g) end
                imgui.SameLine(0, 4)
                if g.type == "manual" then
                    if imgui.SmallButton("+") then
                        local prev = pct
                        g.current = g.current + 1
                        notifyGoalProgress(g, prev, (g.current / g.target) * 100)
                        saveConfig()
                    end
                    imgui.SameLine(0, 4)
                end
                if imgui.SmallButton(fa.PEN) then openGoalModal(g) end
                imgui.SameLine(0, 4)
                if imgui.SmallButton(fa.TRASH) then
                    table.remove(cfg.goals, idx)
                    saveConfig()
                    imgui.PopID()
                    break
                end
                imgui.PopID()

                imgui.SetCursorPosX(cTitle + 13)
                imgui.TextDisabled("%s", u8(getGoalSourcesLabel(g) .. "  •  Осталось: " .. formatNumber(rem) .. unit))
                imgui.Dummy(imgui.ImVec2(0, 8))

                if isRowHov and not imgui.IsAnyItemHovered() then
                    imgui.BeginTooltip()
                    imgui.Dummy(imgui.ImVec2(0, 4))
                    imgui.Indent(10)
                    imgui.Text("%s", u8(g.title .. "   "))
                    if g.description and g.description ~= "" then
                        imgui.TextDisabled("%s", u8("Описание: " .. g.description .. "   "))
                    end
                    imgui.TextColored(progCol, "%s", u8("Осталось: " .. formatNumber(rem) .. unit .. "   "))
                    imgui.Unindent(10)
                    imgui.Dummy(imgui.ImVec2(0, 4))
                    imgui.EndTooltip()
                end
            end
        end
        imgui.EndChild()
    else
        for idx, g in ipairs(cfg.goals) do
            if g.period == period then
                local pct = g.target > 0 and math.min(100, (g.current / g.target) * 100) or 0
                local unit = g.type == "auto" and "$" or (g.type == "az" and " AZ" or "")
                local isExp = expandedGoals[g.id] == true
                local histCount = (g.history and #g.history or 0)
                local extraLines = ((g.description and g.description ~= "") and 1 or 0) + ((g.deadline and g.deadline ~= "") and 1 or 0)
                local pend = g.pendingDeposit or 0
                local pendH = pend > 0 and 18 or 0
                local rowsShown = math.min(6, math.max(1, histCount))
                local metaH = ((g.description and g.description ~= "") or (g.deadline and g.deadline ~= "")) and 26 or 0
                local targetH = isExp and (104 + pendH + metaH + rowsShown * 24) or (88 + pendH)
                if not animCardH[g.id] then animCardH[g.id] = targetH end
                animCardH[g.id] = lerpVal(animCardH[g.id], targetH, 14.0, 0.016)
                local cardH = math.floor(animCardH[g.id] + 0.5)
                if not animGoalPct[g.id] then animGoalPct[g.id] = pct end
                animGoalPct[g.id] = lerpVal(animGoalPct[g.id], pct, 10.0, 0.016)
                local dispPct = animGoalPct[g.id]

                imgui.PushIDInt(g.id)
                local cardCursor = imgui.GetCursorScreenPos()
                local cardAvailW = imgui.GetContentRegionAvail().x
                local isCardHov = imgui.IsMouseHoveringRect(cardCursor, imgui.ImVec2(cardCursor.x + cardAvailW, cardCursor.y + cardH), false)
                local ar, ag, ab = getEffectiveAccent()
                imgui.PushStyleColor(imgui.Col.ChildBg, isCardHov and imgui.ImVec4(0.115, 0.118, 0.128, 1.0) or imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
                if pct >= 100 then
                    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.18, 0.84, 0.45, isCardHov and 0.90 or 0.65))
                elseif isCardHov then
                    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(ar, ag, ab, 0.65))
                else
                    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.18, 0.19, 0.21, 1.0))
                end
                imgui.BeginChild("Card_" .. g.id, imgui.ImVec2(0, cardH), true)
                imgui.PopStyleColor(2)
                if pct >= 100 then
                    local cdl = imgui.GetWindowDrawList()
                    local cwp = imgui.GetWindowPos()
                    local pulse = 0.10 + 0.08 * math.sin(os.clock() * 3.5)
                    drawGlowRect(cdl, cwp, imgui.ImVec2(cwp.x + imgui.GetWindowWidth(), cwp.y + cardH), 8.0, 0.18, 0.84, 0.45, pulse)
                end

                local sp = imgui.GetCursorScreenPos()
                local dl = imgui.GetWindowDrawList()
                local cardW = imgui.GetWindowWidth()
                if pct >= 100 then
                    drawIconBadge(dl, imgui.ImVec2(sp.x + 26, sp.y + 32), 16, getFaIcon("CHECK"), 0.18, 0.84, 0.45)
                elseif g.type == "auto" then
                    drawIconBadge(dl, imgui.ImVec2(sp.x + 26, sp.y + 32), 16, getFaIcon("BULLSEYE"), colAccent[0], colAccent[1], colAccent[2])
                elseif g.type == "az" then
                    drawIconBadge(dl, imgui.ImVec2(sp.x + 26, sp.y + 32), 16, getFaIcon("COINS"), 0.95, 0.72, 0.15)
                else
                    drawIconBadge(dl, imgui.ImVec2(sp.x + 26, sp.y + 32), 16, getFaIcon("LIST_CHECK"), 0.25, 0.65, 0.95)
                end

                imgui.SetCursorPos(imgui.ImVec2(54, 10))
                if imgui.Selectable(u8((isExp and "v  " or ">  ") .. g.title), false, 0, imgui.ImVec2(cardW - 275, 20)) then
                    expandedGoals[g.id] = not isExp
                end

                imgui.SameLine(cardW - 215)
                local inHud = g.inOverlay == true
                if inHud then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.45)) end
                if imgui.SmallButton(inHud and (fa.EYE or "HUD") or (fa.EYE_SLASH or "HUD")) then
                    g.inOverlay = not inHud
                    saveConfig()
                end
                if inHud then imgui.PopStyleColor() end
                imgui.SameLine()
                if imgui.SmallButton(u8"Ввод") then openAmountModal(g) end
                imgui.SameLine()
                if g.type == "manual" then
                    if imgui.SmallButton("+1") then
                        local prev = pct
                        g.current = g.current + 1
                        notifyGoalProgress(g, prev, (g.current / g.target) * 100)
                        saveConfig()
                    end
                    imgui.SameLine()
                    if imgui.SmallButton("-1") and g.current > 0 then
                        g.current = g.current - 1
                        saveConfig()
                    end
                    imgui.SameLine()
                end
                if imgui.SmallButton(fa.PEN) then openGoalModal(g) end
                imgui.SameLine()
                if imgui.SmallButton(fa.TRASH) then
                    table.remove(cfg.goals, idx)
                    saveConfig()
                    imgui.EndChild()
                    imgui.PopID()
                    break
                end

                imgui.SetCursorPos(imgui.ImVec2(54, 31))
                local pTagPos = imgui.GetCursorScreenPos()
                local tagTxt = g.type == "auto" and u8"АВТО" or (g.type == "az" and u8"АВТО AZ" or u8"РУЧНАЯ")
                local tagBg = g.type == "auto" and getAccentU32(0.18) or (g.type == "az" and 0x24F59E0B or 0x283585F5)
                local tagBd = g.type == "auto" and getAccentU32(0.55) or (g.type == "az" and 0x77F59E0B or 0x803585F5)
                local tagTc = g.type == "auto" and getAccentU32(1.0) or (g.type == "az" and 0xFFFBBF24 or 0xFF60A5FA)
                local tw1 = drawPill(dl, pTagPos, tagTxt, tagBg, tagBd, tagTc)

                local rem = math.max(0, g.target - g.current)
                local remTxt = pct >= 100 and u8"ВЫПОЛНЕНО" or u8("Осталось: " .. formatNumber(rem) .. unit)
                local remBg = pct >= 100 and 0x282ED573 or 0x22F59E0B
                local remBd = pct >= 100 and 0x882ED573 or 0x77F59E0B
                local remTc = pct >= 100 and 0xFF2ED573 or 0xFFFBBF24
                local tw2 = drawPill(dl, imgui.ImVec2(pTagPos.x + tw1 + 6, pTagPos.y), remTxt, remBg, remBd, remTc)

                imgui.SetCursorPos(imgui.ImVec2(54 + tw1 + tw2 + 16, 33))
                imgui.TextDisabled("%s", u8(getGoalSourcesLabel(g)))
                local progStr = string.format("%s / %s%s (%.1f%%)", formatNumber(g.current), formatNumber(g.target), unit, pct)
                imgui.SameLine(cardW - 16 - imgui.CalcTextSize(progStr).x)
                imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", progStr)

                imgui.SetCursorPos(imgui.ImVec2(54, 56))
                local bp = imgui.GetCursorScreenPos()
                local bw = cardW - 70
                local cStart = pct >= 100 and 0xFF10B981 or getAccentU32(0.95)
                local cEnd   = pct >= 100 and 0xFF34D399 or 0xFF38BDF8
                drawGradientBar(dl, bp, bw, 8, dispPct, cStart, cEnd)
                if pend > 0 then
                    local accStr = getGoalAccountsStr(g) or "счёт"
                    imgui.SetCursorPos(imgui.ImVec2(54, 68))
                    imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", u8(string.format("Пополнить %s: +%s$", accStr, formatNumber(pend))))
                end

                if isExp then
                    imgui.SetCursorPosY(74 + pendH)
                    imgui.Separator()
                    if metaH > 0 then
                        imgui.SetCursorPos(imgui.ImVec2(54, 78 + pendH))
                        if g.deadline and g.deadline ~= "" then
                            local dp = imgui.GetCursorScreenPos()
                            local dlTxt = u8("Срок: " .. g.deadline)
                            local dw = imgui.CalcTextSize(dlTxt).x + 14
                            dl:AddRectFilled(imgui.ImVec2(dp.x, dp.y), imgui.ImVec2(dp.x + dw, dp.y + 19), 0x18FFFFFF, 5.0)
                            dl:AddRect(imgui.ImVec2(dp.x, dp.y), imgui.ImVec2(dp.x + dw, dp.y + 19), 0x28FFFFFF, 5.0)
                            dl:AddText(imgui.ImVec2(dp.x + 7, dp.y + 2), 0xFFCCCCCC, dlTxt)
                            if g.description and g.description ~= "" then
                                imgui.SetCursorPos(imgui.ImVec2(54 + dw + 10, 80 + pendH))
                                imgui.TextDisabled("%s", u8(g.description))
                            end
                        elseif g.description and g.description ~= "" then
                            imgui.TextDisabled("%s", u8(g.description))
                        end
                        imgui.SetCursorPosY(78 + pendH + metaH)
                    else
                        imgui.SetCursorPosY(78 + pendH)
                    end
                    if histCount == 0 then
                        imgui.SetCursorPosX(54)
                        imgui.TextDisabled(u8"История начислений пока пуста")
                    else
                        for hIdx = 1, math.min(6, histCount) do
                            local h = g.history[hIdx]
                            imgui.SetCursorPosX(54)
                            local rp = imgui.GetCursorScreenPos()
                            local rw = cardW - 70
                            dl:AddRectFilled(rp, imgui.ImVec2(rp.x + rw, rp.y + 21), (hIdx % 2 == 1) and 0x0CFFFFFF or 0x05FFFFFF, 5.0)
                            dl:AddRectFilled(imgui.ImVec2(rp.x + 4, rp.y + 2), imgui.ImVec2(rp.x + 104, rp.y + 19), 0x16FFFFFF, 4.0)
                            dl:AddText(imgui.ImVec2(rp.x + 10, rp.y + 3), 0xFFAAAAAA, h.time)
                            dl:AddText(imgui.ImVec2(rp.x + 112, rp.y + 3), 0xFFEEEEEE, u8(h.source))
                            local sumStr = "+" .. formatNumber(h.amount) .. unit
                            local sw = imgui.CalcTextSize(sumStr).x
                            dl:AddText(imgui.ImVec2(rp.x + rw - sw - 8, rp.y + 3), getAccentU32(1.0), sumStr)
                            imgui.Dummy(imgui.ImVec2(rw, 23))
                        end
                    end
                end
                imgui.EndChild()
                imgui.PopID()
            end
        end
    end

    imgui.EndChild()
end

local function renderIncomeSourcesTab()
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("SourcesHeaderCard", imgui.ImVec2(0, 56), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8"Фильтр источников заработка")
    imgui.SetCursorPos(imgui.ImVec2(14, 30))
    imgui.TextDisabled(u8"Отключите ненужные источники, чтобы они не засчитывались в цели")
    imgui.SameLine(imgui.GetWindowWidth() - 270)
    imgui.SetCursorPosY(14)
    if imgui.Button(u8"Включить все", imgui.ImVec2(120, 28)) then
        for _, s in ipairs(INCOME_SOURCES_LIST) do cfg.incomeSources[s.key] = true end
        saveConfig()
    end
    imgui.SameLine()
    if imgui.Button(u8"Отключить все", imgui.ImVec2(125, 28)) then
        for _, s in ipairs(INCOME_SOURCES_LIST) do cfg.incomeSources[s.key] = false end
        saveConfig()
    end
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 4))
    imgui.BeginChild("SourcesGrid", imgui.ImVec2(0, 0), false)
    local availW = imgui.GetContentRegionAvail().x
    local cols = 2
    local cardW = (availW - 10) / cols

    for idx, s in ipairs(INCOME_SOURCES_LIST) do
        local enabled = isSourceEnabled(s.key)
        local cb = imgui.new.bool(enabled)
        local sumVal = s.isAZ and sessionAZ or (sessionBySource[s.key] or 0)

        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("Src_" .. s.key, imgui.ImVec2(cardW, 74), true)
        imgui.PopStyleColor()

        local sp = imgui.GetCursorScreenPos()
        local dl = imgui.GetWindowDrawList()
        drawIconBadge(dl, imgui.ImVec2(sp.x + 26, sp.y + 36), 16, getFaIcon(s.icon), s.color[1], s.color[2], s.color[3])

        imgui.SetCursorPos(imgui.ImVec2(54, 12))
        imgui.Text(u8(s.name))
        imgui.SetCursorPos(imgui.ImVec2(54, 32))
        imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", formatNumber(sumVal) .. (s.isAZ and " AZ" or "$"))
        imgui.SetCursorPos(imgui.ImVec2(54, 50))
        imgui.TextDisabled(u8(s.desc))

        imgui.SetCursorPos(imgui.ImVec2(cardW - 82, 13))
        if imgui.SmallButton((fa.GEAR or fa.SLIDERS or "...") .. "##cfg_" .. s.key) then
            parserModalSource = s
            showParserModal[0] = true
        end
        imgui.SetCursorPos(imgui.ImVec2(cardW - 50, 14))
        if toggleSwitch("src_" .. s.key, cb) then
            cfg.incomeSources[s.key] = cb[0]
            saveConfig()
        end
        imgui.EndChild()

        if idx % cols ~= 0 then
            imgui.SameLine(0, 10)
        end
    end
    imgui.EndChild()
end

local function renderChartsTab()
    local dCnt, dDone, dPct = getPeriodStats("day")
    local wCnt, wDone, wPct = getPeriodStats("week")
    local mCnt, mDone, mPct = getPeriodStats("month")

    local totalGoals = #cfg.goals
    local totalDone = dDone + wDone + mDone
    local totalPct = totalGoals > 0 and (totalDone / totalGoals) * 100 or 0

    local todayKey = os.date("%Y-%m-%d")
    local todayRec = cfg.stats and cfg.stats.byDay and cfg.stats.byDay[todayKey]
    local todayMoney = todayRec and (todayRec.money or 0) or 0
    local todayAZ = todayRec and (todayRec.az or 0) or 0
    local todaySources = todayRec and todayRec.sources or {}

    local hoursElapsed = math.max(1 / 60, (os.clock() - sessionStartClock) / 3600)
    local ratePerHour = math.floor(sessionIncome / hoursElapsed)

    local sourceBreakdown = {}
    local breakdownTotal = 0
    for _, s in ipairs(INCOME_SOURCES_LIST) do
        if not s.isAZ then
            local st = todaySources[s.key]
            local val = st and (st.sum or 0) or (sessionBySource[s.key] or 0)
            local cnt = st and (st.count or 0) or 0
            if val > 0 then
                table.insert(sourceBreakdown, { name = s.name, val = val, count = cnt, color = s.color })
                breakdownTotal = breakdownTotal + val
            end
        end
    end
    table.sort(sourceBreakdown, function(a, b) return a.val > b.val end)

    local availW = imgui.GetContentRegionAvail().x
    local kpiW = (availW - 24) / 4
    local kpis = {
        { title = "За сегодня",     val = "+" .. formatMoneyStr(todayMoney),                      icon = "WALLET",       color = {colAccent[0], colAccent[1], colAccent[2]} },
        { title = "За сессию",      val = "+" .. formatMoneyStr(sessionIncome) .. " | " .. formatNumber(sessionAZ) .. " AZ", icon = "COINS", color = {0.95, 0.72, 0.15} },
        { title = "Цели (готово)",  val = string.format("%d / %d (%.0f%%)", totalDone, totalGoals, totalPct), icon = "CHECK", color = {0.20, 0.82, 0.45} },
        { title = "Темп фарма",     val = "~" .. formatMoneyStr(ratePerHour) .. "/ч",             icon = "BOLT",         color = {0.30, 0.72, 0.98} }
    }

    for i, k in ipairs(kpis) do
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("Kpi_" .. i, imgui.ImVec2(kpiW, 64), true)
        imgui.PopStyleColor()
        local sp = imgui.GetCursorScreenPos()
        local dl = imgui.GetWindowDrawList()
        drawIconBadge(dl, imgui.ImVec2(sp.x + 22, sp.y + 32), 14, getFaIcon(k.icon), k.color[1], k.color[2], k.color[3])
        imgui.SetCursorPos(imgui.ImVec2(44, 12))
        imgui.TextDisabled("%s", u8(k.title))
        imgui.SetCursorPos(imgui.ImVec2(44, 32))
        if fontBig and #k.val <= 14 then imgui.PushFont(fontBig) end
        imgui.TextColored(imgui.ImVec4(k.color[1], k.color[2], k.color[3], 1.0), "%s", u8(k.val))
        if fontBig and #k.val <= 14 then imgui.PopFont() end
        imgui.EndChild()
        if i < #kpis then imgui.SameLine(0, 8) end
    end

    imgui.Dummy(imgui.ImVec2(0, 4))

    local halfW = (availW - 8) / 2
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("ChartsRingsCard", imgui.ImVec2(halfW, 175), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8"Прогресс целей по периодам")
    local rp = imgui.GetCursorScreenPos()
    drawRingChart(imgui.ImVec2(rp.x + halfW * 0.18, rp.y + 62), 38, 7, dPct * chartsAnimProgress, "День", string.format("%d/%d", dDone, dCnt))
    drawRingChart(imgui.ImVec2(rp.x + halfW * 0.50, rp.y + 62), 38, 7, wPct * chartsAnimProgress, "Неделя", string.format("%d/%d", wDone, wCnt))
    drawRingChart(imgui.ImVec2(rp.x + halfW * 0.82, rp.y + 62), 38, 7, mPct * chartsAnimProgress, "Месяц", string.format("%d/%d", mDone, mCnt))
    imgui.EndChild()

    imgui.SameLine(0, 8)

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("ChartsDonutCard", imgui.ImVec2(halfW, 175), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8"Доли заработков за сегодня")
    local dp = imgui.GetCursorScreenPos()
    local ddl = imgui.GetWindowDrawList()
    local dCenter = imgui.ImVec2(dp.x + 62, dp.y + 66)
    local dRadius = 42

    if breakdownTotal <= 0 then
        ddl:AddCircle(dCenter, dRadius, 0x1AFFFFFF, 36, 12)
        imgui.SetCursorPos(imgui.ImVec2(124, 72))
        imgui.TextDisabled(u8"За сегодня доходов пока нет")
    else
        local curAng = -math.pi / 2
        local fullSweep = 2 * math.pi * chartsAnimProgress
        for _, sb in ipairs(sourceBreakdown) do
            local segSweep = (sb.val / breakdownTotal) * fullSweep
            if segSweep > 0.02 then
                local segCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(sb.color[1], sb.color[2], sb.color[3], 0.95))
                ddl:PathArcTo(dCenter, dRadius, curAng, curAng + segSweep, 28)
                ddl:PathStroke(segCol, 0, 11)
            end
            curAng = curAng + segSweep
        end
        local midTxt = #sourceBreakdown .. u8" ист."
        local mts = imgui.CalcTextSize(midTxt)
        ddl:AddText(imgui.ImVec2(dCenter.x - mts.x / 2, dCenter.y - mts.y / 2), 0xFFDDDDDD, midTxt)

        local lx = 122
        local ly = 36
        for idx = 1, math.min(5, #sourceBreakdown) do
            local sb = sourceBreakdown[idx]
            local share = (sb.val / breakdownTotal) * 100
            local dotC = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(sb.color[1], sb.color[2], sb.color[3], 1.0))
            ddl:AddCircleFilled(imgui.ImVec2(dp.x + lx - 10, dp.y + (ly - 30) + 7), 4.0, dotC, 12)
            imgui.SetCursorPos(imgui.ImVec2(lx, ly))
            imgui.Text("%s", u8(string.format("%s (%.0f%%)", sb.name, share)))
            imgui.SameLine(halfW - 105)
            imgui.TextColored(imgui.ImVec4(sb.color[1], sb.color[2], sb.color[3], 1.0), "%s", formatMoneyStr(sb.val))
            ly = ly + 22
        end
    end
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 4))

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("ChartsBars", imgui.ImVec2(halfW, 0), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8"Прогресс целей (" .. totalGoals .. ")")
    imgui.Separator()

    local dl = imgui.GetWindowDrawList()
    local barAvailW = halfW - 28
    if totalGoals == 0 then
        imgui.SetCursorPos(imgui.ImVec2(14, 48))
        imgui.TextDisabled(u8"Цели ещё не созданы")
    else
        for _, g in ipairs(cfg.goals) do
            local pct = g.target > 0 and math.min(100, (g.current / g.target) * 100) or 0
            local unit = g.type == "auto" and "$" or (g.type == "az" and " AZ" or "")
            local pTag = g.period == "day" and "Д" or (g.period == "week" and "Н" or "М")
            local c1 = pct >= 100 and 0xFF10B981 or getAccentU32(0.95)
            local c2 = pct >= 100 and 0xFF34D399 or 0xFF38BDF8

            imgui.SetCursorPosX(14)
            imgui.Text("%s", u8(string.format("[%s] %s", pTag, g.title)))
            local pctStr = string.format("%.0f%%", pct)
            imgui.SameLine(halfW - 16 - imgui.CalcTextSize(pctStr).x)
            imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", pctStr)

            imgui.SetCursorPosX(14)
            local sp = imgui.GetCursorScreenPos()
            drawGradientBar(dl, sp, barAvailW, 8, pct * chartsAnimProgress, c1, c2)
            imgui.Dummy(imgui.ImVec2(barAvailW, 12))
        end
    end
    imgui.EndChild()

    imgui.SameLine(0, 8)

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("ChartsEvents", imgui.ImVec2(halfW, 0), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8"Лента последних заработков")
    imgui.Separator()
    if #sessionEvents == 0 then
        imgui.SetCursorPos(imgui.ImVec2(14, 48))
        imgui.TextDisabled(u8"Событий за сессию пока нет")
    else
        local edl = imgui.GetWindowDrawList()
        local evW = halfW - 28
        for eIdx = 1, math.min(7, #sessionEvents) do
            local ev = sessionEvents[eIdx]
            imgui.SetCursorPosX(14)
            local ep = imgui.GetCursorScreenPos()
            edl:AddCircleFilled(imgui.ImVec2(ep.x + 5, ep.y + 8), 3.5, ev.isAZ and 0xFFFBBF24 or getAccentU32(1.0), 12)
            edl:AddText(imgui.ImVec2(ep.x + 15, ep.y + 1), 0xFF888888, ev.time)
            edl:AddText(imgui.ImVec2(ep.x + 76, ep.y + 1), 0xFFEEEEEE, u8(ev.source))
            local sTxt = "+" .. formatNumber(ev.amount) .. (ev.isAZ and " AZ" or "$")
            edl:AddText(imgui.ImVec2(ep.x + evW - imgui.CalcTextSize(sTxt).x, ep.y + 1), ev.isAZ and 0xFFFBBF24 or getAccentU32(1.0), sTxt)
            imgui.Dummy(imgui.ImVec2(evW, 20))
        end
    end
    imgui.EndChild()
end

local function isStatsFilterEmpty()
    for _, v in pairs(statsFilterSources) do
        if v then return false end
    end
    return true
end

local function isStatsKeyIncluded(sk)
    if isStatsFilterEmpty() then return true end
    return statsFilterSources[sk] == true
end

local function isOnlyAZFilter()
    local cnt, hasAz = 0, false
    for k, v in pairs(statsFilterSources) do
        if v then
            cnt = cnt + 1
            if k == "az_coins" then hasAz = true end
        end
    end
    return cnt == 1 and hasAz
end

local function collectStatsForPeriod(mode)
    local money, az, ops = 0, 0, 0
    local sources = {}
    local daysList = {}
    local opsBySource = {}
    local byDay = (cfg.stats and cfg.stats.byDay) or {}
    local useAll = isStatsFilterEmpty()

    if mode == 4 then
        local allSrc = (cfg.stats and cfg.stats.allSources) or {}
        for k, v in pairs(allSrc) do
            if useAll or statsFilterSources[k] then
                local s = v.sum or 0
                local c = v.count or 0
                sources[k] = { sum = s, count = c }
                if k == "az_coins" then az = az + s else money = money + s end
                ops = ops + c
            end
        end
    end

    local curDay = os.date("%Y-%m-%d")
    local curWeek = os.date("%Y-%W")
    local curMonth = os.date("%Y-%m")
    local bestMoney, bestAZ, bestDate, bestAzDate = 0, 0, "-", "-"

    for dKey, dVal in pairs(byDay) do
        local dMoney, dAZ, dOps = 0, 0, 0
        if dVal.sources then
            for sk, sv in pairs(dVal.sources) do
                if useAll or statsFilterSources[sk] then
                    local s = sv.sum or 0
                    local c = sv.count or 0
                    if sk == "az_coins" then dAZ = dAZ + s else dMoney = dMoney + s end
                    dOps = dOps + c
                end
            end
        elseif useAll then
            dMoney = dVal.money or 0
            dAZ = dVal.az or 0
            dOps = dVal.ops or 0
        end

        local y0, m0, d0 = dKey:match("^(%d+)-(%d+)-(%d+)$")
        local fmtDate = y0 and (d0 .. "." .. m0 .. "." .. y0) or dKey
        if dMoney > bestMoney then
            bestMoney = dMoney
            bestDate = fmtDate
        end
        if dAZ > bestAZ then
            bestAZ = dAZ
            bestAzDate = fmtDate
        end

        local match = false
        if mode == 4 then
            match = (dMoney > 0 or dAZ > 0 or dOps > 0)
        elseif mode == 1 then
            match = (dKey == curDay)
        elseif mode == 2 then
            if y0 then
                local ts = os.time({ year = tonumber(y0), month = tonumber(m0), day = tonumber(d0) })
                match = (os.date("%Y-%W", ts) == curWeek)
            end
        elseif mode == 3 then
            match = (dKey:sub(1, 7) == curMonth)
        end

        if match then
            if mode ~= 4 then
                money = money + dMoney
                az = az + dAZ
                ops = ops + dOps
                if dVal.sources then
                    for sk, sv in pairs(dVal.sources) do
                        if useAll or statsFilterSources[sk] then
                            sources[sk] = sources[sk] or { sum = 0, count = 0 }
                            sources[sk].sum = sources[sk].sum + (sv.sum or 0)
                            sources[sk].count = sources[sk].count + (sv.count or 0)
                        end
                    end
                end
            end
            local filteredLog = {}
            if dVal.log then
                for _, entry in ipairs(dVal.log) do
                    if useAll or statsFilterSources[entry.key] then
                        table.insert(filteredLog, entry)
                    end
                    opsBySource[entry.key] = opsBySource[entry.key] or {}
                    table.insert(opsBySource[entry.key], { date = fmtDate, time = entry.time, source = entry.source, amount = entry.amount, isAZ = entry.isAZ })
                end
            end
            if dMoney > 0 or dAZ > 0 or dOps > 0 then
                table.insert(daysList, { key = dKey, dateLabel = fmtDate, money = dMoney, az = dAZ, ops = dOps, log = filteredLog })
            end
        end
    end
    table.sort(daysList, function(a, b) return a.key > b.key end)
    return money, az, ops, sources, bestMoney, bestDate, bestAZ, bestAzDate, daysList, opsBySource
end

local function renderStatisticsTab()
    local periodLabels = { "За день", "За неделю", "За месяц", "За всё время" }
    local availW = imgui.GetContentRegionAvail().x
    local tabW = 125

    for i, lbl in ipairs(periodLabels) do
        local isAct = (i == statsPeriodTab)
        if isAct then
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.25))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
        else
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.11, 0.11, 0.12, 1.0))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.70, 0.72, 0.74, 1.0))
        end
        if imgui.Button(u8(lbl) .. "##stper_" .. i, imgui.ImVec2(tabW, 28)) then
            if statsPeriodTab ~= i then
                statsPeriodTab = i
                statsAnimProgress = 0.0
            end
        end
        imgui.PopStyleColor(2)
        if i < #periodLabels then imgui.SameLine(0, 6) end
    end

    local hoursElapsed = math.max(1 / 60, (os.clock() - sessionStartClock) / 3600)
    local ratePerHour = math.floor(sessionIncome / hoursElapsed)
    imgui.SameLine(availW - 185)
    imgui.SetCursorPosY(imgui.GetCursorPosY() + 5)
    imgui.TextColored(imgui.ImVec4(0.45, 0.78, 0.98, 1.0), "%s", u8("Темп: ~" .. formatMoneyStr(ratePerHour) .. "/ч"))

    imgui.Dummy(imgui.ImVec2(0, 2))

    local useAll = isStatsFilterEmpty()
    local onlyAZ = isOnlyAZFilter()
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.09, 0.095, 0.10, 1.0))
    imgui.BeginChild("StatsFilterChips", imgui.ImVec2(0, 56), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(10, 6))
    if useAll then
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.28))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
    else
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.14, 0.14, 0.16, 1.0))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.70, 0.72, 0.74, 1.0))
    end
    if imgui.SmallButton(u8"Все (Глобально)##stf_all") then
        statsFilterSources = {}
        statsAnimProgress = 0.0
    end
    imgui.PopStyleColor(2)

    local rowX = 128
    for idx, s in ipairs(INCOME_SOURCES_LIST) do
        local isSel = statsFilterSources[s.key] == true
        local shortName = s.name:match("^[^%(]+"):gsub("%s+$", "")
        local bwEst = imgui.CalcTextSize(u8(shortName)).x + 16
        if rowX + bwEst > availW - 16 then
            rowX = 10
            imgui.SetCursorPos(imgui.ImVec2(rowX, 30))
        else
            imgui.SameLine(0, 5)
        end
        rowX = rowX + bwEst + 5

        if isSel then
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(s.color[1], s.color[2], s.color[3], 0.28))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(s.color[1], s.color[2], s.color[3], 1.0))
        else
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.13, 0.13, 0.15, 1.0))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.62, 0.64, 0.66, 1.0))
        end
        if imgui.SmallButton(u8(shortName) .. "##stf_" .. s.key) then
            statsFilterSources[s.key] = not isSel
            if not statsFilterSources[s.key] then statsFilterSources[s.key] = nil end
            statsAnimProgress = 0.0
        end
        imgui.PopStyleColor(2)
    end
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 4))

    local pMoney, pAZ, pOps, pSources, bestMoney, bestDate, bestAZ, bestAzDate, daysList, opsBySource = collectStatsForPeriod(statsPeriodTab)
    local avgVal = onlyAZ and (pOps > 0 and math.floor(pAZ / pOps) or 0) or (pOps > 0 and pMoney > 0 and math.floor(pMoney / pOps) or 0)

    local earnedText = onlyAZ and ("+" .. formatNumber(pAZ) .. " AZ")
        or (pAZ > 0 and not useAll and ("+" .. formatMoneyStr(pMoney) .. " | +" .. formatNumber(pAZ) .. " AZ") or ("+" .. formatMoneyStr(pMoney)))
    local kpi2Title = useAll and "AZ-Coins" or "Средний чек"
    local kpi2Val = useAll and ("+" .. formatNumber(pAZ) .. " AZ") or (onlyAZ and (formatNumber(avgVal) .. " AZ") or formatMoneyStr(avgVal))
    local recVal = onlyAZ and (bestAZ > 0 and (formatNumber(bestAZ) .. " AZ") or "Нет") or (bestMoney > 0 and formatMoneyStr(bestMoney) or "Нет")
    local recDate = onlyAZ and bestAzDate or bestDate

    local kpiW = (availW - 24) / 4
    local stKpis = {
        { title = "Заработано", val = earnedText,                  icon = "WALLET", color = onlyAZ and {0.95, 0.72, 0.15} or {colAccent[0], colAccent[1], colAccent[2]} },
        { title = kpi2Title,    val = kpi2Val,                     icon = "COINS",  color = {0.95, 0.72, 0.15} },
        { title = "Операций",   val = "x" .. formatNumber(pOps),   icon = "BOLT",   color = {0.30, 0.72, 0.98} },
        { title = "Рекорд дня", val = recVal,                      icon = "CROWN",  color = {0.95, 0.42, 0.55} }
    }

    for i, k in ipairs(stKpis) do
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("StKpi_" .. i, imgui.ImVec2(kpiW, 60), true)
        imgui.PopStyleColor()
        local sp = imgui.GetCursorScreenPos()
        local dl = imgui.GetWindowDrawList()
        drawIconBadge(dl, imgui.ImVec2(sp.x + 22, sp.y + 30), 14, getFaIcon(k.icon), k.color[1], k.color[2], k.color[3])
        imgui.SetCursorPos(imgui.ImVec2(44, 10))
        imgui.TextDisabled("%s", u8(k.title))
        imgui.SetCursorPos(imgui.ImVec2(44, 30))
        if fontBig and #k.val <= 14 then imgui.PushFont(fontBig) end
        imgui.TextColored(imgui.ImVec4(k.color[1], k.color[2], k.color[3], 1.0), "%s", u8(k.val))
        if fontBig and #k.val <= 14 then imgui.PopFont() end
        imgui.EndChild()
        if i < #stKpis then imgui.SameLine(0, 8) end
    end

    imgui.Dummy(imgui.ImVec2(0, 4))

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("Stats7DaysCard", imgui.ImVec2(0, 145), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 8))
    imgui.Text(u8(useAll and "Динамика доходов за 7 дней (Глобально)" or (onlyAZ and "Динамика AZ-Coins за 7 дней" or "Динамика за 7 дней (по фильтру)")))
    if recDate ~= "-" then
        imgui.SameLine(availW - 210)
        imgui.TextDisabled("%s", u8("Лучший день: " .. recDate))
    end

    local dl7 = imgui.GetWindowDrawList()
    local chartPos = imgui.GetCursorScreenPos()
    local dayNamesRu = { [0] = "Вс", [1] = "Пн", [2] = "Вт", [3] = "Ср", [4] = "Чт", [5] = "Пт", [6] = "Сб" }
    local days7 = {}
    local max7 = 1
    local nowTs = os.time()
    for d = 6, 0, -1 do
        local ts = nowTs - d * 86400
        local dKey = os.date("%Y-%m-%d", ts)
        local wday = tonumber(os.date("%w", ts))
        local rec = cfg.stats and cfg.stats.byDay and cfg.stats.byDay[dKey]
        local val, azVal = 0, 0
        if rec then
            if useAll then
                val = rec.money or 0
                azVal = rec.az or 0
            elseif rec.sources then
                for sk, sv in pairs(rec.sources) do
                    if statsFilterSources[sk] then
                        if sk == "az_coins" then azVal = azVal + (sv.sum or 0) else val = val + (sv.sum or 0) end
                    end
                end
            end
        end
        local metric = onlyAZ and azVal or val
        if metric > max7 then max7 = metric end
        table.insert(days7, { key = dKey, label = dayNamesRu[wday] or "", val = val, az = azVal, metric = metric, isToday = (d == 0), shortDate = os.date("%d.%m", ts) })
    end

    local colAreaW = availW - 40
    local barSlotW = colAreaW / 7
    local barW = math.min(54, barSlotW - 18)
    local baseLineY = chartPos.y + 84
    local maxBarH = 68

    for idx, dItem in ipairs(days7) do
        local bx = chartPos.x + 20 + (idx - 1) * barSlotW + (barSlotW - barW) / 2
        local hRatio = (dItem.metric / max7) * statsAnimProgress
        local bh = dItem.metric > 0 and math.max(6, maxBarH * hRatio) or 4
        local by = baseLineY - bh

        local c1 = onlyAZ and (dItem.isToday and 0xFFF59E0B or 0xFFB45309) or (dItem.isToday and getAccentU32(1.0) or 0xFF2B6CB0)
        local c2 = onlyAZ and (dItem.isToday and 0xFFFDE047 or 0xFFD97706) or (dItem.isToday and 0xFF38BDF8 or 0xFF1E4E8C)
        if dItem.metric == 0 then c1 = 0x1AFFFFFF; c2 = 0x1AFFFFFF end

        dl7:AddRectFilledMultiColor(imgui.ImVec2(bx, by), imgui.ImVec2(bx + barW, baseLineY), c2, c2, c1, c1)
        if dItem.isToday then
            dl7:AddRect(imgui.ImVec2(bx, by), imgui.ImVec2(bx + barW, baseLineY), onlyAZ and 0xFFFBBF24 or getAccentU32(0.85), 4.0, 0, 1.2)
        end

        local lbl = u8(dItem.label .. " " .. dItem.shortDate)
        local lw = imgui.CalcTextSize(lbl).x
        dl7:AddText(imgui.ImVec2(bx + (barW - lw) / 2, baseLineY + 6), dItem.isToday and (onlyAZ and 0xFFFBBF24 or getAccentU32(1.0)) or 0xFF999999, lbl)

        imgui.SetCursorScreenPos(imgui.ImVec2(bx, baseLineY - maxBarH))
        imgui.InvisibleButton("##d7_" .. idx, imgui.ImVec2(barW, maxBarH + 22))
        if imgui.IsItemHovered() then
            imgui.BeginTooltip()
            imgui.Dummy(imgui.ImVec2(0, 4))
            imgui.Indent(10)
            imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", u8(dItem.shortDate .. " (" .. dItem.label .. ")   "))
            if not onlyAZ then
                imgui.Text("%s", u8("Вирты: +" .. formatMoneyStr(dItem.val) .. "   "))
            end
            if dItem.az > 0 or onlyAZ then
                imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", u8("AZ: +" .. formatNumber(dItem.az) .. " AZ   "))
            end
            imgui.Unindent(10)
            imgui.Dummy(imgui.ImVec2(0, 4))
            imgui.EndTooltip()
        end
    end
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 4))

    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
    imgui.BeginChild("StatsSourcesBreakdown", imgui.ImVec2(0, 0), true)
    imgui.PopStyleColor()
    imgui.SetCursorPos(imgui.ImVec2(14, 10))
    imgui.Text(u8(useAll and ("Заработок по источникам — нажмите для раскрытия (" .. periodLabels[statsPeriodTab] .. ")") or ("Детализация по дням — нажмите на день (" .. periodLabels[statsPeriodTab] .. ")")))
    imgui.Separator()

    local sdl = imgui.GetWindowDrawList()
    local rowW = availW - 36

    if useAll then
        local ranked = {}
        for _, s in ipairs(INCOME_SOURCES_LIST) do
            local st = pSources[s.key]
            local val = st and (st.sum or 0) or 0
            local cnt = st and (st.count or 0) or 0
            table.insert(ranked, { info = s, sum = val, count = cnt })
        end
        table.sort(ranked, function(a, b) return a.sum > b.sum end)

        for idx, item in ipairs(ranked) do
            local s = item.info
            if item.sum > 0 or item.count > 0 then
                local isExp = expandedStatsSources[s.key] == true
                local share = (not s.isAZ and pMoney > 0) and ((item.sum / pMoney) * 100) or (s.isAZ and pAZ > 0 and 100 or 0)
                local animShare = share * statsAnimProgress
                imgui.SetCursorPosX(14)
                local rp = imgui.GetCursorScreenPos()
                sdl:AddRectFilled(rp, imgui.ImVec2(rp.x + rowW, rp.y + 42), (idx % 2 == 1) and 0x0CFFFFFF or 0x05FFFFFF, 6.0)
                drawIconBadge(sdl, imgui.ImVec2(rp.x + 22, rp.y + 21), 13, getFaIcon(s.icon), s.color[1], s.color[2], s.color[3])

                sdl:AddText(imgui.ImVec2(rp.x + 44, rp.y + 5), 0xFFF0F0F0, u8((isExp and "v  " or ">  ") .. s.name))
                sdl:AddText(imgui.ImVec2(rp.x + 44, rp.y + 22), 0xFF88888E, u8("Операций: x" .. item.count))

                local valStr = s.isAZ and ("+" .. formatNumber(item.sum) .. " AZ") or ("+" .. formatMoneyStr(item.sum) .. string.format(" (%.1f%%)", share))
                local vw = imgui.CalcTextSize(valStr).x
                local vCol = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(s.color[1], s.color[2], s.color[3], 1.0))
                sdl:AddText(imgui.ImVec2(rp.x + rowW - vw - 12, rp.y + 5), vCol, valStr)

                local barX, barY, barLen = rp.x + 220, rp.y + 26, rowW - 232
                sdl:AddRectFilled(imgui.ImVec2(barX, barY), imgui.ImVec2(barX + barLen, barY + 6), 0x18FFFFFF, 3.0)
                if animShare > 0 then
                    sdl:AddRectFilled(imgui.ImVec2(barX, barY), imgui.ImVec2(barX + barLen * (math.min(100, animShare) / 100), barY + 6), vCol, 3.0)
                end
                if imgui.InvisibleButton("##stsrc_exp_" .. s.key, imgui.ImVec2(rowW, 44)) then
                    expandedStatsSources[s.key] = not isExp
                end

                if isExp then
                    local opList = opsBySource[s.key] or {}
                    if #opList == 0 then
                        imgui.SetCursorPosX(56)
                        imgui.TextDisabled(u8"Подробный лог операций доступен для новых начислений")
                    else
                        for oi = 1, math.min(8, #opList) do
                            local op = opList[oi]
                            imgui.SetCursorPosX(56)
                            local opPos = imgui.GetCursorScreenPos()
                            local opW = rowW - 44
                            sdl:AddRectFilled(opPos, imgui.ImVec2(opPos.x + opW, opPos.y + 22), 0x0AFFFFFF, 4.0)
                            sdl:AddRectFilled(imgui.ImVec2(opPos.x + 4, opPos.y + 3), imgui.ImVec2(opPos.x + 112, opPos.y + 19), 0x16FFFFFF, 4.0)
                            sdl:AddText(imgui.ImVec2(opPos.x + 9, opPos.y + 4), 0xFFAAAAAA, op.date .. " " .. op.time)
                            sdl:AddText(imgui.ImVec2(opPos.x + 120, opPos.y + 4), 0xFFEEEEEE, u8(op.source))
                            local sTxt = "+" .. formatNumber(op.amount) .. (op.isAZ and " AZ" or "$")
                            sdl:AddText(imgui.ImVec2(opPos.x + opW - imgui.CalcTextSize(sTxt).x - 8, opPos.y + 4), vCol, sTxt)
                            imgui.Dummy(imgui.ImVec2(opW, 24))
                        end
                    end
                end
            end
        end
    else
        for idx, dRow in ipairs(daysList) do
            local isExp = expandedStatsDays[dRow.key] == true
            imgui.SetCursorPosX(14)
            local rp = imgui.GetCursorScreenPos()
            sdl:AddRectFilled(rp, imgui.ImVec2(rp.x + rowW, rp.y + 34), (idx % 2 == 1) and 0x0CFFFFFF or 0x05FFFFFF, 6.0)
            sdl:AddText(imgui.ImVec2(rp.x + 12, rp.y + 9), 0xFFF0F0F0, (isExp and "v  " or ">  ") .. dRow.dateLabel)
            sdl:AddText(imgui.ImVec2(rp.x + 135, rp.y + 9), 0xFF88888E, u8("Операций: x" .. dRow.ops))
            local sumStr = (dRow.money > 0 and ("+" .. formatMoneyStr(dRow.money)) or "") .. (dRow.az > 0 and ((dRow.money > 0 and " | " or "") .. "+" .. formatNumber(dRow.az) .. " AZ") or "")
            local sw = imgui.CalcTextSize(sumStr).x
            sdl:AddText(imgui.ImVec2(rp.x + rowW - sw - 12, rp.y + 9), onlyAZ and 0xFFFBBF24 or getAccentU32(1.0), sumStr)
            if imgui.InvisibleButton("##stday_exp_" .. dRow.key, imgui.ImVec2(rowW, 36)) then
                expandedStatsDays[dRow.key] = not isExp
            end

            if isExp then
                if #dRow.log == 0 then
                    imgui.SetCursorPosX(32)
                    imgui.TextDisabled(u8"Подробный лог операций доступен для новых начислений")
                else
                    for li = 1, math.min(12, #dRow.log) do
                        local op = dRow.log[li]
                        imgui.SetCursorPosX(32)
                        local opPos = imgui.GetCursorScreenPos()
                        local opW = rowW - 22
                        sdl:AddRectFilled(opPos, imgui.ImVec2(opPos.x + opW, opPos.y + 22), 0x0AFFFFFF, 4.0)
                        sdl:AddRectFilled(imgui.ImVec2(opPos.x + 4, opPos.y + 3), imgui.ImVec2(opPos.x + 70, opPos.y + 19), 0x16FFFFFF, 4.0)
                        sdl:AddText(imgui.ImVec2(opPos.x + 10, opPos.y + 4), 0xFFAAAAAA, op.time)
                        sdl:AddText(imgui.ImVec2(opPos.x + 78, opPos.y + 4), 0xFFEEEEEE, u8(op.source))
                        local sTxt = "+" .. formatNumber(op.amount) .. (op.isAZ and " AZ" or "$")
                        local cTxt = op.isAZ and 0xFFFBBF24 or getAccentU32(1.0)
                        sdl:AddText(imgui.ImVec2(opPos.x + opW - imgui.CalcTextSize(sTxt).x - 8, opPos.y + 4), cTxt, sTxt)
                        imgui.Dummy(imgui.ImVec2(opW, 24))
                    end
                end
            end
        end
    end

    if pOps == 0 then
        imgui.SetCursorPos(imgui.ImVec2(14, 52))
        imgui.TextDisabled(u8"За выбранный период по этому фильтру заработков пока нет")
    end
    imgui.EndChild()
end

local function renderAboutTab()
    local availW = imgui.GetContentRegionAvail().x
    local ar, ag, ab = getEffectiveAccent()

    imgui.BeginChild("AboutScroll", imgui.ImVec2(0, 0), false)

    -- 1. Hero-карточка с мягкими концентрическими кольцами
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.085, 0.105, 0.095, 1.0))
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(ar, ag, ab, 0.40))
    imgui.BeginChild("AboutHero", imgui.ImVec2(0, 108), true)
    imgui.PopStyleColor(2)
    local hdl = imgui.GetWindowDrawList()
    local hp = imgui.GetWindowPos()
    local hc = imgui.ImVec2(hp.x + 52, hp.y + 54)
    hdl:AddCircle(hc, 44, getAccentU32(0.08), 40, 1.0)
    hdl:AddCircle(hc, 34, getAccentU32(0.14), 36, 1.0)
    drawIconBadge(hdl, hc, 22, getFaIcon("BULLSEYE"), ar, ag, ab)

    imgui.SetCursorPos(imgui.ImVec2(106, 18))
    if fontBig then imgui.PushFont(fontBig) end
    imgui.Text("ArzGoalTracker")
    if fontBig then imgui.PopFont() end

    imgui.SetCursorPos(imgui.ImVec2(106, 44))
    imgui.TextDisabled(u8"Умный трекер целей, финансов и аналитики • Arizona RP")

    local p1W = drawPill(hdl, imgui.ImVec2(hp.x + 106, hp.y + 68), "v" .. SCRIPT_VERSION, getAccentU32(0.16), getAccentU32(0.65), getAccentU32(1.0))
    local hkStr = (cfg.ui and cfg.ui.hotkeyEnabled == false) and u8"Выкл" or ((cfg.ui.hotkeyAlt ~= false and "Alt+" or "") .. getKeyNameSafe(cfg.ui.hotkeyKey or 0x47))
    drawPill(hdl, imgui.ImVec2(hp.x + 106 + p1W + 8, hp.y + 68), u8("Команда: /tck  |  Бинд: ") .. hkStr, 0x14FFFFFF, 0x26FFFFFF, 0xFFCCCCCC)
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 6))

    -- 2. Компактная карточка разработчика с пилюлей сервера
    imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.098, 0.106, 1.0))
    imgui.BeginChild("AboutDev", imgui.ImVec2(0, 68), true)
    imgui.PopStyleColor()
    local ddl = imgui.GetWindowDrawList()
    local dp = imgui.GetWindowPos()
    drawIconBadge(ddl, imgui.ImVec2(dp.x + 32, dp.y + 34), 17, getFaIcon("USER"), ar, ag, ab)

    imgui.SetCursorPos(imgui.ImVec2(60, 14))
    imgui.Text("Alexsander_Bogatov")

    local srvTex = serverIconsCache["Show-Low"]
    if srvTex == nil then
        local baseDir = getWorkingDirectory() .. "\\ResHelper\\files\\server_icons\\"
        local candidates = { baseDir .. "Show-Low.png", baseDir .. "Show Low.png" }
        srvTex = false
        for _, cp in ipairs(candidates) do
            if doesFileExist(cp) then
                local okT, tex = pcall(imgui.CreateTextureFromFile, cp)
                if okT and tex then srvTex = tex; break end
            end
        end
        serverIconsCache["Show-Low"] = srvTex
    end
    local sx, sy = dp.x + 205, dp.y + 11
    ddl:AddRectFilled(imgui.ImVec2(sx, sy), imgui.ImVec2(sx + 92, sy + 22), 0x18FFFFFF, 8.0)
    ddl:AddRect(imgui.ImVec2(sx, sy), imgui.ImVec2(sx + 92, sy + 22), 0x28FFFFFF, 8.0)
    if srvTex then
        ddl:AddImage(srvTex, imgui.ImVec2(sx + 6, sy + 3), imgui.ImVec2(sx + 22, sy + 19))
        ddl:AddText(imgui.ImVec2(sx + 27, sy + 4), 0xFFEEEEEE, "Show-Low")
    else
        ddl:AddText(imgui.ImVec2(sx + 10, sy + 4), 0xFFEEEEEE, "Show-Low")
    end

    imgui.SetCursorPos(imgui.ImVec2(60, 37))
    imgui.TextDisabled(u8"Разработчик скрипта")

    imgui.SetCursorPos(imgui.ImVec2(availW - 352, 20))
    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.14, 0.52, 0.85, 0.28))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.14, 0.52, 0.85, 0.50))
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.35, 0.78, 1.0, 1.0))
    if imgui.Button(getFaIcon("PAPER_PLANE") .. u8"  Telegram", imgui.ImVec2(104, 28)) then
        setClipboardText("https://t.me/alexsandrov2007")
        pcall(os.execute, 'start "" "https://t.me/alexsandrov2007"')
        sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} Telegram разработчика: {38BDF8}https://t.me/alexsandrov2007 {FFFFFF}(скопировано)", -1)
    end
    imgui.PopStyleColor(3)
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.Dummy(imgui.ImVec2(0, 3))
        imgui.Indent(8)
        imgui.TextColored(imgui.ImVec4(0.35, 0.78, 1.0, 1.0), "https://t.me/alexsandrov2007   ")
        imgui.Unindent(8)
        imgui.Dummy(imgui.ImVec2(0, 3))
        imgui.EndTooltip()
    end

    imgui.SameLine(0, 6)
    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.14, 0.16, 0.20, 1.0))
    if imgui.Button(getFaIcon("CODE") .. u8"  GitHub", imgui.ImVec2(96, 28)) then
        setClipboardText("https://github.com/LoyderskiYy/ArzGoalTracker")
        pcall(os.execute, 'start "" "https://github.com/LoyderskiYy/ArzGoalTracker"')
        sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} Ссылка на GitHub скопирована в буфер обмена.", -1)
    end
    imgui.PopStyleColor()

    imgui.SameLine(0, 6)
    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(ar, ag, ab, 0.22))
    if imgui.Button(getFaIcon("ROTATE") .. u8"  Обновления", imgui.ImVec2(126, 28)) then
        checkForUpdates(true)
    end
    imgui.PopStyleColor()
    imgui.SameLine(0, 8)
    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(ar, ag, ab, 0.22))
    if imgui.Button(getFaIcon("ROTATE") .. u8"  Обновления", imgui.ImVec2(138, 28)) then
        checkForUpdates(true)
    end
    imgui.PopStyleColor()
    imgui.EndChild()

    imgui.Dummy(imgui.ImVec2(0, 8))

    -- 3. Заголовок с вертикальной акцентной полоской
    local sp = imgui.GetCursorScreenPos()
    local sl = imgui.GetWindowDrawList()
    sl:AddRectFilled(imgui.ImVec2(sp.x, sp.y + 2), imgui.ImVec2(sp.x + 3, sp.y + 16), getAccentU32(1.0), 1.5)
    imgui.SetCursorPosX(imgui.GetCursorPosX() + 10)
    imgui.Text(u8"Возможности скрипта")
    imgui.Dummy(imgui.ImVec2(0, 4))

    -- 4. Сетка 4x2 (8 компактных кликабельных плиток)
    local tiles = {
        { icon = "BULLSEYE",         col = {ar, ag, ab},       title = "Цели",          sub = "День / Неделя / Месяц", tab = 1 },
        { icon = "COINS",            col = {0.95, 0.72, 0.15}, title = "AZ-Coins",      sub = "Учёт донат-валюты",     tab = 4 },
        { icon = "BUILDING_COLUMNS", col = {0.58, 0.40, 0.95}, title = "Личные счета",  sub = "Копилка счетов 1-6",    tab = 1 },
        { icon = "WALLET",           col = {0.20, 0.80, 0.35}, title = "12 парсеров",   sub = "Работы, лавка, скуп",   tab = 4 },
        { icon = "DICE",             col = {0.95, 0.35, 0.65}, title = "Рулетки",       sub = "Дроп талонов AZ",       tab = 4 },
        { icon = "CHART_PIE",        col = {0.30, 0.72, 0.98}, title = "Графики",       sub = "Donut и прогресс",      tab = 5 },
        { icon = "CHART_BAR",        col = {0.25, 0.85, 0.70}, title = "Статистика",    sub = "Фильтры и логи",        tab = 6 },
        { icon = "PAPER_PLANE",      col = {0.95, 0.55, 0.18}, title = "TG и Оверлей",  sub = "Алерты и таймер PD",    tab = 7 }
    }

    local tileW = (availW - 24) / 4
    for idx, t in ipairs(tiles) do
        local tp = imgui.GetCursorScreenPos()
        local isHov = imgui.IsMouseHoveringRect(tp, imgui.ImVec2(tp.x + tileW, tp.y + 62), false)
        imgui.PushStyleColor(imgui.Col.ChildBg, isHov and imgui.ImVec4(0.12, 0.125, 0.138, 1.0) or imgui.ImVec4(0.095, 0.098, 0.106, 1.0))
        imgui.PushStyleColor(imgui.Col.Border, isHov and imgui.ImVec4(t.col[1], t.col[2], t.col[3], 0.60) or imgui.ImVec4(0.18, 0.19, 0.21, 1.0))
        imgui.BeginChild("AbTile_" .. idx, imgui.ImVec2(tileW, 62), true)
        imgui.PopStyleColor(2)

        local tdl = imgui.GetWindowDrawList()
        local tpos = imgui.GetWindowPos()
        drawIconBadge(tdl, imgui.ImVec2(tpos.x + 24, tpos.y + 31), 14, getFaIcon(t.icon), t.col[1], t.col[2], t.col[3])
        imgui.SetCursorPos(imgui.ImVec2(46, 13))
        imgui.Text("%s", u8(t.title))
        imgui.SetCursorPos(imgui.ImVec2(46, 33))
        imgui.TextDisabled("%s", u8(t.sub))

        imgui.SetCursorPos(imgui.ImVec2(0, 0))
        if imgui.InvisibleButton("##abtile_btn_" .. idx, imgui.ImVec2(tileW, 62)) then
            if t.tab == 5 then chartsAnimProgress = 0.0 end
            if t.tab == 6 then statsAnimProgress = 0.0 end
            currentTab = t.tab
        end
        imgui.EndChild()
        if idx % 4 ~= 0 then imgui.SameLine(0, 8) end
    end

    imgui.EndChild()
end

local function renderSettingsTab()
    local subTabs = {
        { icon = fa.DESKTOP or fa.DISPLAY or "", label = "Вид" },
        { icon = fa.PAPER_PLANE or "",          label = "Telegram" },
        { icon = fa.PAINTBRUSH or fa.SLIDERS or "", label = "Оверлей" }
    }

    for i, st in ipairs(subTabs) do
        local isAct = (i == settingsSubTab)
        if isAct then
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.22))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
        else
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.11, 0.11, 0.12, 1.0))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.70, 0.72, 0.74, 1.0))
        end
        if imgui.Button(st.icon .. u8("  " .. st.label), imgui.ImVec2(150, 30)) then
            settingsSubTab = i
        end
        imgui.PopStyleColor(2)
        if i < #subTabs then imgui.SameLine() end
    end

    imgui.Dummy(imgui.ImVec2(0, 6))
    imgui.BeginChild("SettingsBody", imgui.ImVec2(0, 0), false)

    if settingsSubTab == 1 then
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetSwatches", imgui.ImVec2(0, 140), true)
        imgui.PopStyleColor()
        local sp = imgui.GetCursorScreenPos()
        local dl = imgui.GetWindowDrawList()
        drawIconBadge(dl, imgui.ImVec2(sp.x + 28, sp.y + 30), 16, getFaIcon("STAR"), colAccent[0], colAccent[1], colAccent[2])
        imgui.SetCursorPos(imgui.ImVec2(56, 12))
        imgui.Text(u8"Атмосферные темы и акцент")
        imgui.SetCursorPos(imgui.ImVec2(56, 30))
        imgui.TextDisabled(u8"Готовые палитры оформления и цветовые кружки")

        imgui.SetCursorPos(imgui.ImVec2(56, 52))
        for ti, th in ipairs(ATMOSPHERE_THEMES) do
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(th.accent[1], th.accent[2], th.accent[3], 0.22))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(th.accent[1], th.accent[2], th.accent[3], 1.0))
            if imgui.SmallButton(u8(th.name) .. "##atm_" .. ti) then
                for k = 1, 4 do
                    colAccent[k - 1] = th.accent[k]; cfg.ui.accent[k] = th.accent[k]
                    colBg[k - 1] = th.bg[k]; cfg.ui.bg[k] = th.bg[k]
                end
                saveConfig()
            end
            imgui.PopStyleColor(2)
            if ti < #ATMOSPHERE_THEMES then imgui.SameLine(0, 6) end
        end

        imgui.SetCursorPos(imgui.ImVec2(56, 86))
        for i, sw in ipairs(COLOR_SWATCHES) do
            local p = imgui.GetCursorScreenPos()
            local cU32 = imgui.ColorConvertFloat4ToU32(imgui.ImVec4(sw.accent[1], sw.accent[2], sw.accent[3], 1.0))
            dl:AddCircleFilled(imgui.ImVec2(p.x + 13, p.y + 13), 12, cU32, 24)
            local isCur = math.abs(colAccent[0] - sw.accent[1]) < 0.02 and math.abs(colAccent[1] - sw.accent[2]) < 0.02
            if isCur then
                dl:AddCircle(imgui.ImVec2(p.x + 13, p.y + 13), 15, 0xFFFFFFFF, 24, 2.0)
            end
            if imgui.InvisibleButton("##swcol_" .. i, imgui.ImVec2(28, 28)) then
                for k = 1, 4 do
                    colAccent[k - 1] = sw.accent[k]
                    cfg.ui.accent[k] = sw.accent[k]
                end
                saveConfig()
            end
            if i < #COLOR_SWATCHES then imgui.SameLine(0, 10) end
        end
        imgui.EndChild()

        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetCustomColors", imgui.ImVec2(0, 190), true)
        imgui.PopStyleColor()
        imgui.SetCursorPos(imgui.ImVec2(14, 12))
        if imgui.ColorEdit4(u8"Свой акцентный цвет", colAccent) then
            for i = 1, 4 do cfg.ui.accent[i] = colAccent[i - 1] end
            saveConfig()
        end
        imgui.SetCursorPosX(14)
        if imgui.ColorEdit4(u8"Цвет фона", colBg) then
            for i = 1, 4 do cfg.ui.bg[i] = colBg[i - 1] end
            saveConfig()
        end
        imgui.SetCursorPosX(14)
        if imgui.SliderFloat(u8"Прозрачность", sliderAlpha, 0.4, 1.0) then
            cfg.ui.alpha = sliderAlpha[0]; saveConfig()
        end
        imgui.SetCursorPosX(14)
        if imgui.SliderFloat(u8"Скругление", sliderRounding, 2.0, 14.0) then
            cfg.ui.rounding = sliderRounding[0]; saveConfig()
        end

        imgui.SetCursorPosX(14)
        imgui.Text(u8"Стиль баров:")
        local barNames = { "Градиент", "Неон (Glow)", "Строгий" }
        for bi, bName in ipairs(barNames) do
            imgui.SameLine()
            local isSel = ((cfg.ui.barStyle or 1) == bi)
            if isSel then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.35)) end
            if imgui.SmallButton(u8(bName) .. "##bst_" .. bi) then cfg.ui.barStyle = bi; saveConfig() end
            if isSel then imgui.PopStyleColor() end
        end

        imgui.SetCursorPosX(14)
        imgui.Text(u8"Масштаб текста:")
        local scOpts = { { l = "Мелкий", v = 0.9 }, { l = "Стандарт", v = 1.0 }, { l = "Крупный", v = 1.12 } }
        for si, sc in ipairs(scOpts) do
            imgui.SameLine()
            local isSel = math.abs((cfg.ui.uiScale or 1.0) - sc.v) < 0.03
            if isSel then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.35)) end
            if imgui.SmallButton(u8(sc.l) .. "##usc_" .. si) then cfg.ui.uiScale = sc.v; saveConfig() end
            if isSel then imgui.PopStyleColor() end
        end
        imgui.EndChild()

        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetAnimAndVC", imgui.ImVec2(0, 195), true)
        imgui.PopStyleColor()

        local smMenu = imgui.new.bool(cfg.ui.smoothMenu ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 12))
        imgui.Text(u8"Плавное меню слева")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_smMenu", smMenu) then cfg.ui.smoothMenu = smMenu[0]; saveConfig() end

        local smOpen = imgui.new.bool(cfg.ui.smoothOpen ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 42))
        imgui.Text(u8"Плавное открытие и закрытие /tck")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_smOpen", smOpen) then cfg.ui.smoothOpen = smOpen[0]; saveConfig() end

        local sndSw = imgui.new.bool(cfg.ui.soundEnabled ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 72))
        imgui.Text(u8"Звуковой отклик при выполнении цели на 100%")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_snd", sndSw) then cfg.ui.soundEnabled = sndSw[0]; saveConfig() end

        imgui.SetCursorPosY(102)
        imgui.Separator()

        local vcBool = imgui.new.bool(cfg.ui.showInVC == true)
        imgui.SetCursorPos(imgui.ImVec2(14, 114))
        imgui.Text(u8"Калькулятор курса: показывать суммы в VC$")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_vc", vcBool) then cfg.ui.showInVC = vcBool[0]; saveConfig() end

        imgui.SetCursorPos(imgui.ImVec2(14, 148))
        imgui.PushItemWidth(160)
        if imgui.InputText(u8"Курс (SA$ за 1 VC$)", bufVcRate, 16) then
            cfg.ui.vcRate = math.max(1, tonumber(ffi.string(bufVcRate)) or 100)
            saveConfig()
        end
        imgui.PopItemWidth()
        imgui.EndChild()

        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetVcAndHotkey", imgui.ImVec2(0, 108), true)
        imgui.PopStyleColor()

        local vcThemeSw = imgui.new.bool(cfg.ui.autoViceTheme ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 12))
        imgui.Text(u8"Авто-тема Vice City (неоновый стиль и VC$)")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_vctheme", vcThemeSw) then cfg.ui.autoViceTheme = vcThemeSw[0]; saveConfig() end

        imgui.SetCursorPosY(42)
        imgui.Separator()

        local hkSw = imgui.new.bool(cfg.ui.hotkeyEnabled ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 54))
        imgui.Text(u8"Горячая клавиша открытия /tck")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_hk", hkSw) then cfg.ui.hotkeyEnabled = hkSw[0]; saveConfig() end

        imgui.SetCursorPos(imgui.ImVec2(14, 78))
        local hkLabel = waitingForHotkey and "Нажмите любую клавишу..." or ((cfg.ui.hotkeyAlt ~= false and "Alt + " or "") .. getKeyNameSafe(cfg.ui.hotkeyKey or 0x47))
        if imgui.SmallButton(u8(hkLabel) .. "##bindHk") then
            waitingForHotkey = true
        end
        imgui.SameLine()
        local altCb = imgui.new.bool(cfg.ui.hotkeyAlt ~= false)
        if imgui.Checkbox("+ Alt##hkAlt", altCb) then
            cfg.ui.hotkeyAlt = altCb[0]; saveConfig()
        end
        imgui.EndChild()

        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetUpdates", imgui.ImVec2(0, updateAvailable and 126 or 96), true)
        imgui.PopStyleColor()

        local auBool = imgui.new.bool(cfg.autoUpdate ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 12))
        imgui.Text(u8"Автоматическое обновление скрипта (v" .. SCRIPT_VERSION .. ")")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("sw_au", auBool) then cfg.autoUpdate = auBool[0]; saveConfig() end

        imgui.SetCursorPos(imgui.ImVec2(14, 40))
        imgui.TextDisabled("%s", u8(updateStatusText))

        imgui.SetCursorPos(imgui.ImVec2(14, 62))
        if imgui.Button(fa.ROTATE .. u8"  Проверить обновления", imgui.ImVec2(195, 26)) then
            checkForUpdates(true)
        end
        if updateAvailable then
            imgui.SameLine()
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.30))
            if imgui.Button(u8("Обновить до v" .. tostring(updateAvailable.version)), imgui.ImVec2(180, 26)) then
                downloadUpdate(updateAvailable)
            end
            imgui.PopStyleColor()
            if updateAvailable.changelog and updateAvailable.changelog ~= "" then
                imgui.SetCursorPos(imgui.ImVec2(14, 96))
                imgui.TextDisabled("%s", u8("Изменения: ") .. tostring(updateAvailable.changelog))
            end
        end
        imgui.EndChild()

    elseif settingsSubTab == 2 then
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetTg", imgui.ImVec2(0, 260), true)
        imgui.PopStyleColor()
        imgui.SetCursorPos(imgui.ImVec2(14, 14))
        if imgui.InputText("Bot Token", bufTgToken, 128) then
            cfg.telegram.token = ffi.string(bufTgToken); saveConfig()
        end
        imgui.SetCursorPosX(14)
        if imgui.InputText("Chat ID", bufTgChatId, 64) then
            cfg.telegram.chatId = ffi.string(bufTgChatId); saveConfig()
        end
        imgui.SetCursorPosX(14)
        if imgui.Button(fa.PAPER_PLANE .. u8"  Отправить тестовое сообщение", imgui.ImVec2(240, 30)) then
            sendTelegramAsync("<b>ArzGoalTracker</b>\nТестовое уведомление успешно доставлено!")
        end
        imgui.Separator()

        local c1 = imgui.new.bool(cfg.telegram.notifyComplete)
        imgui.SetCursorPosX(14)
        imgui.Text(u8"Уведомлять при 100% выполнении цели")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("tg_c1", c1) then cfg.telegram.notifyComplete = c1[0]; saveConfig() end

        local c2 = imgui.new.bool(cfg.telegram.notifyMilestones)
        imgui.SetCursorPosX(14)
        imgui.Text(u8"Уведомлять на контрольных точках (25/50/75%)")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("tg_c2", c2) then cfg.telegram.notifyMilestones = c2[0]; saveConfig() end

        local c3 = imgui.new.bool(cfg.telegram.notifyBigIncome)
        imgui.SetCursorPosX(14)
        imgui.Text(u8"Уведомлять о крупном заработке")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("tg_c3", c3) then cfg.telegram.notifyBigIncome = c3[0]; saveConfig() end

        imgui.SetCursorPosX(14)
        if imgui.InputText(u8"Порог крупного заработка ($)", bufBigThreshold, 32) then
            cfg.telegram.bigIncomeThreshold = tonumber(ffi.string(bufBigThreshold)) or 5000000
            saveConfig()
        end
        imgui.EndChild()

    elseif settingsSubTab == 3 then
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
        imgui.BeginChild("SetOverlay", imgui.ImVec2(0, 275), true)
        imgui.PopStyleColor()
        local hudBool = imgui.new.bool(cfg.ui.hudEnabled)
        imgui.SetCursorPos(imgui.ImVec2(14, 14))
        imgui.Text(u8"Мини-виджет прогресса (HUD-оверлей)")
        imgui.SetCursorPos(imgui.ImVec2(14, 34))
        imgui.TextDisabled(u8"Отображает закреплённые цели и доход поверх игры")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        imgui.SetCursorPosY(22)
        if toggleSwitch("hud_en", hudBool) then cfg.ui.hudEnabled = hudBool[0]; saveConfig() end

        imgui.SetCursorPosY(62)
        imgui.Separator()
        local pdSw = imgui.new.bool(cfg.ui.showPdTimer ~= false)
        imgui.SetCursorPos(imgui.ImVec2(14, 74))
        imgui.Text(u8"Показывать таймер до PayDay (в оверлее и шапке)")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("hud_pd", pdSw) then cfg.ui.showPdTimer = pdSw[0]; saveConfig() end

        local lockSw = imgui.new.bool(cfg.ui.hudLocked == true)
        imgui.SetCursorPos(imgui.ImVec2(14, 106))
        imgui.Text(u8"Зафиксировать позицию HUD (Lock HUD)")
        imgui.SameLine(imgui.GetWindowWidth() - 56)
        if toggleSwitch("hud_lock", lockSw) then cfg.ui.hudLocked = lockSw[0]; saveConfig() end

        imgui.SetCursorPos(imgui.ImVec2(14, 140))
        imgui.Text(u8"Стиль оверлея:")
        local hudStyles = { "Полный", "Компактный", "Прозрачный" }
        for hi, hName in ipairs(hudStyles) do
            imgui.SameLine()
            local isSel = ((cfg.ui.hudStyle or 1) == hi)
            if isSel then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.35)) end
            if imgui.SmallButton(u8(hName) .. "##hst_" .. hi) then cfg.ui.hudStyle = hi; saveConfig() end
            if isSel then imgui.PopStyleColor() end
        end

        local hudAlpBuf = imgui.new.float(cfg.ui.hudAlpha or 0.92)
        imgui.SetCursorPos(imgui.ImVec2(14, 174))
        imgui.PushItemWidth(240)
        if imgui.SliderFloat(u8"Прозрачность фона HUD", hudAlpBuf, 0.10, 1.0) then
            cfg.ui.hudAlpha = hudAlpBuf[0]; saveConfig()
        end
        local hudWBuf = imgui.new.int(cfg.ui.hudWidth or 320)
        imgui.SetCursorPos(imgui.ImVec2(14, 208))
        if imgui.SliderInt(u8"Ширина HUD (px)", hudWBuf, 250, 460) then
            cfg.ui.hudWidth = hudWBuf[0]; saveConfig()
        end
        imgui.PopItemWidth()
        imgui.EndChild()
    end

    imgui.EndChild()
end


local function renderGoalEditorModal()
    if showAddModal[0] then
        local modalW = 500
        local modalH = bufType[0] == 0 and 640 or 365
        imgui.SetNextWindowSize(imgui.ImVec2(modalW, modalH), imgui.Cond.Always)
        local mFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse
        imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 10.0)
        imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.55))
        if imgui.Begin("GoalEditorModal", showAddModal, mFlags) then
            local mdl = imgui.GetWindowDrawList()
            local mpos = imgui.GetWindowPos()

            drawIconBadge(mdl, imgui.ImVec2(mpos.x + 26, mpos.y + 26), 13, editGoalId and getFaIcon("PEN") or getFaIcon("PLUS"), colAccent[0], colAccent[1], colAccent[2])
            imgui.SetCursorPos(imgui.ImVec2(48, 17))
            imgui.Text(u8(editGoalId and "Редактирование цели" or "Создание новой цели"))
            imgui.SameLine(modalW - 40)
            imgui.SetCursorPosY(12)
            if imgui.Button("X##closeModal", imgui.ImVec2(28, 28)) then
                showAddModal[0] = false
            end

            imgui.SetCursorPosY(50)
            imgui.Separator()

            imgui.SetCursorPos(imgui.ImVec2(14, 58))
            imgui.BeginChild("ModalBody", imgui.ImVec2(modalW - 28, modalH - 70), false)

            imgui.TextDisabled(u8"Основная информация:")
            imgui.PushItemWidth(-1)
            imgui.InputTextWithHint("##gTitle", u8"Название цели (напр. Заработать 100кк)", bufTitle, 128)
            imgui.InputTextWithHint("##gDesc", u8"Подробное описание (необязательно)", bufDesc, 256)
            imgui.PopItemWidth()

            local halfIn = (modalW - 36) / 2
            imgui.PushItemWidth(halfIn)
            if imgui.InputTextWithHint("##gTarget", u8"Целевое число (напр. 100.000.000)", bufTarget, 32) then
                local num = parseMoney(ffi.string(bufTarget))
                if num > 0 then
                    imgui.StrCopy(bufTarget, formatNumber(num))
                end
            end
            imgui.PopItemWidth()
            imgui.SameLine(0, 8)
            imgui.PushItemWidth(halfIn)
            imgui.InputTextWithHint("##gDeadline", u8"Срок (напр. 20.12)", bufDeadline, 64)
            imgui.PopItemWidth()

            if bufType[0] == 0 then
                local presets = {
                    { label = "10кк",  val = "10.000.000" },
                    { label = "50кк",  val = "50.000.000" },
                    { label = "100кк", val = "100.000.000" },
                    { label = "500кк", val = "500.000.000" },
                    { label = "1ккк",  val = "1.000.000.000" }
                }
                for pi, pr in ipairs(presets) do
                    if imgui.SmallButton(u8(pr.label) .. "##pr" .. pi) then
                        imgui.StrCopy(bufTarget, pr.val)
                    end
                    if pi < #presets then imgui.SameLine() end
                end
            elseif bufType[0] == 1 then
                local presets = {
                    { label = "100 AZ",   val = "100" },
                    { label = "500 AZ",   val = "500" },
                    { label = "1.000 AZ", val = "1.000" },
                    { label = "5.000 AZ", val = "5.000" },
                    { label = "10.000 AZ",val = "10.000" }
                }
                for pi, pr in ipairs(presets) do
                    if imgui.SmallButton(u8(pr.label) .. "##azpr" .. pi) then
                        imgui.StrCopy(bufTarget, pr.val)
                    end
                    if pi < #presets then imgui.SameLine() end
                end
            end

            imgui.Dummy(imgui.ImVec2(0, 4))
            imgui.TextDisabled(u8"Период и тип цели:")
            local periodNames = { "День", "Неделя", "Месяц" }
            local pBtnW = (modalW - 44) / 3
            for pi, pName in ipairs(periodNames) do
                local isSel = (bufPeriod[0] == pi - 1)
                if isSel then
                    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.25))
                    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
                else
                    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.13, 0.13, 0.15, 1.0))
                    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.70, 0.72, 0.74, 1.0))
                end
                if imgui.Button(u8(pName) .. "##per" .. pi, imgui.ImVec2(pBtnW, 28)) then
                    bufPeriod[0] = pi - 1
                end
                imgui.PopStyleColor(2)
                if pi < 3 then imgui.SameLine(0, 8) end
            end

            local typeNames = { "Авто (Вирты)", "Авто (AZ-Coins)", "Ручная" }
            local tBtnW = (modalW - 44) / 3
            for ti, tName in ipairs(typeNames) do
                local isSel = (bufType[0] == ti - 1)
                if isSel then
                    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.25))
                    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
                else
                    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.13, 0.13, 0.15, 1.0))
                    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.70, 0.72, 0.74, 1.0))
                end
                if imgui.Button(u8(tName) .. "##tp" .. ti, imgui.ImVec2(tBtnW, 28)) then
                    bufType[0] = ti - 1
                end
                imgui.PopStyleColor(2)
                if ti < 3 then imgui.SameLine(0, 8) end
            end

            if bufType[0] == 0 then
                imgui.Dummy(imgui.ImVec2(0, 4))
                imgui.TextDisabled(u8"Источники дохода для этой цели:")
                imgui.SameLine(modalW - 195)
                if imgui.SmallButton(u8"Выбрать все") then
                    for _, s in ipairs(INCOME_SOURCES_LIST) do bufAllowedSources[s.key] = true end
                end
                imgui.SameLine()
                if imgui.SmallButton(u8"Снять все") then
                    for _, s in ipairs(INCOME_SOURCES_LIST) do bufAllowedSources[s.key] = false end
                end

                imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.08, 0.08, 0.09, 1.0))
                imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.18, 0.19, 0.21, 1.0))
                imgui.BeginChild("ModalSources", imgui.ImVec2(0, 198), true)
                imgui.PopStyleColor(2)
                local sBtnW = (modalW - 56) / 2
                local sdl = imgui.GetWindowDrawList()
                local visIdx = 0
                for si, s in ipairs(INCOME_SOURCES_LIST) do
                    if not s.isAZ then
                    visIdx = visIdx + 1
                    local isOn = bufAllowedSources[s.key] == true
                    local sp = imgui.GetCursorScreenPos()
                    local bgC = isOn and imgui.ColorConvertFloat4ToU32(imgui.ImVec4(s.color[1], s.color[2], s.color[3], 0.16)) or 0xFF1A1A1D
                    local bdC = isOn and imgui.ColorConvertFloat4ToU32(imgui.ImVec4(s.color[1], s.color[2], s.color[3], 0.65)) or 0xFF28282C
                    local dotC = isOn and imgui.ColorConvertFloat4ToU32(imgui.ImVec4(s.color[1], s.color[2], s.color[3], 1.0)) or 0xFF55555A
                    local txtC = isOn and 0xFFF2F2F2 or 0xFF88888E

                    sdl:AddRectFilled(sp, imgui.ImVec2(sp.x + sBtnW, sp.y + 27), bgC, 6.0)
                    sdl:AddRect(sp, imgui.ImVec2(sp.x + sBtnW, sp.y + 27), bdC, 6.0, 0, 1.0)
                    sdl:AddCircleFilled(imgui.ImVec2(sp.x + 14, sp.y + 13.5), 4.0, dotC, 12)
                    sdl:AddText(imgui.ImVec2(sp.x + 25, sp.y + 6.5), txtC, u8(s.name))

                    if imgui.InvisibleButton("##msrc_" .. s.key, imgui.ImVec2(sBtnW, 27)) then
                        bufAllowedSources[s.key] = not isOn
                    end
                    if visIdx % 2 == 1 then
                        imgui.SameLine(0, 6)
                    end
                    end
                end
                imgui.EndChild()

                imgui.Dummy(imgui.ImVec2(0, 2))
                imgui.TextDisabled(u8"Привязка к личному счёту (копилка с напоминалкой):")
                local accW = (modalW - 68) / 6
                for i = 1, 6 do
                    local isAcc = bufAllowedAccounts[i] == true
                    if isAcc then
                        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.95, 0.72, 0.15, 0.28))
                        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.98, 0.80, 0.25, 1.0))
                    else
                        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.13, 0.13, 0.15, 1.0))
                        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.60, 0.62, 0.65, 1.0))
                    end
                    if imgui.Button(u8("Счёт №" .. i) .. "##macc_" .. i, imgui.ImVec2(accW, 28)) then
                        bufAllowedAccounts[i] = not isAcc
                    end
                    imgui.PopStyleColor(2)
                    if i < 6 then imgui.SameLine(0, 8) end
                end
            end

            imgui.Dummy(imgui.ImVec2(0, 8))
            local actBtnW = (modalW - 36) / 2
            imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.30))
            if imgui.Button(fa.CHECK .. u8"  Сохранить цель", imgui.ImVec2(actBtnW, 34)) then
                local periods = {"day", "week", "month"}
                local title = u8:decode(ffi.string(bufTitle))
                local target = math.max(1, parseMoney(ffi.string(bufTarget)))
                local allowedCopy = nil
                local accCopy = nil
                if bufType[0] == 0 then
                    allowedCopy = {}
                    for _, s in ipairs(INCOME_SOURCES_LIST) do
                        allowedCopy[s.key] = bufAllowedSources[s.key] == true
                    end
                    accCopy = {}
                    for i = 1, 6 do
                        accCopy[tostring(i)] = bufAllowedAccounts[i] == true
                    end
                end
                if editGoalId then
                    for _, g in ipairs(cfg.goals) do
                        if g.id == editGoalId then
                            g.title = title; g.target = target
                            g.description = u8:decode(ffi.string(bufDesc))
                            g.deadline = u8:decode(ffi.string(bufDeadline))
                            g.period = periods[bufPeriod[0] + 1]
                            g.type = bufType[0] == 0 and "auto" or (bufType[0] == 1 and "az" or "manual")
                            g.allowedSources = allowedCopy
                            g.allowedAccounts = accCopy
                        end
                    end
                else
                    table.insert(cfg.goals, {
                        id = cfg.nextId,
                        title = title,
                        description = u8:decode(ffi.string(bufDesc)),
                        deadline = u8:decode(ffi.string(bufDeadline)),
                        target = target,
                        current = 0,
                        pendingDeposit = 0,
                        period = periods[bufPeriod[0] + 1],
                        type = bufType[0] == 0 and "auto" or (bufType[0] == 1 and "az" or "manual"),
                        allowedSources = allowedCopy,
                        allowedAccounts = accCopy,
                        milestones = {},
                        history = {}
                    })
                    cfg.nextId = cfg.nextId + 1
                end
                saveConfig()
                showAddModal[0] = false
            end
            imgui.PopStyleColor()
            imgui.SameLine(0, 8)
            if imgui.Button(u8"Отмена", imgui.ImVec2(actBtnW, 34)) then
                showAddModal[0] = false
            end
            imgui.EndChild()
            imgui.End()
        end
        imgui.PopStyleColor()
        imgui.PopStyleVar()
    end


end

local function renderParserModal()
    if showParserModal[0] and parserModalSource then
        local subs = SUB_PARSERS[parserModalSource.key] or {}
        local pmW = 460
        local pmH = 105 + math.max(1, #subs) * 50
        imgui.SetNextWindowSize(imgui.ImVec2(pmW, pmH), imgui.Cond.Always)
        local pmFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse
        imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 10.0)
        imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(parserModalSource.color[1], parserModalSource.color[2], parserModalSource.color[3], 0.60))
        if imgui.Begin("ParserCfgModal", showParserModal, pmFlags) then
            local pdl = imgui.GetWindowDrawList()
            local ppos = imgui.GetWindowPos()
            drawIconBadge(pdl, imgui.ImVec2(ppos.x + 26, ppos.y + 26), 13, getFaIcon(parserModalSource.icon), parserModalSource.color[1], parserModalSource.color[2], parserModalSource.color[3])
            imgui.SetCursorPos(imgui.ImVec2(48, 17))
            imgui.Text(u8("Настройка парсера: " .. parserModalSource.name))
            imgui.SameLine(pmW - 40)
            imgui.SetCursorPosY(12)
            if imgui.Button("X##closePm", imgui.ImVec2(28, 28)) then
                showParserModal[0] = false
            end
            imgui.SetCursorPosY(50)
            imgui.Separator()

            imgui.SetCursorPos(imgui.ImVec2(14, 58))
            imgui.BeginChild("PmBody", imgui.ImVec2(pmW - 28, pmH - 70), false)
            for _, spItem in ipairs(subs) do
                local spEnabled = isSubParserEnabled(spItem.key)
                local spCb = imgui.new.bool(spEnabled)
                imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.095, 0.095, 0.10, 1.0))
                imgui.BeginChild("PmItem_" .. spItem.key, imgui.ImVec2(0, 44), true)
                imgui.PopStyleColor()
                imgui.SetCursorPos(imgui.ImVec2(12, 6))
                imgui.Text(u8(spItem.name))
                imgui.SetCursorPos(imgui.ImVec2(12, 23))
                imgui.TextDisabled("%s", u8(spItem.desc))
                imgui.SetCursorPos(imgui.ImVec2(pmW - 82, 12))
                if toggleSwitch("pm_sw_" .. spItem.key, spCb) then
                    cfg.subParsers[spItem.key] = spCb[0]
                    saveConfig()
                end
                imgui.EndChild()
            end
            imgui.EndChild()
            imgui.End()
        end
        imgui.PopStyleColor()
        imgui.PopStyleVar()
    end


end

local function renderAmountModal()
    if showAmountModal[0] then
        imgui.SetNextWindowSize(imgui.ImVec2(320, 145), imgui.Cond.Always)
        if imgui.Begin(u8"Ручной ввод прогресса", showAmountModal, imgui.WindowFlags.NoResize) then
            imgui.SetCursorPos(imgui.ImVec2(12, 34))
            imgui.BeginChild("AmountBody", imgui.ImVec2(296, 100), false)
            if imgui.InputText(u8"Сумма / число", bufAddAmount, 32) then
                local num = parseMoney(ffi.string(bufAddAmount))
                if num > 0 then imgui.StrCopy(bufAddAmount, formatNumber(num)) end
            end
            imgui.Dummy(imgui.ImVec2(0, 6))
            if imgui.Button(u8"Прибавить (+)", imgui.ImVec2(115, 28)) then
                local val = parseMoney(ffi.string(bufAddAmount))
                for _, g in ipairs(cfg.goals) do
                    if g.id == amountGoalId and val > 0 then
                        local prev = g.target > 0 and (g.current / g.target) * 100 or 0
                        g.current = g.current + val
                        g.history = g.history or {}
                        table.insert(g.history, 1, { time = os.date("%H:%M:%S %d.%m"), source = "Ручной ввод", amount = val })
                        if #g.history > 50 then table.remove(g.history) end
                        notifyGoalProgress(g, prev, g.target > 0 and (g.current / g.target) * 100 or 0)
                        saveConfig()
                        break
                    end
                end
                showAmountModal[0] = false
            end
            imgui.SameLine()
            if imgui.Button(u8"Задать (=)", imgui.ImVec2(95, 28)) then
                local val = parseMoney(ffi.string(bufAddAmount))
                for _, g in ipairs(cfg.goals) do
                    if g.id == amountGoalId then
                        local prev = g.target > 0 and (g.current / g.target) * 100 or 0
                        g.current = val
                        notifyGoalProgress(g, prev, g.target > 0 and (g.current / g.target) * 100 or 0)
                        saveConfig()
                        break
                    end
                end
                showAmountModal[0] = false
            end
            imgui.SameLine()
            if imgui.Button(u8"Х", imgui.ImVec2(36, 28)) then
                showAmountModal[0] = false
            end
            imgui.EndChild()
            imgui.End()
        end
    end

end

local function getPlayerTrackerRank(totMoney)
    if totMoney >= 5000000000 then return "Легенда Arizona", 0xFFFBBF24
    elseif totMoney >= 1000000000 then return "Миллиардер", 0xFFA855F7
    elseif totMoney >= 250000000 then return "Магнат", 0xFF38BDF8
    elseif totMoney >= 50000000 then return "Опытный фармила", 0xFF2ED573
    else return "Начинающий", 0xFF94A3B8 end
end

local function renderProfileCard()
    if profilePopupOpen and showWindow[0] then
        local pw, ph = 300, 320
        local px = mainWinPos.x + mainWinSize.x + 8
        local sw = getScreenResolution()
        if px + pw > sw then px = mainWinPos.x - pw - 8 end
        imgui.SetNextWindowPos(imgui.ImVec2(px, mainWinPos.y), imgui.Cond.Always)
        imgui.SetNextWindowSize(imgui.ImVec2(pw, ph), imgui.Cond.Always)
        local pfFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings
        imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 12.0)
        imgui.PushStyleColor(imgui.Col.WindowBg, imgui.ImVec4(0.072, 0.075, 0.084, 0.99))
        imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.45))
        if imgui.Begin("ArzProfileCard", nil, pfFlags) then
            local pdl = imgui.GetWindowDrawList()
            local ppos = imgui.GetWindowPos()
            if imgui.IsMouseClicked(0) and not avatarHoveredGlobal and not imgui.IsMouseHoveringRect(ppos, imgui.ImVec2(ppos.x + pw, ppos.y + ph), false) then
                profilePopupOpen = false
            end

            local _, ppid = sampGetPlayerIdByCharHandle(PLAYER_PED)
            local nick = (ppid and sampGetPlayerNickname(ppid)) or "Игрок"
            local okSrv, rawSrv = pcall(sampGetCurrentServerName)
            local srvName = "Arizona RP"
            if okSrv and rawSrv and rawSrv ~= "" then
                local cleanSrv = rawSrv:match("|%s*([^|%[%]]+)") or rawSrv:gsub("Arizona Role Play%s*", ""):gsub("Arizona RP%s*", "")
                cleanSrv = cleanSrv:gsub("^%s+", ""):gsub("%s+$", "")
                if cleanSrv ~= "" then srvName = cleanSrv end
            end
            if #srvName > 16 then srvName = srvName:sub(1, 14) .. ".." end

            local srvTex = serverIconsCache[srvName]
            if srvTex == nil then
                local baseDir = getWorkingDirectory() .. "\\ResHelper\\files\\server_icons\\"
                local candidates = {
                    baseDir .. srvName .. ".png",
                    baseDir .. srvName:gsub("%-", " ") .. ".png",
                    baseDir .. srvName:gsub("%s+", "-") .. ".png"
                }
                srvTex = false
                for _, cp in ipairs(candidates) do
                    if doesFileExist(cp) then
                        local okT, tex = pcall(imgui.CreateTextureFromFile, cp)
                        if okT and tex then srvTex = tex; break end
                    end
                end
                serverIconsCache[srvName] = srvTex
            end

            local ar, ag, ab = getEffectiveAccent()
            local totM = (cfg.stats and cfg.stats.totalMoney) or 0
            local totA = (cfg.stats and cfg.stats.totalAZ) or 0
            local totOps = (cfg.stats and cfg.stats.totalOps) or 0
            local rankName, rankCol = getPlayerTrackerRank(totM)
            local tgOk = cfg.telegram and cfg.telegram.token ~= "" and cfg.telegram.chatId ~= ""

            imgui.SetCursorPos(imgui.ImVec2(12, 12))
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.10, 0.105, 0.118, 1.0))
            imgui.BeginChild("PfHeaderCard", imgui.ImVec2(pw - 24, 78), true)
            imgui.PopStyleColor()
            local hdl = imgui.GetWindowDrawList()
            local hp = imgui.GetWindowPos()

            drawIconBadge(hdl, imgui.ImVec2(hp.x + 30, hp.y + 39), 19, getFaIcon("USER"), ar, ag, ab)
            hdl:AddCircleFilled(imgui.ImVec2(hp.x + 44, hp.y + 53), 5.0, 0xFF2ED573, 16)

            imgui.SetCursorPos(imgui.ImVec2(58, 10))
            imgui.Text("%s", u8(nick))

            imgui.SetCursorPos(imgui.ImVec2(58, 30))
            hdl:AddCircleFilled(imgui.ImVec2(hp.x + 63, hp.y + 37), 3.5, rankCol, 12)
            imgui.SetCursorPos(imgui.ImVec2(72, 30))
            imgui.TextDisabled("%s", u8(rankName))

            if srvTex then
                hdl:AddImage(srvTex, imgui.ImVec2(hp.x + 58, hp.y + 50), imgui.ImVec2(hp.x + 74, hp.y + 66))
                imgui.SetCursorPos(imgui.ImVec2(78, 50))
            else
                imgui.SetCursorPos(imgui.ImVec2(58, 50))
            end
            imgui.TextDisabled("%s", u8(srvName))

            drawPill(hdl, imgui.ImVec2(hp.x + pw - 92, hp.y + 47), tgOk and "TG: ON" or "TG: OFF", tgOk and 0x242ED573 or 0x16FFFFFF, tgOk and 0x772ED573 or 0x28FFFFFF, tgOk and 0xFF2ED573 or 0xFF88888E)
            imgui.EndChild()

            local todayKey = os.date("%Y-%m-%d")
            local todayRec = cfg.stats and cfg.stats.byDay and cfg.stats.byDay[todayKey]
            local todayMoney = todayRec and (todayRec.money or 0) or 0
            local todayAZ = todayRec and (todayRec.az or 0) or 0
            local bestD = (cfg.stats and cfg.stats.bestDay) or { money = 0 }
            local sesSec = math.floor(os.clock() - sessionStartClock)
            local sesTimeStr = string.format("%02d:%02d:%02d", math.floor(sesSec / 3600), math.floor((sesSec % 3600) / 60), sesSec % 60)

            imgui.SetCursorPos(imgui.ImVec2(12, 98))
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.10, 0.105, 0.118, 1.0))
            imgui.BeginChild("PfSummaryCard", imgui.ImVec2(pw - 24, 114), true)
            imgui.PopStyleColor()

            imgui.SetCursorPos(imgui.ImVec2(12, 10))
            imgui.TextDisabled(u8"За сегодня")
            imgui.SetCursorPos(imgui.ImVec2(148, 10))
            imgui.TextDisabled(u8"За всё время")

            imgui.SetCursorPos(imgui.ImVec2(12, 28))
            imgui.TextColored(imgui.ImVec4(ar, ag, ab, 1.0), "%s", "+" .. formatMoneyStr(todayMoney))
            imgui.SetCursorPos(imgui.ImVec2(148, 28))
            imgui.Text("%s", formatMoneyStr(totM))

            imgui.SetCursorPos(imgui.ImVec2(12, 46))
            imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", "+" .. formatNumber(todayAZ) .. " AZ")
            imgui.SetCursorPos(imgui.ImVec2(148, 46))
            imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", formatNumber(totA) .. " AZ")

            imgui.SetCursorPosY(72)
            imgui.Separator()

            imgui.SetCursorPos(imgui.ImVec2(12, 84))
            imgui.TextDisabled(u8"Рекорд: ")
            imgui.SameLine(0, 0)
            imgui.TextColored(imgui.ImVec4(0.95, 0.42, 0.55, 1.0), "%s", (bestD.money or 0) > 0 and formatMoneyStr(bestD.money) or "Нет")

            imgui.SetCursorPos(imgui.ImVec2(168, 84))
            imgui.TextDisabled(u8"Сессия: ")
            imgui.SameLine(0, 0)
            imgui.TextColored(imgui.ImVec4(0.40, 0.72, 0.98, 1.0), "%s", sesTimeStr)
            imgui.EndChild()

            local dCnt, dDone, dPct = getPeriodStats("day")
            imgui.SetCursorPos(imgui.ImVec2(12, 220))
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.10, 0.105, 0.118, 1.0))
            imgui.BeginChild("PfGoalCard", imgui.ImVec2(pw - 24, 48), true)
            imgui.PopStyleColor()
            imgui.SetCursorPos(imgui.ImVec2(12, 8))
            imgui.Text("%s", u8(string.format("Цели на день: %d / %d (%.0f%%)", dDone, dCnt, dPct)))
            local opsStr = "x" .. formatNumber(totOps)
            imgui.SameLine(pw - 36 - imgui.CalcTextSize(opsStr).x)
            imgui.TextDisabled("%s", opsStr)
            local gp = imgui.GetWindowPos()
            drawGradientBar(imgui.GetWindowDrawList(), imgui.ImVec2(gp.x + 12, gp.y + 30), pw - 48, 6, dPct, getAccentU32(0.95), 0xFF38BDF8)
            imgui.EndChild()

            imgui.SetCursorPos(imgui.ImVec2(12, 276))
            local b3W = (pw - 36) / 3
            if imgui.Button(getFaIcon("BULLSEYE") .. u8" Цели", imgui.ImVec2(b3W, 32)) then currentTab = 1; profilePopupOpen = false end
            imgui.SameLine(0, 6)
            if imgui.Button(getFaIcon("CHART_BAR") .. u8" Стата", imgui.ImVec2(b3W, 32)) then currentTab = 6; statsAnimProgress = 0.0; profilePopupOpen = false end
            imgui.SameLine(0, 6)
            if imgui.Button(getFaIcon("SLIDERS") .. u8" Опции", imgui.ImVec2(b3W, 32)) then currentTab = 7; profilePopupOpen = false end

            imgui.End()
        end
        imgui.PopStyleColor(2)
        imgui.PopStyleVar()
    end
end

imgui.OnInitialize(function()
    imgui.GetIO().IniFilename = nil
    local config = imgui.ImFontConfig()
    config.MergeMode = true
    config.PixelSnapH = true
    local iconRanges = imgui.new.ImWchar[3](fa.min_range, fa.max_range, 0)
    imgui.GetIO().Fonts:AddFontFromMemoryCompressedBase85TTF(fa.get_font_data_base85("solid"), 14, config, iconRanges)
    local cyrRanges = imgui.GetIO().Fonts:GetGlyphRangesCyrillic()
    if doesFileExist("C:\\Windows\\Fonts\\arialbd.ttf") then
        fontBig = imgui.GetIO().Fonts:AddFontFromFileTTF("C:\\Windows\\Fonts\\arialbd.ttf", 18.0, nil, cyrRanges)
    end
end)

imgui.OnFrame(function() return showWindow[0] or windowAnimAlpha > 0.01 end, function()
    local nowClock = os.clock()
    local dt = math.min(0.05, math.max(0.001, nowClock - lastFrameClock))
    lastFrameClock = nowClock

    if cfg.ui and cfg.ui.smoothOpen == false then
        windowAnimAlpha = showWindow[0] and 1.0 or 0.0
    else
        local targetAlpha = showWindow[0] and 1.0 or 0.0
        windowAnimAlpha = windowAnimAlpha + (targetAlpha - windowAnimAlpha) * math.min(1.0, dt * 14.0)
        if not showWindow[0] and windowAnimAlpha < 0.01 then windowAnimAlpha = 0.0 end
    end
    imgui.PushStyleVarFloat(imgui.StyleVar.Alpha, windowAnimAlpha)
    applyStyle()
    imgui.SetNextWindowSize(imgui.ImVec2(920, 560), imgui.Cond.FirstUseEver)
    local winFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoScrollbar
    if imgui.Begin("ArzGoalTracker_Main", showWindow, winFlags) then
        imgui.SetWindowFontScale(cfg.ui.uiScale or 1.0)
        mainWinPos = imgui.GetWindowPos()
        mainWinSize = imgui.GetWindowSize()
        local ar, ag, ab = getEffectiveAccent()
        drawGlowRect(imgui.GetWindowDrawList(), mainWinPos, imgui.ImVec2(mainWinPos.x + mainWinSize.x, mainWinPos.y + mainWinSize.y), sliderRounding[0], ar, ag, ab, 0.12)
        local tabs = {
            { cat = "Цели:",      icon = fa.CALENDAR_DAY,  label = "Цели на день" },
            { cat = nil,          icon = fa.CALENDAR_WEEK, label = "Цели на неделю" },
            { cat = nil,          icon = fa.CALENDAR,      label = "Цели на месяц" },
            { cat = "Аналитика:", icon = fa.COINS or fa.DOLLAR_SIGN or "", label = "Заработки" },
            { cat = nil,          icon = fa.CHART_PIE,     label = "Графики" },
            { cat = nil,          icon = fa.CHART_BAR or fa.CHART_LINE or fa.CHART_PIE, label = "Статистика" },
            { cat = "Система:",   icon = fa.SLIDERS,       label = "Настройки" },
            { cat = nil,          icon = fa.CIRCLE_INFO or fa.INFO_CIRCLE or fa.INFO or "i", label = "О скрипте" }
        }

        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.055, 0.055, 0.058, 1.0))
        imgui.BeginChild("LeftSidebar", imgui.ImVec2(205, 0), true)
        imgui.PopStyleColor()

        local sbPos = imgui.GetCursorScreenPos()
        local sbDl = imgui.GetWindowDrawList()
        drawIconBadge(sbDl, imgui.ImVec2(sbPos.x + 28, sbPos.y + 26), 14, getFaIcon("BULLSEYE"), colAccent[0], colAccent[1], colAccent[2])
        imgui.SetCursorPos(imgui.ImVec2(50, 17))
        imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "Goal Tracker")
        imgui.SetCursorPosY(48)

        local sbDrawList = imgui.GetWindowDrawList()
        local activeTargetY = nil
        local tabPositions = {}
        local sbLeftX = sbPos.x
        for i, t in ipairs(tabs) do
            if t.cat then
                imgui.Dummy(imgui.ImVec2(0, 6))
                imgui.SetCursorPosX(14)
                local catP = imgui.GetCursorScreenPos()
                local catTxt = u8(t.cat)
                local catW = imgui.CalcTextSize(catTxt).x
                sbDrawList:AddText(catP, 0xFF707478, catTxt)
                sbDrawList:AddLine(imgui.ImVec2(catP.x + catW + 10, catP.y + 7), imgui.ImVec2(sbLeftX + 193, catP.y + 7), 0xFF26282B, 1.0)
                imgui.Dummy(imgui.ImVec2(180, 18))
            end

            local isActive = (i == currentTab)
            imgui.SetCursorPosX(10)
            local p = imgui.GetCursorScreenPos()
            local btnW, btnH = 185, 34
            tabPositions[i] = p
            if isActive then activeTargetY = p.y end

            if imgui.InvisibleButton("##sbtab_" .. i, imgui.ImVec2(btnW, btnH)) then
                if currentTab ~= i and i == 5 then chartsAnimProgress = 0.0 end
                if currentTab ~= i and i == 6 then statsAnimProgress = 0.0 end
                currentTab = i
            end
            local isHov = imgui.IsItemHovered()
            if not isActive and isHov then
                sbDrawList:AddRectFilled(p, imgui.ImVec2(p.x + btnW, p.y + btnH), 0x0CFFFFFF, 8.0)
            end

            local itemCol = isActive and getAccentU32(1.0) or (isHov and 0xFFFFFFFF or 0xFFB0B4B8)
            local icoSz = imgui.CalcTextSize(t.icon)
            sbDrawList:AddText(imgui.ImVec2(p.x + 22 - icoSz.x / 2, p.y + (btnH - icoSz.y) / 2), itemCol, t.icon)
            local lblTxt = u8(t.label)
            local lblSz = imgui.CalcTextSize(lblTxt)
            sbDrawList:AddText(imgui.ImVec2(p.x + 44, p.y + (btnH - lblSz.y) / 2), itemCol, lblTxt)
        end
        if activeTargetY then
            if not sidebarAnimY or (cfg.ui and cfg.ui.smoothMenu == false) then
                sidebarAnimY = activeTargetY
            else
                sidebarAnimY = sidebarAnimY + (activeTargetY - sidebarAnimY) * math.min(1.0, dt * 16.0)
            end
            local ap = tabPositions[currentTab]
            if ap then
                sbDrawList:AddRectFilled(imgui.ImVec2(ap.x, sidebarAnimY), imgui.ImVec2(ap.x + 185, sidebarAnimY + 34), getAccentU32(0.16), 8.0)
                sbDrawList:AddRect(imgui.ImVec2(ap.x, sidebarAnimY), imgui.ImVec2(ap.x + 185, sidebarAnimY + 34), getAccentU32(0.75), 8.0, 0, 1.2)
                sbDrawList:AddRectFilled(imgui.ImVec2(ap.x + 3, sidebarAnimY + 7), imgui.ImVec2(ap.x + 6, sidebarAnimY + 27), getAccentU32(1.0), 1.5)
            end
        end

        local tgOk = cfg.telegram and cfg.telegram.token ~= "" and cfg.telegram.chatId ~= ""
        imgui.SetCursorPos(imgui.ImVec2(14, imgui.GetWindowHeight() - 78))
        sbDl:AddCircleFilled(imgui.ImVec2(sbPos.x + 19, sbPos.y + imgui.GetWindowHeight() - 71), 4.0, tgOk and 0xFF2ED573 or 0xFF666666, 12)
        imgui.SetCursorPos(imgui.ImVec2(28, imgui.GetWindowHeight() - 78))
        imgui.TextDisabled(u8(tgOk and "TG: Подключён" or "TG: Не настроен"))

        imgui.SetCursorPos(imgui.ImVec2(14, imgui.GetWindowHeight() - 58))
        sbDl:AddCircleFilled(imgui.ImVec2(sbPos.x + 19, sbPos.y + imgui.GetWindowHeight() - 51), 4.0, cfg.ui.hudEnabled and getAccentU32(1.0) or 0xFF666666, 12)
        imgui.SetCursorPos(imgui.ImVec2(28, imgui.GetWindowHeight() - 58))
        imgui.TextDisabled(u8(cfg.ui.hudEnabled and "HUD: Включён" or "HUD: Выключен"))

        imgui.SetCursorPos(imgui.ImVec2(14, imgui.GetWindowHeight() - 36))
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.10, 0.10, 0.11, 1.0))
        imgui.Button("v" .. SCRIPT_VERSION .. " | /tck", imgui.ImVec2(110, 24))
        imgui.PopStyleColor()
        imgui.EndChild()

        imgui.SameLine(0, 0)

        imgui.BeginChild("RightPanel", imgui.ImVec2(0, 0), false)
        imgui.BeginChild("RightHeader", imgui.ImVec2(0, 50), false)
        local hp = imgui.GetCursorScreenPos()
        local hdl = imgui.GetWindowDrawList()
        drawIconBadge(hdl, imgui.ImVec2(hp.x + 28, hp.y + 25), 14, tabs[currentTab].icon, colAccent[0], colAccent[1], colAccent[2])
        imgui.SetCursorPos(imgui.ImVec2(52, 16))
        imgui.Text(u8(tabs[currentTab].label))
        local sesBadge = "+" .. formatMoneyStr(sessionIncome)
        local azBadge = "+" .. formatNumber(sessionAZ) .. " AZ"
        local pdStr, pdRem = getPayDayTimer()
        local startX = hp.x + imgui.GetWindowWidth() - 465
        if cfg.ui.showPdTimer ~= false then
            local pdBg = pdRem <= 120 and 0x28F59E0B or 0x223B82F6
            local pdBd = pdRem <= 120 and 0x88F59E0B or 0x773B82F6
            local pdTc = pdRem <= 120 and 0xFFFBBF24 or 0xFF60A5FA
            local bwPd = drawPill(hdl, imgui.ImVec2(startX, hp.y + 15), u8("до PD: ") .. pdStr, pdBg, pdBd, pdTc)
            startX = startX + bwPd + 8
        else
            startX = hp.x + imgui.GetWindowWidth() - 320
        end
        local bw1 = drawPill(hdl, imgui.ImVec2(startX, hp.y + 15), u8("Сессия: ") .. sesBadge, getAccentU32(0.16), getAccentU32(0.55), getAccentU32(1.0))
        drawPill(hdl, imgui.ImVec2(startX + bw1 + 8, hp.y + 15), azBadge, 0x24F59E0B, 0x77F59E0B, 0xFFFBBF24)
        imgui.SameLine(imgui.GetWindowWidth() - 142)
        imgui.SetCursorPosY(13)
        if imgui.SmallButton(cfg.ui.showInVC and "VC$" or "SA$") then
            cfg.ui.showInVC = not cfg.ui.showInVC
            saveConfig()
        end

        local avX, avY = hp.x + imgui.GetWindowWidth() - 78, hp.y + 25
        local mp = imgui.GetMousePos()
        avatarHoveredGlobal = ((mp.x - avX)^2 + (mp.y - avY)^2) <= 16^2
        drawIconBadge(hdl, imgui.ImVec2(avX, avY), 13, getFaIcon("USER"), colAccent[0], colAccent[1], colAccent[2])
        hdl:AddCircleFilled(imgui.ImVec2(avX + 9, avY + 9), 4.0, 0xFF2ED573, 12)
        imgui.SetCursorScreenPos(imgui.ImVec2(avX - 13, avY - 13))
        if imgui.InvisibleButton("##profile_btn", imgui.ImVec2(26, 26)) then
            profilePopupOpen = not profilePopupOpen
        end

        imgui.SameLine(imgui.GetWindowWidth() - 44)
        imgui.SetCursorPosY(11)
        if imgui.Button("X", imgui.ImVec2(28, 28)) then
            showWindow[0] = false
        end
        imgui.EndChild()

        imgui.SetCursorPos(imgui.ImVec2(14, 54))
        imgui.BeginChild("RightContent", imgui.ImVec2(imgui.GetWindowWidth() - 28, imgui.GetWindowHeight() - 66), false)
        if currentTab == 1 then renderGoalsTab("day")
        elseif currentTab == 2 then renderGoalsTab("week")
        elseif currentTab == 3 then renderGoalsTab("month")
        elseif currentTab == 4 then renderIncomeSourcesTab()
        elseif currentTab == 5 then
            chartsAnimProgress = math.min(1.0, chartsAnimProgress + dt * 2.8)
            renderChartsTab()
        elseif currentTab == 6 then
            statsAnimProgress = math.min(1.0, statsAnimProgress + dt * 2.8)
            renderStatisticsTab()
        elseif currentTab == 7 then renderSettingsTab()
        elseif currentTab == 8 then renderAboutTab()
        end
        imgui.EndChild()
        imgui.EndChild()
        imgui.End()
    end

    renderGoalEditorModal()
    renderParserModal()
    renderAmountModal()
    renderProfileCard()
    imgui.PopStyleVar()
end)

imgui.OnFrame(function() return showUpdatePrompt[0] and updateAvailable ~= nil end, function()
    applyStyle()
    local sw, sh = getScreenResolution()
    local pw, ph = 480, 325
    imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.Always, imgui.ImVec2(0.5, 0.5))
    imgui.SetNextWindowSize(imgui.ImVec2(pw, ph), imgui.Cond.Always)
    local pFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 12.0)
    imgui.PushStyleColor(imgui.Col.WindowBg, imgui.ImVec4(0.068, 0.072, 0.080, 0.98))
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.45))
    if imgui.Begin("ArzUpdatePrompt", showUpdatePrompt, pFlags) then
        local dl = imgui.GetWindowDrawList()
        local wp = imgui.GetWindowPos()

        drawIconBadge(dl, imgui.ImVec2(wp.x + 32, wp.y + 32), 16, getFaIcon("DOWNLOAD"), colAccent[0], colAccent[1], colAccent[2])
        imgui.SetCursorPos(imgui.ImVec2(58, 15))
        imgui.Text(u8"Доступно обновление")
        imgui.SetCursorPos(imgui.ImVec2(58, 34))
        imgui.TextDisabled("ArzGoalTracker | Arizona RP")

        local verStr = "v" .. SCRIPT_VERSION .. "  ->  v" .. tostring(updateAvailable.version)
        local vw = imgui.CalcTextSize(verStr).x + 18
        drawPill(dl, imgui.ImVec2(wp.x + pw - vw - 16, wp.y + 21), verStr, getAccentU32(0.16), getAccentU32(0.55), getAccentU32(1.0))

        imgui.SetCursorPosY(64)
        imgui.Separator()

        imgui.SetCursorPos(imgui.ImVec2(16, 76))
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.092, 0.096, 0.106, 1.0))
        imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.18, 0.19, 0.21, 1.0))
        imgui.BeginChild("UpdInfoBox", imgui.ImVec2(pw - 32, 162), true)
        imgui.PopStyleColor(2)

        local infoRows = {
            { icon = "SHIELD_HALVED", title = "Полная сохранность данных",  desc = "Все ваши цели, прогресс и статистика останутся на месте",   col = {0.18, 0.84, 0.45} },
            { icon = "BOLT",          title = "Стабильность и оптимизация", desc = "Улучшена работа парсеров и плавность интерфейса",         col = {0.30, 0.72, 0.98} },
            { icon = "ROTATE",        title = "Быстрая установка",          desc = "Обновление скачается и перезагрузится за пару секунд",      col = {0.95, 0.72, 0.15} }
        }
        local idl = imgui.GetWindowDrawList()
        local ibp = imgui.GetWindowPos()
        for idx, row in ipairs(infoRows) do
            local ry = 12 + (idx - 1) * 48
            drawIconBadge(idl, imgui.ImVec2(ibp.x + 28, ibp.y + ry + 18), 13, getFaIcon(row.icon), row.col[1], row.col[2], row.col[3])
            imgui.SetCursorPos(imgui.ImVec2(52, ry + 2))
            imgui.Text("%s", u8(row.title))
            imgui.SetCursorPos(imgui.ImVec2(52, ry + 20))
            imgui.TextDisabled("%s", u8(row.desc))
        end
        imgui.EndChild()

        imgui.SetCursorPos(imgui.ImVec2(16, 248))
        imgui.TextDisabled("%s", u8(updateStatusText))

        local btnW = (pw - 42) / 2
        imgui.SetCursorPos(imgui.ImVec2(16, 274))
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.28))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0))
        if imgui.Button(getFaIcon("DOWNLOAD") .. u8"  Обновить сейчас", imgui.ImVec2(btnW, 34)) then
            downloadUpdate(updateAvailable)
        end
        imgui.PopStyleColor(2)

        imgui.SameLine(0, 10)
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.14, 0.14, 0.16, 1.0))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.75, 0.77, 0.80, 1.0))
        if imgui.Button(u8"Продолжить на старом", imgui.ImVec2(btnW, 34)) then
            showUpdatePrompt[0] = false
        end
        imgui.PopStyleColor(2)

        imgui.End()
    end
    imgui.PopStyleColor(2)
    if profilePopupOpen and showWindow[0] then
        local pw, ph = 275, 310
        local px = mainWinPos.x + mainWinSize.x + 8
        local sw = getScreenResolution()
        if px + pw > sw then px = mainWinPos.x - pw - 8 end
        imgui.SetNextWindowPos(imgui.ImVec2(px, mainWinPos.y), imgui.Cond.Always)
        imgui.SetNextWindowSize(imgui.ImVec2(pw, ph), imgui.Cond.Always)
        local pfFlags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings
        imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 12.0)
        imgui.PushStyleColor(imgui.Col.WindowBg, imgui.ImVec4(0.075, 0.078, 0.088, 0.98))
        imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 0.50))
        if imgui.Begin("ArzProfileCard", nil, pfFlags) then
            local pdl = imgui.GetWindowDrawList()
            local ppos = imgui.GetWindowPos()
            if imgui.IsMouseClicked(0) and not avatarHoveredGlobal and not imgui.IsMouseHoveringRect(ppos, imgui.ImVec2(ppos.x + pw, ppos.y + ph), false) then
                profilePopupOpen = false
            end

            local _, ppid = sampGetPlayerIdByCharHandle(PLAYER_PED)
            local nick = (ppid and sampGetPlayerNickname(ppid)) or "Игрок"
            local okSrv, srvName = pcall(sampGetCurrentServerName)
            if not okSrv or not srvName then srvName = "Arizona RP" end
            if #srvName > 24 then srvName = srvName:sub(1, 22) .. ".." end

            drawIconBadge(pdl, imgui.ImVec2(ppos.x + 36, ppos.y + 36), 20, getFaIcon("USER"), colAccent[0], colAccent[1], colAccent[2])
            pdl:AddCircleFilled(imgui.ImVec2(ppos.x + 50, ppos.y + 50), 5.5, 0xFF2ED573, 16)
            imgui.SetCursorPos(imgui.ImVec2(68, 18))
            imgui.Text("%s", u8(nick))
            imgui.SetCursorPos(imgui.ImVec2(68, 38))
            imgui.TextDisabled("%s", u8(srvName))

            imgui.SetCursorPosY(68)
            imgui.Separator()

            local totM = (cfg.stats and cfg.stats.totalMoney) or 0
            local totA = (cfg.stats and cfg.stats.totalAZ) or 0
            local totOps = (cfg.stats and cfg.stats.totalOps) or 0
            local dCnt, dDone, dPct = getPeriodStats("day")

            imgui.SetCursorPos(imgui.ImVec2(14, 78))
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.10, 0.105, 0.115, 1.0))
            imgui.BeginChild("ProfStatsBox", imgui.ImVec2(pw - 28, 96), true)
            imgui.PopStyleColor()
            imgui.SetCursorPos(imgui.ImVec2(12, 10))
            imgui.TextDisabled(u8"За всё время:")
            imgui.SetCursorPos(imgui.ImVec2(12, 28))
            imgui.TextColored(imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], 1.0), "%s", formatMoneyStr(totM))
            imgui.SetCursorPos(imgui.ImVec2(12, 48))
            imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", formatNumber(totA) .. " AZ")
            imgui.SetCursorPos(imgui.ImVec2(12, 68))
            imgui.TextDisabled("%s", u8("Всего операций: x" .. formatNumber(totOps)))
            imgui.EndChild()

            imgui.SetCursorPos(imgui.ImVec2(14, 182))
            imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0.10, 0.105, 0.115, 1.0))
            imgui.BeginChild("ProfDayGoal", imgui.ImVec2(pw - 28, 56), true)
            imgui.PopStyleColor()
            imgui.SetCursorPos(imgui.ImVec2(12, 8))
            imgui.Text("%s", u8(string.format("Цели на день: %d / %d", dDone, dCnt)))
            local gdp = imgui.GetCursorScreenPos()
            drawGradientBar(imgui.GetWindowDrawList(), imgui.ImVec2(gdp.x + 12, gdp.y + 4), pw - 52, 7, dPct, getAccentU32(0.95), 0xFF38BDF8)
            imgui.EndChild()

            imgui.SetCursorPos(imgui.ImVec2(14, 248))
            local btn3W = (pw - 40) / 3
            if imgui.Button(u8"Цели", imgui.ImVec2(btn3W, 28)) then currentTab = 1; profilePopupOpen = false end
            imgui.SameLine(0, 6)
            if imgui.Button(u8"Статистика", imgui.ImVec2(btn3W, 28)) then currentTab = 6; statsAnimProgress = 0.0; profilePopupOpen = false end
            imgui.SameLine(0, 6)
            if imgui.Button("Telegram", imgui.ImVec2(btn3W, 28)) then currentTab = 7; settingsSubTab = 2; profilePopupOpen = false end

            imgui.SetCursorPos(imgui.ImVec2(14, 282))
            imgui.TextDisabled("%s", u8("Версия: v" .. SCRIPT_VERSION .. " | Хоткей: " .. ((cfg.ui.hotkeyAlt ~= false and "Alt+" or "") .. getKeyNameSafe(cfg.ui.hotkeyKey or 0x47))))
            imgui.End()
        end
        imgui.PopStyleColor(2)
        imgui.PopStyleVar()
    end
    imgui.PopStyleVar()
end)

imgui.OnFrame(function() return cfg.ui and cfg.ui.hudEnabled and not isPauseMenuActive() end, function()
    local hStyle = cfg.ui.hudStyle or 1
    local hw = (hStyle == 2) and 380 or (cfg.ui.hudWidth or 320)
    local hAlpha = (hStyle == 3) and 0.0 or (cfg.ui.hudAlpha or 0.92)
    local hBorderA = (hStyle == 3) and 0.0 or 0.40
    local flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.AlwaysAutoResize
    if cfg.ui.hudLocked then flags = flags + imgui.WindowFlags.NoMove end

    imgui.SetNextWindowPos(imgui.ImVec2(cfg.ui.hudX or 30, cfg.ui.hudY or 350), imgui.Cond.FirstUseEver)
    imgui.SetNextWindowSize(imgui.ImVec2(hw, 0), imgui.Cond.Always)
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 8.0)
    imgui.PushStyleColor(imgui.Col.WindowBg, imgui.ImVec4(0.065, 0.068, 0.075, hAlpha))
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(colAccent[0], colAccent[1], colAccent[2], hBorderA))
    if imgui.Begin("ArzGoalHUD", nil, flags) then
        local pos = imgui.GetWindowPos()
        if not cfg.ui.hudLocked and (pos.x ~= cfg.ui.hudX or pos.y ~= cfg.ui.hudY) then
            cfg.ui.hudX = pos.x; cfg.ui.hudY = pos.y
        end

        local dl = imgui.GetWindowDrawList()
        local wp = imgui.GetWindowPos()
        local ar, ag, ab = getEffectiveAccent()

        if hStyle == 2 then
            drawIconBadge(dl, imgui.ImVec2(wp.x + 20, wp.y + 18), 10, getFaIcon("COINS"), ar, ag, ab)
            local pdStr = getPayDayTimer()
            local sesTxt = (cfg.ui.showPdTimer ~= false and ("PD " .. pdStr .. "  |  ") or "") .. "+" .. formatMoneyStr(sessionIncome) .. "  |  +" .. formatNumber(sessionAZ) .. " AZ"
            imgui.SetCursorPos(imgui.ImVec2(38, 11))
            imgui.TextColored(imgui.ImVec4(ar, ag, ab, 1.0), "%s", sesTxt)
            imgui.Dummy(imgui.ImVec2(0, 4))
        else
            if hStyle == 1 then
                drawIconBadge(dl, imgui.ImVec2(wp.x + 22, wp.y + 20), 11, getFaIcon("COINS"), ar, ag, ab)
                imgui.SetCursorPos(imgui.ImVec2(40, 12))
            else
                imgui.SetCursorPos(imgui.ImVec2(12, 10))
            end

            if cfg.ui.showPdTimer ~= false then
                local pdStr, pdRem = getPayDayTimer()
                local pdCol = pdRem <= 120 and imgui.ImVec4(0.98, 0.75, 0.15, 1.0) or imgui.ImVec4(0.40, 0.68, 0.98, 1.0)
                imgui.TextColored(pdCol, "%s", "PD " .. pdStr)
            else
                imgui.Text(u8"Сессия:")
            end

            local hudSesTxt = "+" .. formatMoneyStr(sessionIncome) .. " | +" .. formatNumber(sessionAZ) .. " AZ"
            imgui.SameLine(hw - 12 - imgui.CalcTextSize(hudSesTxt).x)
            imgui.TextColored(imgui.ImVec4(ar, ag, ab, 1.0), "%s", hudSesTxt)

            if hStyle == 1 then
                imgui.SetCursorPosY(38)
                imgui.Separator()
            else
                imgui.Dummy(imgui.ImVec2(0, 2))
            end
            imgui.Dummy(imgui.ImVec2(0, 2))

            local shown = 0
            local bw = hw - 24
            for _, g in ipairs(cfg.goals) do
                if g.inOverlay == true then
                    local pct = g.target > 0 and math.min(100, (g.current / g.target) * 100) or 0
                    local unit = g.type == "auto" and "$" or (g.type == "az" and " AZ" or "")
                    local titleStr = g.title
                    if #titleStr > 24 then titleStr = titleStr:sub(1, 22) .. ".." end
                    local pctStr = string.format("%.0f%%", pct)
                    local pctCol = pct >= 100 and imgui.ImVec4(0.18, 0.84, 0.45, 1.0) or imgui.ImVec4(ar, ag, ab, 1.0)

                    imgui.SetCursorPosX(12)
                    imgui.Text(u8(titleStr))
                    imgui.SameLine(hw - 12 - imgui.CalcTextSize(pctStr).x)
                    imgui.TextColored(pctCol, "%s", pctStr)

                    imgui.SetCursorPosX(12)
                    local bp = imgui.GetCursorScreenPos()
                    drawGradientBar(dl, bp, bw, 5, pct, pct >= 100 and 0xFF10B981 or getAccentU32(0.95), pct >= 100 and 0xFF34D399 or 0xFF38BDF8)
                    imgui.Dummy(imgui.ImVec2(bw, 6))

                    imgui.SetCursorPosX(12)
                    imgui.TextDisabled("%s", string.format("%s / %s%s", formatNumber(g.current), formatNumber(g.target), unit))
                    if (g.pendingDeposit or 0) > 0 then
                        local accStr = getGoalAccountsStr(g) or "счёт"
                        imgui.SetCursorPosX(12)
                        imgui.TextColored(imgui.ImVec4(0.95, 0.72, 0.15, 1.0), "%s", u8(string.format("Пополнить %s: %s$", accStr, formatNumber(g.pendingDeposit))))
                    end
                    imgui.Dummy(imgui.ImVec2(0, 4))
                    shown = shown + 1
                end
            end
            if shown == 0 then
                imgui.SetCursorPosX(12)
                imgui.TextDisabled(u8"Закрепите цели кнопкой глаза в /tck")
            end
        end
        imgui.Dummy(imgui.ImVec2(0, 4))
        imgui.End()
    end
    imgui.PopStyleColor(2)
    imgui.PopStyleVar()
end).HideCursor = true

function main()
    while not isSampAvailable() do wait(100) end
    loadConfig()
    loadPricesCache()
    fetchRemotePrices()
    if cfg.autoUpdate ~= false then checkForUpdates(false) end
    checkAutoReset()
    sampRegisterChatCommand("tck", function()
        showWindow[0] = not showWindow[0]
    end)
    sampAddChatMessage("{1AE591}[ArzGoalTracker]{FFFFFF} Скрипт загружен! Команда: {1AE591}/tck", -1)
    while true do
        wait(0)
        if waitingForHotkey then
            for vk = 0x08, 0xFE do
                if vk ~= 0x10 and vk ~= 0x11 and vk ~= 0x12 and vk ~= 0xA4 and vk ~= 0xA5 and isKeyJustPressed(vk) then
                    cfg.ui.hotkeyKey = vk
                    waitingForHotkey = false
                    saveConfig()
                    break
                end
            end
        elseif cfg.ui and cfg.ui.hotkeyEnabled ~= false then
            local hk = cfg.ui.hotkeyKey or 0x47
            local altOk = (cfg.ui.hotkeyAlt == false) or isKeyDown(0x12)
            if altOk and isKeyJustPressed(hk) and not sampIsChatInputActive() and not isSampfuncsConsoleActive() then
                showWindow[0] = not showWindow[0]
            end
        end
    end
end

function onScriptTerminate(script, quitGame)
    if script == thisScript() then
        saveConfig()
    end
end

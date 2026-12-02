-- =====================================================================
-- PHUOCTHOPC AUTO ROLL & CONFIG SYSTEM - V1.0
-- =====================================================================

local VALID_KEYS = {
    ["PHUOCTHO-2026"] = true,
    ["VIP-KEY-01"] = true,
}

local GET_KEY_LINK = "https://example.com/get-key" -- Thay bằng link lấy key của bạn

-- Kiểm tra Key từ getgenv().ACTIVE_KEY
local function validateKey()
    local rawKey = getgenv().ACTIVE_KEY
    if type(rawKey) ~= "string" then
        return false
    end
    local cleanKey = rawKey:match("^%s*(.-)%s*$")
    return VALID_KEYS[cleanKey] == true
end

if not validateKey() then
    warn("❌ [PhuocTho System] Key không hợp lệ hoặc chưa nhập!")
    warn("👉 Lấy key tại: " .. GET_KEY_LINK)
    if setclipboard then
        pcall(function()
            setclipboard(GET_KEY_LINK)
        end)
    end
    return
end

-- Khởi tạo cấu hình mặc định nếu người dùng truyền thiếu trường
local defaultConfig = {
    spinMode = "style",
    wantedStyles = { "Akuto" },
    wantedAbilities = { "Curve Spike" },
    selectedSlot = 3,
    luckySpins = false,
    normalSpins = true,
    maxSpins = 10,
    rollDelay = 0.02,
    autoSpinActive = true,
    freezeCharacter = false,
    autoLockOnTarget = true,
    webhookEnabled = false,
    webhookUrl = ""
}

getgenv().RollConfig = getgenv().RollConfig or {}
for k, v in pairs(defaultConfig) do
    if getgenv().RollConfig[k] == nil then
        getgenv().RollConfig[k] = v
    end
end

local cfg = getgenv().RollConfig

-- =====================================================================
-- GIAO DIỆN QUẢN LÝ & TRẠNG THÁI (RAYFIELD)
-- =====================================================================
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

local spinCount = 0
local lockedFound = false

local function isWantedResult(resultName, list)
    if type(resultName) ~= "string" or type(list) ~= "table" then
        return false
    end
    local target = resultName:lower()
    for _, item in ipairs(list) do
        if tostring(item):lower() == target then
            return true
        end
    end
    return false
end

local function sendWebhook(title, description)
    if not cfg.webhookEnabled or type(cfg.webhookUrl) ~= "string" or cfg.webhookUrl == "" then
        return
    end
    local req = request or http_request or (syn and syn.request)
    if not req then return end

    pcall(function()
        req({
            Url = cfg.webhookUrl,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = HttpService:JSONEncode({
                embeds = {{
                    title = title,
                    description = description,
                    color = 65280
                }}
            })
        })
    end)
end

local function setCharacterFreeze(state)
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        hrp.Anchored = state
    end
end

local Window = Rayfield:CreateWindow({
    Name = "PHUOCTHOPC ROLL SYSTEM",
    LoadingTitle = "PhuocThoPC Auto Roll",
    LoadingSubtitle = "Key Verified • Slot " .. tostring(cfg.selectedSlot),
    ConfigurationSaving = { Enabled = false },
    KeySystem = false
})

local TabMain = Window:CreateTab("🎲 Auto Roll", 4483362458)
local TabConfig = Window:CreateTab("⚙️ Config", 4483362458)

TabMain:CreateToggle({
    Name = "Bật Auto Spin",
    CurrentValue = cfg.autoSpinActive,
    Callback = function(v)
        cfg.autoSpinActive = v
        if v then
            lockedFound = false
            spinCount = 0
        end
    end,
})

TabMain:CreateDropdown({
    Name = "Chế độ quay (Spin Mode)",
    Options = { "style", "ability" },
    CurrentOption = { cfg.spinMode },
    MultipleOptions = false,
    Callback = function(opt)
        cfg.spinMode = type(opt) == "table" and opt[1] or opt
    end,
})

TabMain:CreateSlider({
    Name = "Slot được chọn",
    Range = { 1, 6 },
    Increment = 1,
    CurrentValue = cfg.selectedSlot,
    Callback = function(v)
        cfg.selectedSlot = v
    end,
})

TabMain:CreateSlider({
    Name = "Số lượt quay tối đa (Max Spins)",
    Range = { 1, 500 },
    Increment = 1,
    CurrentValue = cfg.maxSpins,
    Callback = function(v)
        cfg.maxSpins = v
    end,
})

TabConfig:CreateToggle({
    Name = "Dùng Normal Spins",
    CurrentValue = cfg.normalSpins,
    Callback = function(v) cfg.normalSpins = v end,
})

TabConfig:CreateToggle({
    Name = "Dùng Lucky Spins",
    CurrentValue = cfg.luckySpins,
    Callback = function(v) cfg.luckySpins = v end,
})

TabConfig:CreateToggle({
    Name = "Tự khóa khi trúng mục tiêu",
    CurrentValue = cfg.autoLockOnTarget,
    Callback = function(v) cfg.autoLockOnTarget = v end,
})

TabConfig:CreateToggle({
    Name = "Đóng băng nhân vật khi quay",
    CurrentValue = cfg.freezeCharacter,
    Callback = function(v)
        cfg.freezeCharacter = v
        setCharacterFreeze(v)
    end,
})

-- =====================================================================
-- VÒNG LẶP XỬ LÝ QUAY (GẮN REMOTE CỦA GAME TẠI ĐÂY)
-- =====================================================================
task.spawn(function()
    while task.wait(math.max(cfg.rollDelay, 0.02)) do
        if cfg.autoSpinActive and not lockedFound then
            if spinCount >= cfg.maxSpins then
                cfg.autoSpinActive = false
                setCharacterFreeze(false)
                Rayfield:Notify({
                    Title = "Hoàn tất",
                    Content = "Đã đạt giới hạn " .. tostring(cfg.maxSpins) .. " lượt quay.",
                    Duration = 3
                })
                continue
            end

            if cfg.freezeCharacter then
                setCharacterFreeze(true)
            end

            spinCount += 1

            -- [THAY ĐOẠN NÀY BẰNG REMOTE QUAY CỦA GAME BẠN ĐANG CHƠI]
            -- Ví dụ:
            -- local rolledResult = ReplicatedStorage.Remotes.Spin:InvokeServer(cfg.spinMode, cfg.selectedSlot, cfg.luckySpins)
            local rolledResult = nil

            if rolledResult then
                local targetList = (cfg.spinMode == "style") and cfg.wantedStyles or cfg.wantedAbilities
                if isWantedResult(rolledResult, targetList) then
                    if cfg.autoLockOnTarget then
                        lockedFound = true
                        cfg.autoSpinActive = false
                        setCharacterFreeze(false)
                    end
                    Rayfield:Notify({
                        Title = "TRÚNG MỤC TIÊU!",
                        Content = "Đã quay ra: " .. tostring(rolledResult),
                        Duration = 5
                    })
                    sendWebhook("Trúng mục tiêu!", "Player: " .. player.Name .. " | Kết quả: " .. tostring(rolledResult))
                end
            end
        else
            if not cfg.autoSpinActive then
                setCharacterFreeze(false)
            end
        end
    end
end)

Rayfield:Notify({
    Title = "PHUOCTHOPC SYSTEM",
    Content = "Key hợp lệ! Đã tải cấu hình thành công.",
    Duration = 3
})

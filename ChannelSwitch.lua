-- Built-in channels, in the order Tab cycles through them. Edit freely.
-- After these come your numbered channels (General, Trade, ...) and then
-- the people you've whispered this session (character and Battle.net whispers).
local ORDER = { "SAY", "PARTY", "RAID", "INSTANCE_CHAT", "GUILD", "YELL" }

-- How many recent whisper targets to keep (this session only, never saved).
local MAX_TELLS = 10

-- Set to true to print what the addon is doing (for troubleshooting).
local DEBUG = false

local HOME = (Enum and Enum.PartyCategory and Enum.PartyCategory.Home)
    or LE_PARTY_CATEGORY_HOME
local INSTANCE = (Enum and Enum.PartyCategory and Enum.PartyCategory.Instance)
    or LE_PARTY_CATEGORY_INSTANCE

local function Debug(msg)
    if DEBUG then
        print("|cff33ff99ChannelSwitch debug:|r " .. msg)
    end
end

---------------------------------------------------------------------
-- Recent whisper targets (session only)
---------------------------------------------------------------------

-- Each entry: { name = "...", kind = "WHISPER" or "BN_WHISPER" }, most recent first.
local tells = {}

local function IsUsable(name)
    -- Names can be hidden from addons in some situations; skip those.
    if issecretvalue and issecretvalue(name) then return false end
    return type(name) == "string" and name ~= ""
end

local function IsWhisperType(chatType)
    return chatType == "WHISPER" or chatType == "BN_WHISPER"
end

-- Blizzard may pass "WHISPER_INFORM" etc.; boil it down to our two kinds.
local function KindOf(chatType)
    if IsUsable(chatType) and chatType:find("BN", 1, true) then
        return "BN_WHISPER"
    end
    return "WHISPER"
end

local function Key(kind, name)
    if kind == "WHISPER" and Ambiguate then
        name = Ambiguate(name, "none")
    end
    return kind .. ":" .. name:lower()
end

local function FindTell(key)
    for i, entry in ipairs(tells) do
        if entry.key == key then return i end
    end
    return nil
end

local function TrimTells()
    while #tells > MAX_TELLS do
        table.remove(tells)
    end
end

-- A whisper was sent or received: move that person to the front.
local function TouchTell(name, kind, source)
    if not IsUsable(name) then
        Debug("whisper name not usable from " .. source .. " (hidden or empty)")
        return
    end
    local key = Key(kind, name)
    local i = FindTell(key)
    if i then table.remove(tells, i) end
    table.insert(tells, 1, { name = name, kind = kind, key = key })
    TrimTells()
    Debug("remembered " .. name .. " (" .. kind .. ") via " .. source
        .. ", " .. #tells .. " saved")
end

-- Just make sure the person is in the list, without reordering.
local function AddTell(name, kind, source)
    if MAX_TELLS < 1 or not IsUsable(name) then return end
    local key = Key(kind, name)
    if FindTell(key) then return end
    while #tells >= MAX_TELLS do
        table.remove(tells)
    end
    tells[#tells + 1] = { name = name, kind = kind, key = key }
    Debug("remembered " .. name .. " (" .. kind .. ") via " .. source
        .. ", " .. #tells .. " saved")
end

-- Way 1: character whisper events. (Battle.net whisper events carry
-- scrambled names, so those are caught by the hooks below instead.)
local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_WHISPER")        -- someone whispered you
events:RegisterEvent("CHAT_MSG_WHISPER_INFORM") -- you whispered someone
events:RegisterEvent("PLAYER_LOGIN")
local hookedLastTell, hookedHeader = "no", "no"
events:SetScript("OnEvent", function(_, event, _, name)
    if event == "PLAYER_LOGIN" then
        Debug("loaded. hooks: last whisper target=" .. hookedLastTell
            .. ", chat header=" .. hookedHeader)
        return
    end
    TouchTell(name, "WHISPER", event)
end)

-- Way 2: Blizzard's own "last whisper target" function. Newer game versions
-- (retail) keep it in ChatFrameUtil; older ones have ChatEdit_SetLastTellTarget.
local function OnLastTell(target, chatType)
    TouchTell(target, KindOf(chatType), "SetLastTellTarget")
end
if ChatFrameUtil and ChatFrameUtil.SetLastTellTarget then
    hooksecurefunc(ChatFrameUtil, "SetLastTellTarget", OnLastTell)
    hookedLastTell = "ChatFrameUtil"
elseif ChatEdit_SetLastTellTarget then
    hooksecurefunc("ChatEdit_SetLastTellTarget", OnLastTell)
    hookedLastTell = "ChatEdit"
end

-- Way 3: whenever the chat box shows a whisper (/w name, /r, clicking a name).
local function OnHeader(editBox)
    if not (editBox and editBox.GetAttribute) then return end
    local chatType = editBox:GetAttribute("chatType")
    if IsWhisperType(chatType) then
        AddTell(editBox:GetAttribute("tellTarget"), chatType, "UpdateHeader")
    end
end
if ChatFrameEditBoxMixin and ChatFrameEditBoxMixin.UpdateHeader then
    -- Newer versions: each chat box has its own UpdateHeader. Listen on the
    -- chat boxes that exist now, and on the template so ones opened later
    -- (like whisper tabs) are covered too.
    hooksecurefunc(ChatFrameEditBoxMixin, "UpdateHeader", OnHeader)
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local editBox = _G["ChatFrame" .. i .. "EditBox"]
        if editBox and rawget(editBox, "UpdateHeader") then
            hooksecurefunc(editBox, "UpdateHeader", OnHeader)
        end
    end
    hookedHeader = "chat boxes"
elseif ChatEdit_UpdateHeader then
    hooksecurefunc("ChatEdit_UpdateHeader", OnHeader)
    hookedHeader = "ChatEdit"
end

-- Redraws the chat box's "Say:" / "[2. Trade]:" label after a switch.
local function RefreshHeader(editBox)
    if editBox.UpdateHeader then
        editBox:UpdateHeader()
    elseif ChatEdit_UpdateHeader then
        ChatEdit_UpdateHeader(editBox)
    end
end

---------------------------------------------------------------------
-- Channels
---------------------------------------------------------------------

local function IsAvailable(chatType)
    if chatType == "PARTY" then
        return IsInGroup(HOME) and not IsInRaid(HOME)
    elseif chatType == "RAID" then
        return IsInRaid(HOME)
    elseif chatType == "INSTANCE_CHAT" then
        return INSTANCE ~= nil and IsInGroup(INSTANCE)
    elseif chatType == "GUILD" then
        return IsInGuild()
    end
    return true -- SAY, YELL
end

local function CompareChannelId(a, b)
    return a.id < b.id
end

-- Channels you have joined: General, Trade, LocalDefense, etc.
-- GetChannelList returns id, name, disabled repeated for each channel.
local function GetJoinedChannels()
    local info = { GetChannelList() }
    local channels = {}
    local i = 1
    while info[i] do
        local step = (type(info[i + 2]) == "boolean") and 3 or 2
        channels[#channels + 1] = {
            id = info[i],
            name = info[i + 1],
            disabled = (step == 3) and info[i + 2] or false,
        }
        i = i + step
    end
    table.sort(channels, CompareChannelId)
    return channels
end

-- Is this channel ticked in the chat window's settings?
-- Channel names carry a zone suffix ("Trade - City"), so compare exact or " - " prefix.
local function IsChannelShown(chatFrame, name)
    if type(name) ~= "string" or name == "" then return false end
    local shown = chatFrame and chatFrame.channelList
    if not shown then return true end -- can't tell, so assume yes
    local upperName = name:upper()
    for _, value in pairs(shown) do
        if type(value) == "string" and value ~= "" then
            local upperVal = value:upper()
            if upperName == upperVal or upperName:sub(1, #upperVal + 3) == upperVal .. " - " then
                return true
            end
        end
    end
    return false
end

-- Everything Tab can land on right now, in order.
local function BuildList(chatFrame)
    local list = {}
    for _, chatType in ipairs(ORDER) do
        if IsAvailable(chatType) then
            list[#list + 1] = { chatType = chatType }
        end
    end
    for _, channel in ipairs(GetJoinedChannels()) do
        if not channel.disabled and IsChannelShown(chatFrame, channel.name) then
            list[#list + 1] = { chatType = "CHANNEL", target = channel.id }
        end
    end
    for _, tell in ipairs(tells) do
        list[#list + 1] = { chatType = tell.kind, target = tell.name, key = tell.key }
    end
    return list
end

local function IndexOf(list, chatType, channelTarget, tellTarget)
    local tellKey = (IsWhisperType(chatType) and IsUsable(tellTarget)) and Key(chatType, tellTarget) or nil
    for i, entry in ipairs(list) do
        if entry.chatType == chatType then
            if chatType == "CHANNEL" then
                if entry.target == channelTarget then return i end
            elseif IsWhisperType(chatType) then
                if tellKey and entry.key == tellKey then
                    return i
                end
            else
                return i
            end
        end
    end
    return 0
end

-- Blizzard calls this from the edit box's Tab handler; returning true
-- tells it we handled the keypress.
local previousCustomTabPressed = ChatEdit_CustomTabPressed
function ChatEdit_CustomTabPressed(editBox)
    local chatType = editBox:GetAttribute("chatType")
    local text = editBox:GetText()

    -- Leave slash-command autocomplete alone.
    if text:sub(1, 1) == "/" then
        if previousCustomTabPressed then return previousCustomTabPressed(editBox) end
        return false
    end

    -- If you're already whispering someone (say, via /w), remember them.
    local tellTarget = editBox:GetAttribute("tellTarget")
    if IsWhisperType(chatType) then
        AddTell(tellTarget, chatType, "Tab")
    end

    local chatFrame = editBox.chatFrame or DEFAULT_CHAT_FRAME
    local list = BuildList(chatFrame)
    local n = #list

    Debug("Tab: chatType=" .. tostring(chatType)
        .. ", whisper target=" .. (IsUsable(tellTarget) and tellTarget or "none/hidden")
        .. ", " .. n .. " in cycle, " .. #tells .. " whispers saved")

    if n == 0 then return true end

    local channelTarget = tonumber(editBox:GetAttribute("channelTarget"))
    local step = IsShiftKeyDown() and -1 or 1
    local index = IndexOf(list, chatType, channelTarget, tellTarget)
    if n == 1 and index == 1 then return true end
    if index == 0 then
        -- Not in the list: start from an end.
        index = (step > 0) and 0 or (n + 1)
    end
    local nextEntry = list[((index - 1 + step) % n) + 1]

    local cursor = editBox:GetCursorPosition()

    editBox:SetAttribute("chatType", nextEntry.chatType)
    if nextEntry.chatType == "CHANNEL" then
        editBox:SetAttribute("channelTarget", nextEntry.target)
    elseif IsWhisperType(nextEntry.chatType) then
        editBox:SetAttribute("tellTarget", nextEntry.target)
    end
    RefreshHeader(editBox)

    -- Safety net: make sure whatever was typed is still there.
    if editBox:GetText() ~= text then
        editBox:SetText(text)
        editBox:SetCursorPosition(cursor)
    end
    return true
end

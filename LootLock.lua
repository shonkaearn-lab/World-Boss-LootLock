-- LootLock: World Boss Lockout panel for TurtleCalendar
-- Hooks into TurtleCalendar's UI and event system non-destructively.
-- Load order: after TurtleCalendar (enforced via ## Dependencies in .toc)

-- ============================================================
-- SAVED VARIABLES
-- LootLock_Data stores { lockTime = <unix timestamp> } per boss key.
-- Declared in .toc — do NOT assign it here.
-- ============================================================

local LOCK_FRAGMENT = "locked out from receiving loot from"

local BOSSES = {
    { key = "Azuregos",         name = "Azuregos",          tag = "Azuregos",          respawn = "72-160 hrs" },
    { key = "DarkReaver",       name = "Dark Reaver",       tag = "Dark Reaver",       respawn = "92-113 hrs" },
    { key = "NerubianOverseer", name = "Nerubian Overseer", tag = "Nerubian Overseer", respawn = "92-179 hrs" },
    { key = "Concavius",        name = "Concavius",         tag = "Concavius",         respawn = "68-123 hrs" },
    { key = "Ostarius",         name = "Ostarius",          tag = "Ostarius",          respawn = "14 days" },
    { key = "Kazzak",           name = "Kazzak",            tag = "Kazzak",            respawn = "72-163 hrs" },
    { key = "Ysondre",          name = "Ysondre",           tag = "Ysondre",           respawn = "72-144 hrs" },
    { key = "Taerar",           name = "Taerar",            tag = "Taerar",            respawn = "72-144 hrs" },
    { key = "Emeriss",          name = "Emeriss",           tag = "Emeriss",           respawn = "72-144 hrs" },
    { key = "Lethon",           name = "Lethon",            tag = "Lethon",            respawn = "72-144 hrs" },
    { key = "Moo",              name = "Moo",               tag = "Moo",               respawn = "107-158 hrs" },
}

local BOX_HEIGHT = 30

-- ============================================================
-- TIME HELPERS
-- ============================================================

local WEEK       = 7 * 24 * 3600
local WED_OFFSET = 6 * 24 * 3600  -- epoch was Thursday; Wednesday is 6 days later in cycle

local function GetLastReset()
    local t = time()
    local sinceWed = math.mod( t, WEEK ) - WED_OFFSET
    if sinceWed < 0 then sinceWed = sinceWed + WEEK end
    return t - sinceWed
end

local function GetNextReset()
    return GetLastReset() + WEEK
end

local function FormatCountdown( s )
    if s <= 0 then return "now" end
    local d = math.floor( s / 86400 )
    s = s - d * 86400
    local h = math.floor( s / 3600 )
    s = s - h * 3600
    local m = math.floor( s / 60 )
    local sc = s - m * 60
    if d > 0 then
        return string.format( "%dd %02dh %02dm", d, h, m )
    else
        return string.format( "%02dh %02dm %02ds", h, m, sc )
    end
end

-- ============================================================
-- LOCK STATE
-- ============================================================

local function PruneOldLocks()
    if not LootLock_Data then LootLock_Data = {} return end
    local lastReset = GetLastReset()
    for key, data in pairs( LootLock_Data ) do
        if data.lockTime < lastReset then
            LootLock_Data[ key ] = nil
        end
    end
end

local function IsLocked( key )
    if not LootLock_Data then return false end
    return LootLock_Data[ key ] ~= nil
end

local function GetLockTime( key )
    if not LootLock_Data or not LootLock_Data[ key ] then return nil end
    return LootLock_Data[ key ].lockTime
end

local function SetLocked( key, bossName )
    if not LootLock_Data then LootLock_Data = {} end
    LootLock_Data[ key ] = { lockTime = time() }
    TurtleCalendar.info( "Locked to " .. bossName .. " for this week." )
    if TurtleCalendar.popup and TurtleCalendar.popup:IsVisible() then
        LootLock_RefreshBox()
    end
end

-- ============================================================
-- MESSAGE DETECTION
-- ============================================================

local function DetectLock( msg )
    if not msg then return end
    if not string.find( msg, LOCK_FRAGMENT ) then return end
    for _, boss in ipairs( BOSSES ) do
        if string.find( msg, boss.tag ) then
            if not IsLocked( boss.key ) then
                SetLocked( boss.key, boss.name )
            end
            return
        end
    end
end

-- ============================================================
-- UI
-- ============================================================

-- Update countdown text and boss colours
function LootLock_RefreshBox()
    if not LootLock_Data then return end
    local box = TurtleCalendar.boxes and TurtleCalendar.boxes.wblocks
    if not box then return end

    PruneOldLocks()

    -- Countdown on the right
    if box.countdown then
        local remaining = GetNextReset() - time()
        box.countdown:SetText( TurtleCalendar.colors.grey .. "resets " .. "|r" ..
            TurtleCalendar.colors.white .. FormatCountdown( remaining ) .. "|r" )
    end

    -- Boss colours
    for i, boss in ipairs( BOSSES ) do
        local fs = box[ "boss" .. i ]
        if fs then
            if IsLocked( boss.key ) then
                fs:SetText( TurtleCalendar.colors.red .. boss.name .. "|r" )
            else
                fs:SetText( TurtleCalendar.colors.green .. boss.name .. "|r" )
            end
        end
    end
end

local function BuildBox()
    local m = TurtleCalendar
    local content = m.popup and m.popup.content
    if not content then return end
    if m.boxes and m.boxes.wblocks then return end  -- already built

    local box = CreateFrame( "Frame", nil, content )
    box:SetHeight( BOX_HEIGHT )
    box:EnableMouse( true )

    box:SetBackdrop( {
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\AddOns\\TurtleCalendar\\assets\\UI-Border.tga",
        tile     = true,
        edgeSize = 16,
        tileSize = 32,
        insets   = { left = 5, right = 5, top = 5, bottom = 5 }
    } )
    box:SetBackdropColor( 0, 0, 0, 1 )

    -- Left label
    local label = box:CreateFontString( nil, "OVERLAY", "TCFontTiny" )
    label:SetPoint( "Left", box, "Left", 8, 0 )
    label:SetTextColor( 0.8, 0.8, 0.8, 1 )
    label:SetText( "World Boss Locks:" )
    box.label = label

    -- Countdown anchored to far right
    local countdown = box:CreateFontString( nil, "OVERLAY", "TCFontTiny" )
    countdown:SetPoint( "Right", box, "Right", -8, 0 )
    box.countdown = countdown

    -- Boss names chained left-to-right from the label
    -- Each name has an invisible hit region frame for tooltip
    local prev = label
    for i, boss in ipairs( BOSSES ) do
        local sep = box:CreateFontString( nil, "OVERLAY", "TCFontTiny" )
        sep:SetTextColor( 0.4, 0.4, 0.4, 1 )
        sep:SetText( "  |  " )
        sep:SetPoint( "Left", prev, "Right", 0, 0 )

        local fs = box:CreateFontString( nil, "OVERLAY", "TCFontTiny" )
        fs:SetPoint( "Left", sep, "Right", 0, 0 )
        box[ "boss" .. i ] = fs

        -- Hit region sized to match the text, updated in RefreshBox
        local hit = CreateFrame( "Frame", nil, box )
        hit:SetHeight( BOX_HEIGHT )
        hit:SetPoint( "Left",  fs, "Left",  0, 0 )
        hit:SetPoint( "Right", fs, "Right", 0, 0 )
        hit:EnableMouse( true )
        hit.bossIndex = i

        hit:SetScript( "OnEnter", function()
            local b = BOSSES[ this.bossIndex ]
            GameTooltip:SetOwner( this, "ANCHOR_BOTTOM" )
            GameTooltip:SetText( b.name, 1, 1, 1 )

            if IsLocked( b.key ) then
                local lockTime = GetLockTime( b.key )
                local killedStr = lockTime and date( "%d %b, %H:%M", lockTime ) or "unknown time"
                GameTooltip:AddLine( TurtleCalendar.colors.red .. "Locked.|r", 1, 1, 1 )
                GameTooltip:AddLine( "Killed " .. killedStr .. ".", 0.8, 0.8, 0.8 )
            else
                GameTooltip:AddLine( TurtleCalendar.colors.green .. "You can loot this boss.|r", 1, 1, 1 )
            end
            GameTooltip:AddLine( " ", 1, 1, 1 )
            GameTooltip:AddLine( "Natural spawn respawn time: ~" .. b.respawn .. ".", 0.6, 0.6, 0.6 )

            GameTooltip:Show()
        end )

        hit:SetScript( "OnLeave", function()
            GameTooltip:Hide()
        end )

        box[ "hit" .. i ] = hit
        prev = fs
    end

    m.boxes = m.boxes or {}
    m.boxes.wblocks = box

    LootLock_RefreshBox()
end

function LootLock_Reanchor()
    local m = TurtleCalendar
    local box = m.boxes and m.boxes.wblocks
    if not box then return end

    box:ClearAllPoints()
    box:SetPoint( "Right", m.popup.content, "Right", -15, 0 )

    if m.db.show_world_buffs and m.boxes.wbuffs then
        box:SetPoint( "BottomLeft", m.boxes.wbuffs, "TopLeft", 0, 2 )
    else
        box:SetPoint( "TopLeft", m.popup.content, "TopLeft", 0, 0 )
    end
end

-- ============================================================
-- HOOK INTO TURTLECALENDAR
-- ============================================================

local function HookTurtleCalendar()
    local m = TurtleCalendar

    local origChatEvent = m.events.CHAT_MSG_SYSTEM
    m.events.CHAT_MSG_SYSTEM = function()
        if origChatEvent then origChatEvent() end
        DetectLock( arg1 )
    end

    local origRefresh = m.refresh
    m.refresh = function()
        origRefresh()
        LootLock_Reanchor()
        LootLock_RefreshBox()
    end

    local origShow = m.show
    m.show = function()
        origShow()
        BuildBox()
        LootLock_Reanchor()
        LootLock_RefreshBox()
    end

    -- Keep the countdown ticking while the calendar is open
    local origOnUpdate = m.on_update
    m.on_update = function()
        origOnUpdate()
        local box = m.boxes and m.boxes.wblocks
        if box and box.countdown and m.popup and m.popup:IsVisible() then
            local remaining = GetNextReset() - time()
            box.countdown:SetText( TurtleCalendar.colors.grey .. "resets " .. "|r" ..
                TurtleCalendar.colors.white .. FormatCountdown( remaining ) .. "|r" )
        end
    end
end

-- ============================================================
-- INIT
-- ============================================================

local initFrame = CreateFrame( "Frame" )
initFrame:RegisterEvent( "PLAYER_LOGIN" )
initFrame:SetScript( "OnEvent", function()
    if not LootLock_Data then LootLock_Data = {} end
    PruneOldLocks()

    if not TurtleCalendar then
        DEFAULT_CHAT_FRAME:AddMessage( "|cffff4444LootLock|r: TurtleCalendar not found. LootLock requires TurtleCalendar." )
        return
    end

    HookTurtleCalendar()
end )

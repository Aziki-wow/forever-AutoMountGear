-- AutoMountGear (standalone)
-- /amg            open the window (hover a slot to pick an item)
-- /amg minimap    show/hide the minimap button
-- /amg lang en|da switch language (English default, Danish optional)
-- /amg debug      toggle debug messages
-- Mount:    selected items are equipped; what you wore in those slots is remembered.
-- Dismount: the remembered items are equipped again (also on forced dismount).
-- In combat the swap waits until combat ends.
-- While casting (e.g. mining straight from the saddle) the restore waits and retries.

local ADDON = ...
local DEBUG = false

local function msg(text)
  print("|cff55ff55AutoMountGear:|r " .. text)
end
local function dbg(text)
  if DEBUG then msg(text) end
end


---------------------------------------------------------------------------
-- Sprog / Language  (/amg lang en | da)
---------------------------------------------------------------------------
local STRINGS = {
  en = {
    not_in_bags   = "%s is not in your bags",
    could_not     = "could not equip %s (slot %d)",
    no_items      = "no items selected",
    equipping     = "equipping mount gear",
    equipped      = "mount gear equipped",
    restored      = "previous gear restored",
    in_combat     = "in combat, waiting",
    from_bag      = "taking item %d from bag %d:%d -> slot %d",
    move_slot     = "moving item %d from slot %d -> %d",
    picker_empty  = "No matching items in your bags",
    none          = "None",
    none_tip      = "This slot does not change when you mount",
    help          = "Hover a slot to pick an item (or drag one onto it).\nRight-click clears. Slots without a pick are not changed.",
    enabled_cb    = "Enabled",
    enabled       = "enabled",
    disabled      = "disabled",
    mm_left       = "Left-click: open/close window",
    mm_right      = "Right-click: enable/disable",
    mm_drag       = "Drag: move button",
    debug_on      = "debug on",
    debug_off     = "debug off",
    mm_hidden     = "minimap button hidden",
    mm_shown      = "minimap button shown",
    lang_set      = "language set to English (/reload to update the window)",
    drag_here     = "Drag an item here",
    slots = {
      HeadSlot = "Head", NeckSlot = "Neck", ShoulderSlot = "Shoulder", BackSlot = "Back",
      ChestSlot = "Chest", ShirtSlot = "Shirt", TabardSlot = "Tabard", WristSlot = "Wrist",
      HandsSlot = "Hands", WaistSlot = "Waist", LegsSlot = "Legs", FeetSlot = "Feet",
      Finger0Slot = "Ring 1", Finger1Slot = "Ring 2", Trinket0Slot = "Trinket 1",
      Trinket1Slot = "Trinket 2", MainHandSlot = "Main hand", SecondaryHandSlot = "Off hand",
      RangedSlot = "Ranged",
    },
  },
  da = {
    not_in_bags   = "har ikke %s i taskerne",
    could_not     = "kunne ikke tage %s på (slot %d)",
    no_items      = "ingen items valgt",
    equipping     = "tager mount-gear på",
    equipped      = "mount-gear på",
    restored      = "tidligere gear på igen",
    in_combat     = "i combat, venter",
    from_bag      = "tager item %d fra taske %d:%d -> slot %d",
    move_slot     = "flytter item %d fra slot %d -> %d",
    picker_empty  = "Ingen passende items i taskerne",
    none          = "Intet",
    none_tip      = "Slottet skifter ikke ved mount",
    help          = "Hold musen over et slot for at vælge et item (eller træk det hertil).\nHøjreklik fjerner. Slots uden valg skifter ikke ved mount.",
    enabled_cb    = "Slået til",
    enabled       = "slået til",
    disabled      = "slået fra",
    mm_left       = "Venstreklik: åbn/luk vinduet",
    mm_right      = "Højreklik: slå til/fra",
    mm_drag       = "Træk: flyt knappen",
    debug_on      = "debug til",
    debug_off     = "debug fra",
    mm_hidden     = "minimap-knap skjult",
    mm_shown      = "minimap-knap vist",
    lang_set      = "sprog sat til dansk (/reload for at opdatere vinduet)",
    drag_here     = "Træk et item hertil",
    slots = {
      HeadSlot = "Hoved", NeckSlot = "Hals", ShoulderSlot = "Skuldre", BackSlot = "Kappe",
      ChestSlot = "Bryst", ShirtSlot = "Skjorte", TabardSlot = "Tabard", WristSlot = "Håndled",
      HandsSlot = "Hænder", WaistSlot = "Bælte", LegsSlot = "Ben", FeetSlot = "Fødder",
      Finger0Slot = "Ring 1", Finger1Slot = "Ring 2", Trinket0Slot = "Trinket 1",
      Trinket1Slot = "Trinket 2", MainHandSlot = "Main hand", SecondaryHandSlot = "Off hand",
      RangedSlot = "Ranged",
    },
  },
}

local LANG = "en"
local function T(key, ...)
  local t = STRINGS[LANG] or STRINGS.en
  local str = t[key] or STRINGS.en[key] or key
  if select("#", ...) > 0 then return string.format(str, ...) end
  return str
end

---------------------------------------------------------------------------
-- Slots
---------------------------------------------------------------------------
-- Same layout as the in-game character window:
-- left column, right column, weapons at the bottom.
local SLOTS = {
  { key = "HeadSlot",          col = "L", row = 1 },
  { key = "NeckSlot",          col = "L", row = 2 },
  { key = "ShoulderSlot",      col = "L", row = 3 },
  { key = "BackSlot",          col = "L", row = 4 },
  { key = "ChestSlot",         col = "L", row = 5 },
  { key = "ShirtSlot",         col = "L", row = 6 },
  { key = "TabardSlot",        col = "L", row = 7 },
  { key = "WristSlot",         col = "L", row = 8 },
  { key = "HandsSlot",         col = "R", row = 1 },
  { key = "WaistSlot",         col = "R", row = 2 },
  { key = "LegsSlot",          col = "R", row = 3 },
  { key = "FeetSlot",          col = "R", row = 4 },
  { key = "Finger0Slot",       col = "R", row = 5 },
  { key = "Finger1Slot",       col = "R", row = 6 },
  { key = "Trinket0Slot",      col = "R", row = 7 },
  { key = "Trinket1Slot",      col = "R", row = 8 },
  { key = "MainHandSlot",      col = "B", row = 1 },
  { key = "SecondaryHandSlot", col = "B", row = 2 },
  { key = "RangedSlot",        col = "B", row = 3 },
}
for _, s in ipairs(SLOTS) do
  s.id, s.tex = GetInventorySlotInfo(s.key)
end
local function SlotName(s)
  local t = (STRINGS[LANG] or STRINGS.en).slots
  return t[s.key] or STRINGS.en.slots[s.key] or s.key
end

local DB -- set on ADDON_LOADED

local function ItemIcon(id)
  if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
  return GetItemIcon and GetItemIcon(id)
end

---------------------------------------------------------------------------
-- Gear swapping
---------------------------------------------------------------------------
-- Swap via the cursor (same method as ItemRack): pick the item up from the
-- bags and "click" the slot. The old item lands where the new one was.
local function BagSlotCount(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
  if GetContainerNumSlots then return GetContainerNumSlots(bag) end
  return 0
end

local function BagSlotItemID(bag, i)
  if C_Container then
    if C_Container.GetContainerItemID then return C_Container.GetContainerItemID(bag, i) end
    if C_Container.GetContainerItemInfo then
      local info = C_Container.GetContainerItemInfo(bag, i)
      if type(info) == "table" then return info.itemID end
    end
  end
  if GetContainerItemID then return GetContainerItemID(bag, i) end
  if GetContainerItemLink then
    local link = GetContainerItemLink(bag, i)
    return link and tonumber(link:match("item:(%d+)"))
  end
end

local function FindInBags(itemID)
  local numBags = NUM_BAG_SLOTS or 4
  for bag = 0, numBags do
    for i = 1, (BagSlotCount(bag) or 0) do
      if BagSlotItemID(bag, i) == itemID then return bag, i end
    end
  end
end

local function PickupBagItem(bag, i)
  if C_Container and C_Container.PickupContainerItem then
    C_Container.PickupContainerItem(bag, i)
  else
    PickupContainerItem(bag, i)
  end
end

local warned = {} -- slots already reported since the last dismount
local function WarnCouldNot(itemID, slot)
  if warned[slot] then return end
  warned[slot] = true
  msg(T("could_not", GetItemInfo(itemID) or ("item " .. itemID), slot))
end

local function EquipToSlot(itemID, slot)
  if not itemID then return end
  if GetInventoryItemID("player", slot) == itemID then return end
  if CursorHasItem() then ClearCursor() end

  local reported = false
  local bag, i = FindInBags(itemID)
  if bag then
    dbg(T("from_bag", itemID, bag, i, slot))
    PickupBagItem(bag, i)
    PickupInventoryItem(slot)
  else
    -- Maybe it is in another slot (e.g. trinket 1 -> trinket 2)
    for other = 1, 19 do
      if other ~= slot and GetInventoryItemID("player", other) == itemID then
        dbg(T("move_slot", itemID, other, slot))
        PickupInventoryItem(other)
        PickupInventoryItem(slot)
        -- The item that was in `slot` is now on the cursor: put it in the slot
        -- we took from, so both slots swap instead of one ending up empty.
        if CursorHasItem() then PickupInventoryItem(other) end
        break
      end
    end
    if GetInventoryItemID("player", slot) ~= itemID and not CursorHasItem() then
      -- Not in bags (e.g. left in the bank): silently skip, not an error
      reported = true
    end
  end
  if CursorHasItem() then ClearCursor() end

  if reported then return end
  C_Timer.After(0.5, function()
    if GetInventoryItemID("player", slot) ~= itemID then WarnCouldNot(itemID, slot) end
  end)
end

-- Take what is in `slot` off and put it in the first free bag slot. Only if it
-- is still `itemID`, so we never remove something the player changed meanwhile.
local function UnequipToBags(slot, itemID)
  if not itemID or GetInventoryItemID("player", slot) ~= itemID then return end
  if CursorHasItem() then ClearCursor() end
  PickupInventoryItem(slot)
  local numBags = NUM_BAG_SLOTS or 4
  for bag = 0, numBags do
    local n = BagSlotCount(bag)
    for i = 1, (n or 0) do
      local id = BagSlotItemID(bag, i)
      if not id then
        PickupBagItem(bag, i)
        -- A specialised bag can refuse the item; then the cursor keeps it
        if not CursorHasItem() then return end
      end
    end
  end
  -- No room: the item goes back on the character
  if CursorHasItem() then ClearCursor() end
  WarnCouldNot(itemID, slot)
end

local function EquipMountGear()
  if not next(DB.items) then dbg(T("no_items")) return end
  dbg(T("equipping"))
  -- Only remember the first time (e.g. remounting before restore happened)
  if not DB.prev then
    DB.prev = {}
    for slot in pairs(DB.items) do
      DB.prev[slot] = GetInventoryItemID("player", slot) or false
    end
  end
  for slot, id in pairs(DB.items) do
    EquipToSlot(id, slot)
  end
  dbg(T("equipped"))
end

local function IsBusy()
  return (UnitCastingInfo and UnitCastingInfo("player"))
      or (UnitChannelInfo and UnitChannelInfo("player"))
end

local function IsAvailable(itemID)
  if FindInBags(itemID) then return true end
  for slot = 1, 19 do
    if GetInventoryItemID("player", slot) == itemID then return true end
  end
  return false
end

-- True while a slot still holds the mount item although we can take it back off.
-- A slot the player has changed, or an item no longer owned, does not count.
local function RestoreOutstanding()
  for slot, id in pairs(DB.prev) do
    local now = GetInventoryItemID("player", slot)
    if now == DB.items[slot] and now ~= (id or nil) and (not id or IsAvailable(id)) then
      return true
    end
  end
  return false
end

local MAX_TRIES = 10
local tries, lastTry = 0, 0

local function RestoreGear()
  if not DB.prev then return end
  if IsBusy() then return end -- the half-second tick tries again
  tries, lastTry = tries + 1, GetTime()
  for slot, id in pairs(DB.prev) do
    if id then
      EquipToSlot(id, slot)
    else
      -- The slot was empty before mounting: empty it again
      UnequipToBags(slot, DB.items[slot])
    end
  end
  -- Only forget the old gear once it is really back on
  if not RestoreOutstanding() then
    DB.prev = nil
    dbg(T("restored"))
  end
end

---------------------------------------------------------------------------
-- Mount detection
---------------------------------------------------------------------------
local wasMounted = nil
local pending = nil -- true = equip mount gear, false = restore

local function InCombat()
  return InCombatLockdown() or UnitAffectingCombat("player")
end

local function Apply(mounted)
  if not DB.enabled then return end
  if InCombat() then
    pending = mounted
    dbg(T("in_combat"))
    return
  end
  pending = nil
  tries, warned = 0, {}
  if mounted then EquipMountGear() else RestoreGear() end
end

local function Check()
  if not DB then return end
  local m = IsMounted() and true or false
  if wasMounted == nil then
    wasMounted = m
    -- Logged in/reloaded unmounted with remembered gear: restore
    if not m and DB.prev then Apply(false) end
    return
  end
  if m ~= wasMounted then
    wasMounted = m
    Apply(m)
  elseif not m and DB.prev and DB.enabled and pending == nil and not InCombat()
      and tries < MAX_TRIES and GetTime() - lastTry >= 1 then
    -- An earlier restore was postponed or refused: try again
    if RestoreOutstanding() then
      RestoreGear()
    else
      DB.prev = nil
      dbg(T("restored"))
    end
  end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local ui
local buttons = {}

local function HaveItem(id)
  if FindInBags(id) then return true end
  for slot = 1, 19 do
    if GetInventoryItemID("player", slot) == id then return true end
  end
  return false
end

local function Refresh()
  if not ui then return end
  for _, b in ipairs(buttons) do
    local id = DB.items[b.slot.id]
    if id then
      b.icon:SetTexture(ItemIcon(id))
      b.icon:SetDesaturated(false)
      b.icon:SetAlpha(1)
      local name, _, quality = GetItemInfo(id)
      local r, g, bl = 1, 1, 1
      if quality and GetItemQualityColor then r, g, bl = GetItemQualityColor(quality) end
      b.label:SetText(name or ("item " .. id))
      b.label:SetTextColor(r, g, bl)
      if HaveItem(id) then
        b.icon:SetVertexColor(1, 1, 1)
      else
        -- Not in bags or worn: it can't be equipped on mount
        b.icon:SetVertexColor(1, 0.2, 0.2)
        b.label:SetText((name or ("item " .. id)) .. " |cffff5555(not in bags)|r")
      end
    else
      b.icon:SetTexture(b.slot.tex)
      b.icon:SetDesaturated(true)
      b.icon:SetAlpha(0.5)
      b.icon:SetVertexColor(1, 1, 1)
      b.label:SetText(SlotName(b.slot))
      b.label:SetTextColor(0.6, 0.6, 0.6)
    end
  end
  ui.enabled:SetChecked(DB.enabled)
end

local function SetFromCursor(b)
  local kind, id = GetCursorInfo()
  if kind == "item" and id then
    DB.items[b.slot.id] = id
    ClearCursor()
    Refresh()
    return true
  end
end

---------------------------------------------------------------------------
-- Picker: shows every item in your bags (and worn) that fits the slot
---------------------------------------------------------------------------
local FITS = {
  HeadSlot          = { INVTYPE_HEAD = true },
  NeckSlot          = { INVTYPE_NECK = true },
  ShoulderSlot      = { INVTYPE_SHOULDER = true },
  BackSlot          = { INVTYPE_CLOAK = true },
  ChestSlot         = { INVTYPE_CHEST = true, INVTYPE_ROBE = true },
  ShirtSlot         = { INVTYPE_BODY = true },
  TabardSlot        = { INVTYPE_TABARD = true },
  WristSlot         = { INVTYPE_WRIST = true },
  HandsSlot         = { INVTYPE_HAND = true },
  WaistSlot         = { INVTYPE_WAIST = true },
  LegsSlot          = { INVTYPE_LEGS = true },
  FeetSlot          = { INVTYPE_FEET = true },
  Finger0Slot       = { INVTYPE_FINGER = true },
  Finger1Slot       = { INVTYPE_FINGER = true },
  Trinket0Slot      = { INVTYPE_TRINKET = true },
  Trinket1Slot      = { INVTYPE_TRINKET = true },
  MainHandSlot      = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true },
  SecondaryHandSlot = { INVTYPE_WEAPON = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true },
  RangedSlot        = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true },
}

local function EquipLoc(id)
  if C_Item and C_Item.GetItemInfoInstant then
    return select(4, C_Item.GetItemInfoInstant(id))
  end
  if GetItemInfoInstant then
    return select(4, GetItemInfoInstant(id))
  end
  return select(9, GetItemInfo(id))
end

local BagNumSlots, BagItemID = BagSlotCount, BagSlotItemID

local function Candidates(slotInfo)
  local fits = FITS[slotInfo.key] or {}
  local list, seen = {}, {}
  local function add(id)
    if id and not seen[id] then
      local loc = EquipLoc(id)
      if loc and fits[loc] then
        seen[id] = true
        list[#list + 1] = id
      end
    end
  end
  -- What you are wearing (all slots, so both trinkets show up)
  for _, s in ipairs(SLOTS) do
    add(GetInventoryItemID("player", s.id))
  end
  -- Taskerne
  local numBags = NUM_BAG_SLOTS or 4
  for bag = 0, numBags do
    for i = 1, (BagNumSlots(bag) or 0) do
      add(BagItemID(bag, i))
    end
  end
  return list
end

local picker
local PICK_COLS, PICK_SIZE, PICK_GAP = 6, 36, 4

local function BuildPicker()
  picker = CreateFrame("Frame", "AutoMountGearPicker", UIParent, "BasicFrameTemplateWithInset")
  picker:SetFrameStrata("FULLSCREEN_DIALOG")
  picker:EnableMouse(true)
  picker:Hide()
  tinsert(UISpecialFrames, "AutoMountGearPicker")

  picker.title = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if picker.TitleBg then
    picker.title:SetPoint("CENTER", picker.TitleBg, "CENTER", 0, 0)
  else
    picker.title:SetPoint("TOP", 0, -6)
  end

  picker.empty = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  picker.empty:SetPoint("TOPLEFT", 14, -34)
  picker.empty:SetText(T("picker_empty"))

  picker.buttons = {}

  -- Close automatically when the mouse has left both the slot and the picker
  local away = 0
  picker:SetScript("OnUpdate", function(self, dt)
    local overAnchor = self.anchor and self.anchor:IsMouseOver()
    if self:IsMouseOver() or overAnchor then
      away = 0
    else
      away = away + dt
      if away > 0.3 then
        away = 0
        self:Hide()
      end
    end
  end)
end

local function PickerButton(i)
  local b = picker.buttons[i]
  if b then return b end
  b = CreateFrame("Button", nil, picker)
  b:SetSize(PICK_SIZE, PICK_SIZE)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.sel = b:CreateTexture(nil, "OVERLAY")
  b.sel:SetAllPoints()
  b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  b.sel:SetBlendMode("ADD")
  b:SetScript("OnClick", function(self)
    DB.items[picker.slot.id] = self.itemID
    picker:Hide()
    Refresh()
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.itemID then
      GameTooltip:SetHyperlink("item:" .. self.itemID)
    else
      GameTooltip:SetText(T("none"))
      GameTooltip:AddLine(T("none_tip"), 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  picker.buttons[i] = b
  return b
end

local function OpenPicker(anchor)
  if not picker then BuildPicker() end
  local slotInfo = anchor.slot
  picker.slot = slotInfo
  picker.anchor = anchor
  picker.title:SetText(SlotName(slotInfo))

  local list = Candidates(slotInfo)
  -- First button = "None" (clear the slot)
  local entries = { false }
  for _, id in ipairs(list) do entries[#entries + 1] = id end

  for _, b in ipairs(picker.buttons) do b:Hide() end
  local current = DB.items[slotInfo.id]
  for i, id in ipairs(entries) do
    local b = PickerButton(i)
    local col = (i - 1) % PICK_COLS
    local row = math.floor((i - 1) / PICK_COLS)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 12 + col * (PICK_SIZE + PICK_GAP), -32 - row * (PICK_SIZE + PICK_GAP))
    if id then
      b.itemID = id
      b.icon:SetTexture(ItemIcon(id))
      b.icon:SetDesaturated(false)
      b.icon:SetAlpha(1)
    else
      b.itemID = nil
      b.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
      b.icon:SetDesaturated(false)
      b.icon:SetAlpha(1)
    end
    b.sel:SetShown((id or nil) == current)
    b:Show()
  end

  picker.empty:SetShown(#list == 0)
  local cols = math.min(PICK_COLS, #entries)
  local rows = math.ceil(#entries / PICK_COLS)
  local w = math.max(24 + cols * (PICK_SIZE + PICK_GAP), 220)
  local h = 44 + rows * (PICK_SIZE + PICK_GAP) + (#list == 0 and 16 or 0)
  picker:SetSize(w, h)
  picker:ClearAllPoints()
  if slotInfo.col == "R" then
    picker:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 0)
  elseif slotInfo.col == "B" then
    picker:SetPoint("TOP", anchor, "BOTTOM", 0, -24)
  else
    picker:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
  end
  picker:Show()
end

local function BuildUI()
  ui = CreateFrame("Frame", "AutoMountGearFrame", UIParent, "BasicFrameTemplateWithInset")
  ui:SetSize(440, 560)
  ui:SetPoint("CENTER")
  ui:SetFrameStrata("DIALOG")
  ui:SetMovable(true)
  ui:EnableMouse(true)
  ui:RegisterForDrag("LeftButton")
  ui:SetScript("OnDragStart", ui.StartMoving)
  ui:SetScript("OnDragStop", ui.StopMovingOrSizing)
  ui:Hide()
  tinsert(UISpecialFrames, "AutoMountGearFrame") -- close with ESC

  local title = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if ui.TitleBg then
    title:SetPoint("CENTER", ui.TitleBg, "CENTER", 0, 0)
  else
    title:SetPoint("TOP", 0, -6)
  end
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ver = getMeta and getMeta("AutoMountGear", "Version")
  if ver and ver:find("project%-version") then ver = "dev" end
  title:SetText("AutoMountGear" .. (ver and ("  |cff888888" .. ver .. "|r") or ""))

  local help = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  help:SetPoint("TOPLEFT", 16, -34)
  help:SetWidth(390)
  help:SetJustifyH("LEFT")
  help:SetText(T("help"))

  local SIZE, ROWH, TOP = 36, 44, -66
  for _, s in ipairs(SLOTS) do
    local b = CreateFrame("Button", nil, ui)
    b:SetSize(SIZE, SIZE)
    if s.col == "L" then
      b:SetPoint("TOPLEFT", 16, TOP - (s.row - 1) * ROWH)
    elseif s.col == "R" then
      b:SetPoint("TOPRIGHT", -16, TOP - (s.row - 1) * ROWH)
    else
      -- weapons centered under the columns, like in-game
      local x = (s.row - 2) * (SIZE + 70)
      b:SetPoint("TOP", ui, "TOP", x, TOP - 8 * ROWH - 10)
    end
    b.slot = s

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.6)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    b.label = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if s.col == "L" then
      b.label:SetPoint("LEFT", b, "RIGHT", 6, 0)
      b.label:SetWidth(160)
      b.label:SetJustifyH("LEFT")
    elseif s.col == "R" then
      b.label:SetPoint("RIGHT", b, "LEFT", -6, 0)
      b.label:SetWidth(160)
      b.label:SetJustifyH("RIGHT")
    else
      b.label:SetPoint("TOP", b, "BOTTOM", 0, -3)
      b.label:SetWidth(100)
      b.label:SetJustifyH("CENTER")
    end

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnReceiveDrag", SetFromCursor)
    b:SetScript("OnClick", function(self, button)
      if button == "RightButton" then
        DB.items[self.slot.id] = nil
        Refresh()
        if picker and picker:IsShown() then OpenPicker(self) end
      else
        SetFromCursor(self)
      end
    end)
    b:SetScript("OnEnter", function(self)
      if not GetCursorInfo() then OpenPicker(self) end
      local id = DB.items[self.slot.id]
      if id then
        GameTooltip:SetOwner(self, self.slot.col == "R" and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
        GameTooltip:SetHyperlink("item:" .. id)
        GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    buttons[#buttons + 1] = b
  end

  local cb = CreateFrame("CheckButton", nil, ui, "UICheckButtonTemplate")
  cb:SetPoint("BOTTOMLEFT", 12, 12)
  cb:SetScript("OnClick", function(self)
    DB.enabled = self:GetChecked() and true or false
    if mm then mm.icon:SetDesaturated(not DB.enabled) end
  end)
  local cbText = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  cbText:SetPoint("LEFT", cb, "RIGHT", 2, 0)
  cbText:SetText(T("enabled_cb"))
  ui.enabled = cb

  ui:SetScript("OnShow", Refresh)
  ui:SetScript("OnHide", function() if picker then picker:Hide() end end)
end

local function ToggleUI()
  if not ui then BuildUI() end
  if ui:IsShown() then ui:Hide() else ui:Show() end
end


---------------------------------------------------------------------------
-- Minimap button (no libs; works on square and round minimaps)
---------------------------------------------------------------------------
local mm

local function MinimapPos()
  local a = math.rad(DB.minimapAngle or 225)
  local c, s = math.cos(a), math.sin(a)
  local r = (Minimap:GetWidth() / 2) + 6
  local round = GetMinimapShape and GetMinimapShape() == "ROUND"
  if not round then
    -- square minimap: place the button on the edge of the square
    local q = math.max(math.abs(c), math.abs(s))
    c, s = c / q, s / q
  end
  mm:ClearAllPoints()
  mm:SetPoint("CENTER", Minimap, "CENTER", c * r, s * r)
end

local function BuildMinimapButton()
  mm = CreateFrame("Button", "AutoMountGearMinimapButton", Minimap)
  mm:SetSize(31, 31)
  mm:SetFrameStrata("MEDIUM")
  mm:SetFrameLevel(8)
  mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = mm:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)

  local icon = mm:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetTexture("Interface\\Icons\\Ability_Mount_RidingHorse")
  icon:SetPoint("TOPLEFT", 7, -6)
  mm.icon = icon

  local border = mm:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mm:RegisterForDrag("LeftButton")
  mm:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      DB.enabled = not DB.enabled
      msg(DB.enabled and T("enabled") or T("disabled"))
      if ui and ui:IsShown() then Refresh() end
      mm.icon:SetDesaturated(not DB.enabled)
    else
      ToggleUI()
    end
  end)
  mm:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      DB.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
      MinimapPos()
    end)
  end)
  mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mm:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("AutoMountGear")
    GameTooltip:AddLine(T("mm_left"), 1, 1, 1)
    GameTooltip:AddLine(T("mm_right"), 1, 1, 1)
    GameTooltip:AddLine(T("mm_drag"), 1, 1, 1)
    GameTooltip:AddLine(DB.enabled and ("|cff55ff55" .. T("enabled_cb") .. "|r") or ("|cffff5555" .. T("disabled") .. "|r"))
    GameTooltip:Show()
  end)
  mm:SetScript("OnLeave", function() GameTooltip:Hide() end)

  mm.icon:SetDesaturated(not DB.enabled)
  MinimapPos()
  mm:SetShown(not DB.hideMinimap)
end

SLASH_AUTOMOUNTGEAR1 = "/amg"
SLASH_AUTOMOUNTGEAR2 = "/automountgear"
SlashCmdList.AUTOMOUNTGEAR = function(arg)
  arg = (arg or ""):lower()
  if arg == "debug" then
    DEBUG = not DEBUG
    msg(DEBUG and T("debug_on") or T("debug_off"))
  elseif arg == "lang en" or arg == "lang da" then
    DB.lang = arg:sub(6)
    LANG = DB.lang
    msg(T("lang_set"))
  elseif arg == "minimap" then
    DB.hideMinimap = not DB.hideMinimap
    if mm then mm:SetShown(not DB.hideMinimap) end
    msg(DB.hideMinimap and T("mm_hidden") or T("mm_shown"))
  else
    ToggleUI()
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("UNIT_AURA")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
f:RegisterEvent("BAG_UPDATE_DELAYED")

f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then
      AutoMountGearDB = AutoMountGearDB or {}
      DB = AutoMountGearDB
      DB.items = DB.items or {}
      if DB.enabled == nil then DB.enabled = true end
      LANG = DB.lang or "en"
      BuildMinimapButton()
    end
    return
  end
  if not DB then return end
  if event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(1, Check)
  elseif event == "PLAYER_REGEN_ENABLED" then
    if pending ~= nil then Apply(pending) end
  elseif event == "GET_ITEM_INFO_RECEIVED" or event == "BAG_UPDATE_DELAYED" then
    if ui and ui:IsShown() then Refresh() end
  elseif event == "UNIT_AURA" and arg1 == "player" then
    Check()
    C_Timer.After(0.3, Check)
  end
end)

-- Safety net: check every half second
local elapsed = 0
f:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + dt
  if elapsed >= 0.5 then
    elapsed = 0
    Check()
  end
end)

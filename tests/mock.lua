-- Minimal mock of the WoW API used by AutoMountGear.lua.
-- Loaded into a fresh Lua runtime by run_tests.py before the addon itself.
-- Extend it when the addon starts using more API.

mock = {}
local M = mock

M.printed  = {}   -- lines passed to print()
M.timers   = {}   -- pending C_Timer.After callbacks
M.now      = 0
M.bags     = {}   -- M.bags[bag][slot] = itemID
M.bagSize  = 16
M.equipped = {}   -- M.equipped[slotID] = itemID
M.items    = {}   -- M.items[itemID] = { name = , loc = }
M.mounted  = false
M.combat   = false
M.casting  = false
M.refuse   = false -- the game silently ignores equipment changes
M.cursor   = nil  -- { id =, bag =, slot =, inv = }
M.eventFrame = nil

local NUM_BAGS = 4
for bag = 0, NUM_BAGS do M.bags[bag] = {} end

local SLOT_IDS = {
  HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5,
  WaistSlot = 6, LegsSlot = 7, FeetSlot = 8, WristSlot = 9, HandsSlot = 10,
  Finger0Slot = 11, Finger1Slot = 12, Trinket0Slot = 13, Trinket1Slot = 14,
  BackSlot = 15, MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18,
  TabardSlot = 19,
}

---------------------------------------------------------------------------
-- Frames: every capitalised method is a no-op unless defined below
---------------------------------------------------------------------------
local methods = {}
local frame_mt = {
  __index = function(_, k)
    if methods[k] then return methods[k] end
    -- Methods are capitalised, addon fields are lower-case; TitleBg is a
    -- template child we pretend not to have.
    if type(k) == "string" and k:match("^%u") and k ~= "TitleBg" then
      return function() end
    end
    return nil
  end,
}

local function newFrame()
  return setmetatable({ _scripts = {}, _shown = true }, frame_mt)
end

function methods.SetScript(self, name, fn) self._scripts[name] = fn end
function methods.GetScript(self, name) return self._scripts[name] end
function methods.Show(self)
  self._shown = true
  if self._scripts.OnShow then self._scripts.OnShow(self) end
end
function methods.Hide(self)
  self._shown = false
  if self._scripts.OnHide then self._scripts.OnHide(self) end
end
function methods.SetShown(self, v) if v then self:Show() else self:Hide() end end
function methods.IsShown(self) return self._shown end
function methods.SetChecked(self, v) self._checked = v and true or false end
function methods.GetChecked(self) return self._checked end
function methods.IsMouseOver() return false end
function methods.CreateFontString() return newFrame() end
function methods.CreateTexture() return newFrame() end
function methods.GetWidth() return 140 end
function methods.GetCenter() return 0, 0 end
function methods.GetEffectiveScale() return 1 end

function CreateFrame(kind, name, parent, template)
  local f = newFrame()
  if name then _G[name] = f end
  -- The addon's event frame is the only nameless, parentless Frame
  if kind == "Frame" and name == nil and parent == nil and template == nil then
    M.eventFrame = f
  end
  return f
end

UIParent = newFrame()
Minimap = newFrame()
GameTooltip = newFrame()
UISpecialFrames = {}
tinsert = table.insert
SlashCmdList = {}
NUM_BAG_SLOTS = NUM_BAGS

function print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
  M.printed[#M.printed + 1] = table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- Timers and time
---------------------------------------------------------------------------
C_Timer = {
  After = function(sec, fn)
    M.timers[#M.timers + 1] = { at = M.now + sec, fn = fn }
  end,
}

-- Advance the clock in 50 ms ticks: run due timers, then the OnUpdate script
function M.advance(seconds)
  local step = 0.05
  local ticks = math.floor(seconds / step + 0.5)
  for _ = 1, ticks do
    M.now = M.now + step
    local due, rest = {}, {}
    for _, t in ipairs(M.timers) do
      if t.at <= M.now + 1e-9 then due[#due + 1] = t else rest[#rest + 1] = t end
    end
    M.timers = rest
    for _, t in ipairs(due) do t.fn() end
    local f = M.eventFrame
    if f and f._scripts.OnUpdate then f._scripts.OnUpdate(f, step) end
  end
end

function M.fire(event, arg1)
  local f = M.eventFrame
  f._scripts.OnEvent(f, event, arg1)
end

---------------------------------------------------------------------------
-- Player state
---------------------------------------------------------------------------
function IsMounted() return M.mounted end
function GetTime() return M.now end
function UnitCastingInfo() if M.casting then return "Mining" end end
function InCombatLockdown() return M.combat end
function UnitAffectingCombat() return M.combat end

function GetInventorySlotInfo(key)
  local id = assert(SLOT_IDS[key], "unknown slot key " .. tostring(key))
  return id, "Interface\\PaperDoll\\" .. key
end

function GetInventoryItemID(_, slot) return M.equipped[slot] end

C_Container = {
  GetContainerNumSlots = function(bag) return M.bags[bag] and M.bagSize or 0 end,
  GetContainerItemID = function(bag, i) return M.bags[bag] and M.bags[bag][i] end,
  PickupContainerItem = function(bag, i)
    local held = M.cursor
    local there = M.bags[bag][i]
    M.bags[bag][i] = held and held.id or nil
    M.cursor = there and { id = there, bag = bag, slot = i } or nil
  end,
}

-- Legacy globals: the addon's `C_Container.X(...) or X(...)` idiom falls through
-- to these whenever the C_Container call returns nil (e.g. an empty bag slot).
GetContainerNumSlots = C_Container.GetContainerNumSlots
GetContainerItemID = C_Container.GetContainerItemID
PickupContainerItem = C_Container.PickupContainerItem

function PickupInventoryItem(slot)
  assert(not M.combat, "armor swapped in combat")
  if M.casting or M.refuse then return end
  local held = M.cursor
  local there = M.equipped[slot]
  M.equipped[slot] = held and held.id or nil
  M.cursor = there and { id = there, inv = slot } or nil
end

function CursorHasItem() return M.cursor ~= nil end
function GetCursorInfo()
  if M.cursor then return "item", M.cursor.id end
end

-- Dropping the cursor item: back where it came from if free, else first free bag slot
function ClearCursor()
  local c = M.cursor
  if not c then return end
  if c.bag and M.bags[c.bag][c.slot] == nil then
    M.bags[c.bag][c.slot] = c.id
  else
    for bag = 0, NUM_BAGS do
      for i = 1, M.bagSize do
        if M.bags[bag][i] == nil then
          M.bags[bag][i] = c.id
          M.cursor = nil
          return
        end
      end
    end
    -- No bag room: an item picked up from the character goes back on it
    if c.inv and M.equipped[c.inv] == nil then
      M.equipped[c.inv] = c.id
    else
      error("bags are full")
    end
  end
  M.cursor = nil
end

function GetItemInfo(id)
  local it = M.items[id]
  if it then return it.name, "item:" .. id, 1 end
end

C_Item = {
  GetItemInfoInstant = function(id)
    local it = M.items[id]
    if it then return id, "Armor", "Misc", it.loc end
  end,
}

---------------------------------------------------------------------------
-- Helpers for run_tests.py
---------------------------------------------------------------------------
function M.define(id, name, loc) M.items[id] = { name = name, loc = loc } end
function M.give(id)
  for bag = 0, NUM_BAGS do
    for i = 1, M.bagSize do
      if M.bags[bag][i] == nil then M.bags[bag][i] = id return end
    end
  end
  error("bags are full")
end
function M.in_bags(id)
  for bag = 0, NUM_BAGS do
    for i = 1, M.bagSize do
      if M.bags[bag][i] == id then return true end
    end
  end
  return false
end
function M.wear(slot, id) M.equipped[slot] = id end
function M.worn(slot) return M.equipped[slot] end
function M.pick(slot, id) AutoMountGearDB.items[slot] = id end
function M.prev(slot) return AutoMountGearDB.prev and AutoMountGearDB.prev[slot] end
function M.has_prev() return AutoMountGearDB.prev ~= nil end
function M.set_mounted(v) M.mounted = v end
function M.set_combat(v) M.combat = v end
function M.set_casting(v) M.casting = v end
function M.set_refuse(v) M.refuse = v end
function M.clear_timers() M.timers = {} end
function M.clear_printed() M.printed = {} end

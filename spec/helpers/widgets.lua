-- Fake WoW widgets. A widget only has the methods listed here, so calling one
-- that doesn't exist in the game fails the test. Check a new method against
-- Blizzard's API documentation before adding it.

local widgets = {}

local function Nothing() end

local function Methods(parent, names)
    local methods = setmetatable({}, { __index = parent })
    for name in names:gmatch("%S+") do methods[name] = Nothing end
    return methods
end

local Region = Methods(nil, "SetAlpha")

function Region:SetPoint(...)
    local point = { ... }
    for index, other in ipairs(self.points) do
        if other[1] == point[1] then table.remove(self.points, index) break end
    end
    table.insert(self.points, point)
end

function Region:GetPoint()
    local point = self.points[1]
    if type(point[2]) == "number" then return point[1], self.parent, point[1], point[2], point[3] end
    return unpack(point)
end

function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints() self.points = { { "TOPLEFT" }, { "BOTTOMRIGHT" } } end
function Region:SetWidth(width) self.width = width end
function Region:SetHeight(height) self.height = height end
function Region:SetSize(width, height) self.width, self.height = width, height end
function Region:GetWidth() return self.width or 0 end
function Region:GetHeight() return self.height or 0 end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:IsMouseOver() return self.mouseOver or false end
function Region:IsShown() return self.shown end
function Region:Show() self:SetShown(true) end
function Region:Hide() self:SetShown(false) end

function Region:SetShown(shown)
    assert(type(shown) == "boolean", "SetShown takes a boolean")
    if shown == self.shown then return end

    self.shown = shown
    local script = self.scripts[shown and "OnShow" or "OnHide"]
    if script then script(self) end
end

local Texture = Methods(Region, "SetDesaturated SetRotation SetTexCoord")
function Texture:SetTexture(texture) self.texture = texture end
function Texture:SetVertexColor(...) self.color = { ... } end

local FontString = Methods(Region, "SetJustifyH SetSpacing SetWordWrap")
function FontString:SetFont(_, size) self.fontSize = size end
function FontString:SetTextColor(...) self.color = { ... } end
function FontString:SetText(text) self.text = text end
function FontString:GetText() return self.text end

function FontString:GetStringHeight()
    local _, breaks = (self.text or ""):gsub("\n", "")
    return self.text and self.text ~= "" and (breaks + 1) * (self.fontSize + 3) or 0
end

function FontString:GetStringWidth() return #(self.text or "") * self.fontSize / 2 end

local Frame = Methods(Region, [[
    EnableMouse RegisterForDrag SetClampedToScreen SetClipsChildren SetFrameLevel SetFrameStrata SetMovable
    SetResizable SetResizeBounds SetToplevel StartMoving StartSizing StopMovingOrSizing EnableMouseWheel
]])
function Frame:GetFrameLevel() return 1 end
function Frame:SetScript(name, script) self.scripts[name] = script end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:CreateTexture() return widgets.Create("Texture", self) end
function Frame:CreateFontString() return widgets.Create("FontString", self) end

local Button = Methods(Frame, "SetNormalTexture SetHighlightTexture RegisterForClicks")
function Button:SetEnabled(enabled) self.enabled = enabled end
function Button:IsEnabled() return self.enabled ~= false end

function Button:Click(mouseButton)
    assert(self:IsEnabled(), "clicked a disabled button")
    self.scripts.OnClick(self, mouseButton or "LeftButton")
end

local ScrollFrame = Methods(Frame, "SetScrollChild UpdateScrollChildRect")
function ScrollFrame:GetVerticalScrollRange() return 0 end
function ScrollFrame:GetVerticalScroll() return self.offset or 0 end
function ScrollFrame:SetVerticalScroll(offset) self.offset = offset end

local EditBox = Methods(Frame, "SetAutoFocus SetFont SetMultiLine SetSpacing SetTextColor SetFocus ClearFocus HighlightText SetTextInsets")
function EditBox:GetText() return self.text or "" end

function EditBox:SetText(text)
    self.text = text
    self.scripts.OnTextChanged(self, false)
end

-- Test helper: what the player does, as opposed to SetText from code
function EditBox:Type(text)
    self.text = text
    self.scripts.OnTextChanged(self, true)
end

local GameTooltip = Methods(Frame, "SetOwner SetSpellByID SetText")
function GameTooltip:SetItemByID(itemID) self.lines = self.itemTooltips[itemID] or {} end
function GameTooltip:NumLines() return #self.lines end

local TYPES = {
    GameTooltip = GameTooltip,
    Texture = Texture, FontString = FontString, Frame = Frame,
    Button = Button, ScrollFrame = ScrollFrame, EditBox = EditBox,
}

function widgets.Create(widgetType, parent)
    local widget = { type = widgetType, parent = parent, points = {}, scripts = {}, events = {}, children = {}, shown = true }
    if parent then table.insert(parent.children, widget) end

    return setmetatable(widget, { __index = assert(TYPES[widgetType], "no fake for " .. widgetType) })
end

return widgets

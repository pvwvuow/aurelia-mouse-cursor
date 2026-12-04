-- which methods each kind of thing has in the game (the part of them an addon like this one can reach for)
NOOP = function() return nil end
local function set(...)
  local t = {}
  for _, list in ipairs({ ... }) do
    if type(list) == "table" then for k in pairs(list) do t[k] = true end
    else for w in list:gmatch("%S+") do t[w] = true end end
  end
  return t
end
local REGION = set("SetPoint ClearAllPoints SetAllPoints SetSize SetWidth SetHeight GetWidth GetHeight GetSize Show Hide IsShown IsVisible SetShown SetAlpha GetAlpha GetParent SetParent GetLeft GetRight GetTop GetBottom GetCenter GetPoint GetNumPoints IsMouseOver GetName GetObjectType SetScale GetScale")
local FRAME = set(REGION, "SetScript GetScript HookScript HasScript CreateTexture CreateFontString SetFrameStrata GetFrameStrata SetFrameLevel GetFrameLevel EnableMouse EnableMouseWheel EnableKeyboard SetMovable SetClampedToScreen RegisterForDrag StartMoving StopMovingOrSizing SetToplevel RegisterEvent UnregisterEvent Raise Lower SetID IsMouseEnabled SetMouseMotionEnabled SetMouseClickEnabled SetPropagateMouseMotion SetPropagateMouseClicks SetPassThroughButtons SetFixedFrameStrata SetFixedFrameLevel SetClipsChildren SetHitRectInsets GetEffectiveScale")
KIND_METHODS = {
  Frame = FRAME,
  Button = set(FRAME, "RegisterForClicks Click Enable Disable IsEnabled SetEnabled SetHighlightTexture SetNormalTexture SetPushedTexture GetHighlightTexture"),
  Slider = set(FRAME, "SetOrientation SetMinMaxValues GetMinMaxValues SetValueStep GetValueStep SetValue GetValue SetThumbTexture GetThumbTexture SetObeyStepOnDrag Enable Disable IsEnabled"),
  PlayerModel = set(FRAME, "SetModel ClearModel SetModelScale SetPosition SetFacing SetPitch SetRoll SetTransform ClearTransform UseModelCenterToTransform GetModelFileID SetCamDistanceScale SetPortraitZoom"),
  Texture = set(REGION, "SetTexture GetTexture SetColorTexture SetVertexColor SetTexCoord SetBlendMode SetDrawLayer SetDesaturated SetRotation SetGradient SetGradientAlpha SetVertexOffset SetSnapToPixelGrid SetTexelSnappingBias SetAtlas SetHorizTile SetVertTile"),
  FontString = set(REGION, "SetFont GetFont SetFontObject SetText GetText SetTextColor SetJustifyH SetJustifyV SetWordWrap SetNonSpaceWrap GetStringWidth GetStringHeight GetUnboundedStringWidth SetMaxLines SetShadowColor SetShadowOffset SetSpacing SetDrawLayer SetVertexColor IsTruncated GetNumLines SetFormattedText"),
  GameTooltip = set(FRAME, "SetOwner AddLine ClearLines GetOwner"),
}
KIND_METHODS.Model = KIND_METHODS.PlayerModel
REAL_METHODS = {}
for _, t in pairs(KIND_METHODS) do for k in pairs(t) do REAL_METHODS[k] = true end end

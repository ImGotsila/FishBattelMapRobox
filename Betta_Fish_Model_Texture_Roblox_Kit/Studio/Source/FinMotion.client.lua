-- Per-client display of the same server-authored fish. No published AnimationId is needed.
local Tags = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local TAU = 2*math.pi
local enabled = {}
local ID = CFrame.new()
local function neutral(st)
    for _, part in ipairs(st.joints) do
        if part.bone.Parent then part.bone.Transform = ID end
    end
    st.posed = false
end
local function stop(m)
    local st = enabled[m]
    if not st then return end
    for _, c in ipairs(st.links) do c:Disconnect() end
    neutral(st)
    enabled[m] = nil
end
local function start(m)
    if enabled[m] or not m:IsA("Model") then return end
    local st = {dirty=true,joints={},links={},posed=false}
    enabled[m] = st
    local function changed(o) if o:IsA("Bone") then st.dirty=true end end
    table.insert(st.links,m.DescendantAdded:Connect(changed))
    table.insert(st.links,m.DescendantRemoving:Connect(changed))
    table.insert(st.links,m.AncestryChanged:Connect(function()
        if not m:IsDescendantOf(workspace) then stop(m) end
    end))
end
local function rebuild(m,st)
    neutral(st)
    st.dirty=false
    st.joints={}
    local at,all = {},{}
    for _, b in ipairs(m:GetDescendants()) do
        if b:IsA("Bone") then
            at[b.Name] = b
            table.insert(all,b)
        end
    end
    local tail=at.Tail_Base or at.TailUpper_Base
    local face=at.FaceAnchor
    if not (tail and face and at.Pectoral_L_Base and at.Pectoral_R_Base and at.Dorsal_Base and at.Anal_Base) then return end
    local tailPos=tail.WorldPosition
    if at.TailLower_Base then tailPos=(tailPos+at.TailLower_Base.WorldPosition)*.5 end
    local f=tailPos-face.WorldPosition
    local across=at.Pectoral_R_Base.WorldPosition-at.Pectoral_L_Base.WorldPosition
    if f.Magnitude<.0001 or across.Magnitude<.0001 then return end
    f=f.Unit
    local up=f:Cross(across)
    if up.Magnitude<.0001 then return end
    up=up.Unit
    if up:Dot(at.Dorsal_Base.WorldPosition-at.Anal_Base.WorldPosition)<0 then up=-up end
    local breed=m:GetAttribute("Breed")
    for _, b in ipairs(all) do
        local key,suffix=b.Name:match("^(.-)_([A-Za-z]+)$")
        if suffix=="Base" or suffix=="Tip" then
            local tip=suffix=="Tip"
            local side=(key:sub(-2)=="_L") and -1 or 1
            local x,z,rate=0,0,1
            if key:sub(1,4)=="Tail" then
                z=tip and .28 or .17
                if key=="TailLower" then z=z*.88 end
            elseif key=="Dorsal" or key=="Anal" then
                x=(tip and .14 or .08)*(key=="Anal" and -1 or 1)
            elseif key:sub(1,8)=="Pectoral" then
                x=side*(tip and .09 or .06);z=side*(tip and .22 or .16);rate=2
                if breed=="DumboEar" then x=x*1.24;z=z*1.16;rate=1.42 end
            elseif key:sub(1,6)=="Pelvic" then x=side*(tip and .13 or .075)
            end
            if x~=0 or z~=0 then
                local frame=b.WorldCFrame
                table.insert(st.joints,{bone=b,x=x,z=z,rate=rate,lag=tip and .22 or .045,
                    longAxis=frame:VectorToObjectSpace(f),upAxis=frame:VectorToObjectSpace(up)})
            end
        end
    end
end
Tags:GetInstanceAddedSignal("BettaSwimmer"):Connect(start)
Tags:GetInstanceRemovedSignal("BettaSwimmer"):Connect(stop)
for _,m in ipairs(Tags:GetTagged("BettaSwimmer")) do start(m) end
Run.PreSimulation:Connect(function(dt)
    local camera=workspace.CurrentCamera
    local now=workspace:GetServerTimeNow()
    for m,st in pairs(enabled) do
        if st.dirty then rebuild(m,st) end
        local visible=camera and (m:GetPivot().Position-camera.CFrame.Position).Magnitude<180
        local strength=math.clamp(m:GetAttribute("FinStrength") or 1,0,2)
        local speed=math.clamp(m:GetAttribute("FinSpeed") or 1,0,4)
        if visible and strength>0 and speed>0 then
            if not st.clock then st.clock=(now*.72*TAU+(m:GetAttribute("FinPhase") or 0))%(TAU*100) end
            st.clock=st.clock+dt*.72*TAU*speed
            for _, j in ipairs(st.joints) do
                local phase=st.clock*j.rate
                local a=math.sin(phase)+j.lag*(math.cos(phase)-math.cos(2*phase))
                j.bone.Transform=CFrame.fromAxisAngle(j.longAxis,j.x*a*strength)*CFrame.fromAxisAngle(j.upAxis,j.z*a*strength)
            end
            st.posed=true
        elseif st.posed then neutral(st) end
    end
end)

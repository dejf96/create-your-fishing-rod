
local bases=workspace.CYFRWorld3
    .VolcanoStructures300C.Bases

for _,base in ipairs(bases:GetChildren()) do

    local function clear()

        if base:GetAttribute("OwnerUserId")~=0 then
            return
        end

        for i=1,10 do

            local stand=base:FindFirstChild(
                "Stand"..i
            )

            local rod=stand and
                stand:FindFirstChild("Rod")

            if rod then
                rod:Destroy()
            end
        end
    end

    base:GetAttributeChangedSignal("OwnerUserId")
        :Connect(clear)

    clear()
end


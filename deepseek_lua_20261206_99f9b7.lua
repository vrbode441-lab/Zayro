if ok==true then
    ...
    local npc=Vector3.new(q[5],q[6],q[7])
    if (npc-r.Position).Magnitude>100 then tween_to(npc) end
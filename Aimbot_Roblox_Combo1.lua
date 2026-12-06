
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local genv = (type(getgenv) == "function" and getgenv()) or {}

--================= DỌN BẢN CŨ KHI CHẠY LẠI =================--
if genv.__TUAN_CLEAN then pcall(genv.__TUAN_CLEAN) end
local conns, guis, cleanups = {}, {}, {}
local Core = { State = { Disposed = false } }
local function connect(sig, fn) local c = sig:Connect(fn) conns[#conns + 1] = c return c end
genv.__TUAN_CLEAN = function()
	Core.State.Disposed = true
	for _, fn in ipairs(cleanups) do pcall(fn) end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, g in ipairs(guis) do pcall(function() g:Destroy() end) end
	pcall(function() RunService:UnbindFromRenderStep("TUAN_CamLock") end)
	pcall(function() RunService:UnbindFromRenderStep("TUAN_SilentPost") end)
	if genv.__TUAN_SILENT then genv.__TUAN_SILENT.Active = false end
end

--================= CẤU HÌNH =================--
local CFG = {
	-- Aim
	Aimbot = true, Silent = true, FaceCast = true, FaceAlways = false, CamLock = false,
	Predict = true, PredictStrength = 1.0, IgnoreTeam = true, NPC = false,
	OnlyOnCast = false, Crosshair = false, ShowFov = false, Pin = true,
	Range = 300, Fov = 260,
	-- ESP
	Speed = false, SpeedValue = 60, Jump = false, JumpPower = 100,
	WaterWalk = false,
	Box = true, Line = true, Health = true, NameInfo = true, EspTeam = false, EspRange = 2000,
}

--================= GUI GỐC =================--
local parentGui = (gethui and gethui()) or game:GetService("CoreGui")
for _, n in ipairs({ "TuanMenu", "TuanEsp" }) do
	pcall(function() if parentGui:FindFirstChild(n) then parentGui[n]:Destroy() end end)
end

local espGui = Instance.new("ScreenGui")
espGui.Name = "ESP"
espGui.IgnoreGuiInset = true
espGui.ResetOnSpawn = false
espGui.DisplayOrder = 5
espGui.Parent = parentGui
guis[#guis + 1] = espGui

local gui = Instance.new("ScreenGui")
gui.Name = "TUAN MOD GAME"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = parentGui
guis[#guis + 1] = gui

--================= MENU =================--
local ACCENT = Color3.fromRGB(160, 90, 255)
local BG = Color3.fromRGB(14, 12, 24)
local PANEL = Color3.fromRGB(26, 22, 44)
local BTN_OFF = Color3.fromRGB(40, 36, 62)
local BTN_ON = Color3.fromRGB(70, 50, 150)
local W, H = 470, 260

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.fromOffset(W, H)
frame.Position = UDim2.new(0.03, 0, 0.14, 0)
frame.BackgroundColor3 = BG
frame.BorderSizePixel = 0
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
do
	local st = Instance.new("UIStroke", frame)
	st.Color = ACCENT
	st.Thickness = 1.5
	st.Transparency = 0.2
end

-- ảnh giao diện menu (nhúng sẵn, cần executor có writefile + getcustomasset)
local LOGO_B64 = [[/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAkGBwgHBgkIBwgKCgkLDRYPDQwMDRsUFRAWIB0iIiAdHx8kKDQsJCYxJx8fLT0tMTU3Ojo6Iys/RD84QzQ5Ojf/2wBDAQoKCg0MDRoPDxo3JR8lNzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzc3Nzf/wAARCAFoAWgDASIAAhEBAxEB/8QAHAABAAEFAQEAAAAAAAAAAAAAAAEDBAUGBwII/8QASBAAAQMDAQQHBAcECAYCAwAAAQACAwQFESEGEjFBBxMiUWFxgRSRobEjMkJSYsHRFTNygggkNENzsuHwFlNjkqLxFyWDwtL/xAAaAQEAAwEBAQAAAAAAAAAAAAAAAQIDBAUG/8QAMREAAgIBAwEFBwMFAQAAAAAAAAECAxEEITESEyJBUWEFMnGRsdHwgaHhFCMzQsHx/9oADAMBAAIRAxEAPwDhqIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIvQGUBCYVWOJzjgAq7it8juSlIpKyMeWWAb3qd1ZllolIzun3Ly+1yN+ySrdDMf6mvzMMW4TCvpaZzM7wVu5mM6KHE2jNMo4Qr0RhRhRgseUUoQmCSERFACIiAIiIAilFOAQinChQAilMJgEIpwiYBCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAkcVkrXbJq5x6sNbEzWSWR26xg8SflxKs6dkZy+Z2GN5D6zvAfryV3NcHyhjCA2CP93C3Rrf1PeeJVkZzz4G122PZ6hcGspqm81IGoaTDCPIAF7vXdWz0V8usAAttjs9A3lvMja71L3ZXLzdJyzq2yOZH9yPst9w4+qptqnDn8FopI4ZaacnnJ3Ojv+2T27zbfRVbBxbCyOT4MdlVP+IrPWSGn2m2ajhk4OfHHuOHjjQ/FcZorpNTPZJHI5rhqHN0PvXSNnNuWV0TKHaWJtfSHTfk1lj8Q7irppnHbXZDl/8AUZK99HNBdaN1fsrVNqI+Jhce0PAHv8CuUXS0S0cr4pY3Mc04LXDBBXYa2iqtlKiG82CpM9tnxuuzkYP2X947j+avNrrTRbXbPft63RhtVG36dg4nHEHxHfzCYQrulFvGzXK9PNHzzLFunColuFm7jS7krmgc1iZG4VHHB6tVvWsluQoVQ8F4I7lXB0IYGM5Ge5RhSpAUYB5TC9hju5AzvI+anoZJ4wgVTdaOJd6BSDGDq1x83YVlX5sgp4KkA9yuGywDH9WB83lV46mlH16EH+dwWiqg+ZL9/sQ2yyAP3cqd0c2kLKxT2pxG/SSt/wAOcfmFkaaGwyjtVlXTH/rQh7fe3K0WmT4mmZTscfA1oRtd9Vw9dEMLmnttIW6M2Ujrm79urKSsHdDJhw9DqsdVbPV9ADvRu3O540US0s4rODnWuqcunO/qa71JIyzXw5qnjXx7isq+mwc7pjcOR4e9VDHBUjqqkCKQcJgP8w5jxCy7M27ZGFI9CvOFe1dHLSS9VUNwcZa4ahw5EHmFbOYWnXgs3FrZm0ZprKKZChVC1eMKmC2SEUqFBIREQBERAEREAREQBERAEREAUphFIJTKhSBqrYIPTGknRVerIC9RtLQMjBIyCrunopZTgMPuVkjKdijuy2ia7OiyVvcWSA50zr5L17C1kWHMf1u99bPZ3cd3fnmry2UD56mOKIbz3kADuV4x3OO62Lizr/RnP+0bdctnq478W6XR55Z0OPXBXro+qX0O0VXZ5jlkzXAtPDfb+oyvPRXTF98r6qPWBke413fqAPg3Ko2oGTpNZJD9R08rs+GHLXp95HmxbzXL1a/TY5/t1bG269VtM0diOVwb5cvgtIqG4cV03pK/rW1FxEI3sS408AAtCmotc/W8fs/6qyqlLg9DRJtYRhw0uJ3RlehFnPILKw0UtRlsEZe1v1ncGt8zwHzWZt2yc1RguaXjjza0evE/Bb16Kc+Ee3VpbLPdRqbYMkBoLndwCvKe11U7gyOFxceDWtyVuEsNjs/ZnqBPKOMFM3I9T+pWPqtsZommK2wQUjO8NDnfot3paav8kvkdL0tVf+We/ktzzQbBXaqaJJYhDHjJdI4D5lVKjZm028/166wkji2N29+gWAqr1XVbvp6maUnkXn5BWZfU5yIt095b+qortPD3YZK9rp4+7DPxM3NNs9BlsFJU1Lu8FrR8iqBrqb+5s+74udn8gsQ+Wf7cnpvKgZHfeJWMtY09lj9EYSvb4SX6IzcldER2qaOPwEQd81bmohfyhb/+DHyWL33d6b571lLVtmEpTfiZF268dhsLvI/kVQewsOQ0sPeNFbCRw46+YVVs57yPDOR7lk7eozfWV4KuSJzX/WI4OBw4eoW32bbirp2iKrArKfgWTauA8/1Wkkg9oYB72qWvwQToe8KYXSg9mc2o0lWojiccnWWW2ybUQGS1OFPUYy6nfjH+/Jatdtnqq3ylksRaRw7vQrA264zUs7JYZHRytOQWnC63srfqHayk/Zd33G1Rb9HJw3iumM4WrdbnhWVanRSzF9UPXlfqc1hLJovZKwb0WeyQNWHw/TmsXWUDqSbq5cOjeMskHBw7wtu2tsUtorJIpG9ppzkfab3+awlPK2rgfRVBGT2oXni136HgfeqSgn3Xz4Ho0X5j2kePE1+WExPLXjT5hUZI90DuPNZWVhmhcwjEsWdPmFbwwmojfG36wbvN/MLmcN8HoRt2yzHEKFUkbu89MqmsWjoChSijBJCKcKEwAiIoAREQBERAERThSAEUg4z4orIgBehqdQowOSrRxgtJJOeWBxV4xbDLlkQjm3C5j8faYcgru3QjS0BtlbL1Ubq1soaS5oLmsxpjuBOVwimjc6Vo0GSBl2gHqtx2avdbs5XGejmAe3LHbp3mSDu8QtFBtM4NRmLUsHR9s6S0/tGaOv2anjdvfR1NHIGCUd5G7jKwtp2aq7lIYLTa5KSnk0kqZ3End7t7AGPBo1WfoeleB8YFZbyH98UmnuIXmu6TpZwY7dSNhJ4Pe7eI9OCvGMuEjz3GMpcv4JfiM/UuodidnfZKZ4dVSA4J4ucdC49wHJa3sjIKQ120NXoyCMxxA/bkdyH++a158091rC+pqCT9aSWQk7o71fVUr66OGkp2GGjh0ijPHxe7vcfcF2Q07x0+L5OiGkstsioLdcLy/k1utMlZVyO3HTTyuLyBzJ5n9Tp5qafZ1002an6aQ/3TPqjzPPyW009BHFE6Rrmw07P3tS/me4d5Wu3/AGobDGae15pqc6GXjJL5dwXoQrjHeW/0R9VpdBVpIJ3bvyKldJbbKGtn3aiqA7NNFwZ58h81qt72lrqzMJk6uLlTwaD171ZuM1SwzyP9mpSdZX6uk8hxcfgreS5R0mW2uMwnnO/DpXevBvp71jfqW1zhfnCJu1UpLCfTEOt8wYJK+aOiiOoa/wCu7yYNffhUHTWyAYgp5al/36h263/tb+ZVnM+RxL5HHedqS7UlW7nZXmTuSey+e5wOaXur5l5JcKhwxGWwt+7C0MHw1Vm9xccuJJ7zqoyoXLOyUuWUcm+SFKFQsiCdEUIgJREU5IPQcQpOoyF4U5UpjBUY/kSsjQ181NMyaF5bIx2QQcarFZVVjsEE8+KtGTTM51qSwzsVZcWbWbJe3EA1dG3EmOJAXMag7khLOWrfzCzvRrczBeH0EhzDWRljmnhnC1+4AwV00JP7uVzfjhddk1KuMjx9JQ6L7KvDZr4P+UVaybEkNUz+9bl38Q0P5K3hl9mrmuYRgP0B5g/+1SL96gAP2JNPUf6Kg5+XA88BYuW+T04VrGCpcGtbUP3NATvADgAVbBvBXFU4OAOUpojK4NaCSUUOueEbQz0pFNsDncAqvscha5+6d1urjjgum7EdHsl2Y2pqXdTTAjfkI1cO5v6q06QZadsbbZZ4WwWqCQ70jRpNKBxJ+0QOHn6nveljHu8tc+h0dk0ss5xUPDxG0RMYGN3eznLtScnx1+CoFVJXZcQqZXl2LczIREWQCIiAIiICURSOKskAECqOZwwUdE5oBPNadDGGTus3WbhcXY7WRoD4K6ow0yAO4HgreF27nPAq6EUgaJGYDc8V1UrxwWivEyEcBILY3A88K9ihkDBoVbUkUxjilc3GTxzxWySRfRtMfZONQV7FOmVqzg669Irk2YaIt0YA4v5LJwxva1sMZHWuG855+y3vP5BU4IDEDPPHl2cNZ948vRZGla1kTppSXNa7L3c5H93lyC1q0cV7xtpvZsE8yRd0UDo91pc7DgNyM8XY+04rP0cLWUslXVv3KSP6zuBkP3W+CsrRR9YZKitf1cbG70z8/VbyYP8AfeVrG1u1D6+QU9MNynYd2KNvABXscYbcef2+J6UlVpYZSw3+fnkVdqdp5rnOymgYREzsw0zOH+q1uodBSO62sc2qrDwizmOPzxx8horOar9nY4ROzM8YfIO7uHh81ipJXOJJJXm36qK2S/j7s8e7UZefH6FetrJamXrJnl7uAzwA7h3BeOtZCMtxJL94/Vb5DmfFWxPegaXHDQT5BeXK2TeTjcm3kOcXOLnEkniSvK9PjezG+xzc8MjCuWW+TdDppIoA4ZaJXYJHfgZKy6ZSeyCi2WihZBlFSk4NcHHujhc79FfU+z0lT/ZorjN/h0LnfIq3YT/Gi3Q/xmBRZa7WY21pbMZ4qhu6XwVFOYnhruB1WMiDTI3rM7me1juVJVyjLpZVpp7nhFu2xmxz9sHzMtRt0ckOroqupkD937wa0aj5LeKXoSriR19ytcP+HSvl/wAxCs64rmS/f7EHEVIBJwNSu2bS9E5suzlfcqe5NrJqWLrDB7CyNr2jG9qCToMn0XGxL1Dnug7BdwPMDwKjojymVy/I8x0VVL+7ppneTCVewWG5zHDaYt8ZHtYP/Ihdl6MdjNmdp9mIblcbXUGcSOifv1khY8tx2gARjOeC3ul6PtkKbHV7PUB8ZWGT/MSncXmGp+B8yN2eqjM2J1RQNkccBvtkZ19CVitGuLXcjyK2PbO/tuu0MklFR0tFRU0jmU0NLC1jQ0HG8cDUnGcla1nVJdONisVL/ZmV2ZlMW0FA5pwevbr6qL7IH3uuc05BqHnPqqdheI7nDM7RsOZCfIKzkkMkjnni4kn1Wmf7aXqY9Gb3L0S/dlUf2Yg/afnCor0Sd0AK4oqN9Q9uQ4tJwAOLv996iMXJ4RsjzTUslW/DdGjQn9F1Lo62GFyaKqoYY6KN3aeRrIe4d699HWwz73K2oqWmK2xHD3gYMpH2GeHeV2ic0dqt47LIKWBuGtaNAOQA5ldqkqO7Def0/k6K44fqa9tHJBSWiVskporfAAx+4O1IP+WzvJ5n/VcB2svn7RqsQNEVLECyCFp7MbfDvJ4k8/lmukbbOW9VroIXblLFlrGNOQ0f74rQJJS/koss7KPRnfxNbZ9K6UeS4NeDo7BzgjQrwdSdF6c4u492F5Xnt5OUhFKhUZIREUAIiICUCKQFdEFZgMnA4KrPBJDTrhUGHdGivIwC0E8V2Vx6tjaKyikI27uuAru3uex4buGVnNm7kLZ6SnkZLabVSxxCqqAwPe6JriHPd49wK6vT9GcEf9ov9xeByiZHGPkV1tV6aScnv8Dd1xre73+By+3UMs7xLT0sjd45Icw4Hks/Hb5CAHsYzPHee0fMreqbYHZ8n6R1wn1xmasdg+gwsnS7GbMwHH7LgeeXWSOeT7yuhe2K4LEV+fM7atfCriJyWrpmGUmSrpImM7Ld6Yad50TrKEOiayrjkZEMhsTXOyfcu1RWKx02sFpoGEcxTtJ+IVltVc4bTszcZqeNkbxTua3cYG4LuyPms37ZcniMQ/acnLuxOS1NRV7QU/sNlpq6WGM/S+z05fknvPL/AEVlH0d32YlzLHc3E6Ayvii+ZWw9CkUsl/rZGveIY6Y7wB0cS4AZ+K7MNFz6j2hPqwkjl1GplZLLwfMm02yFXs1RtqrvQU0JkOI4pK8Pkf5NbyHesbs1DR3W709uLaSkE791s00DpsOJ0GM8OS2Pp1uPte2UlO05bRwsh9cbx+Lljehyg9v28t+83eZTl07v5QSPjhczvl6fJHL1PODpNP0PFoAmvkbccqe2xt+JKxe3Oxll2QsJr6q53ermkf1UMLZGRNc/BOThucDC7QOC4v8A0hrhmS1W9p0Yx87x4k4HyKpG+2T3kT1yficXnmfKQJHudu8N45W79FtyY3aeOGrtdNcmVb2xuZNC17m9zmkjQj3YWhY1XZ+hOw+zRy32oZl2sNPn7xHaPoNPUqITbblLj8wVhu8s7VS0NBTtHstHTRDl1cLW/IK5yeRI9VZUsnV07A92NAMk8yrjfXPkjB899PUPV7YSPx+9o4XZ78Ej8ly7muvf0hWD9v0En36DHukP6rkbBk+Wq0lv0kSOk9A1A6q21FRlwZSU8khweZw0A/8Ad8F9GrjX9HeiEdFeLiRq+SOBp8AC4/MLsXWKs+QJ4o6iGSCcB0UjSx4PNpGD8Cvj7aK1yWe+VltlzvU07osnmAcA+7BX1+X5K4J032Fzds6Orhad25xtGg/vGkMPw3SkN9iGjrHRhb/2bsHZ4S3de+Drn+byXfIhZLa24/snZe61+cOgpZHNP4sYb8SFe0rG0tNDTsGGwxtjA8GgD8lo3TdcPZthJadrsOrKmKEDmQCXn/Ki70g9kfONY0MMTftbgLj4lW6r17w+rkxwB3R6aKgrWY63gpHgvrezfzCwjrJyGDLg0Y8SdAulbNdE090oxUyXC1xg/YY72gjzLXYC5Yx0Y+sH57wQs3YrtcKKrjfa6iZsucN3CWu+C3qksY8fmXhGPjyzf7n0QXKBpdSw0lY0cqeV0b/RrtPirjYno6q6+vcbpBNSUULt2brG7j5MfYaOQ7ytx6Ptobze4JBcoI3wQjBq29kuf93HBx8RhbkJ3j7RIHetXOccxWMktKLKjnUdpt+cR01JTswANAxo5LhPSVt/PcaiSlonmOAZa1oPAd58T/ouk7e2m6X6ijZbalgbHlzqZx3esPeHcM+BXAdoLDX0k8wljkEkf76J7d2RnmOY8Qpqi4QcoLMvp+eZeM+lZjya/JIXuJJXkAYOTg4004qd3CLh3e7MSOShSRgqFACFEKhghERVJClQpCAKQcImCtFkga5V9QHraqGEn67w30JVmzTIwq1HMIKuOR3Bp1Pd4raqXTJNl4PDR0ro3LLhtxJcqqRjaahjfO57yA1gHZbknQcfgt9uXSTZGPfDDVzyYON6GLId5EkaLgc3X0jpIHPIa7BcGu7L+YPjx0816ppC6VoznJW939yxufJu5dT73J9NbI1MN6tvt8ccrYjIWMEuNcYycD3LPugYBlxAa0ZOWggAcVhtjIBb9l7bTY3XNga52fvO7R+ao7Z3tlu2buUse8ZBTuaCBo0u7Iz71xOOZ9KKNZlhHLLr0u3yOokioW0UMLXuEZEG8d3OnEnksNdukq8XqyyWy5dRIHyNf1zI9x+Ac7ummM+C0eqeTIT6qgx5LwtW0pYSIcsPY+h+hCk6nZ+rrnDWpn3Wn8LB+pK6PvgDeecNGpPcOa1jYejFp2VtlI7DXiAPePxO7R+arbX3Vlt2WulVvdplO5rf4ndkfNZyXVMNZZ8zbW3F102gr6xxyZ6h7/Qk4XSv6PVvzV3W5Ob+7jZAw+Ljk/Bo964/Kd6Rx7yvoToWpW2/YpkxB36yd8p8h2R8ipk8tsqt3k6Vv6L5s6ZLn7fttXNa7eZTltO3+Ua/HK+hHVzIWPleMMja6R2TyaCT8l8m3qsdX3OpqnnLppXSHzJyle0Ww9kTY7dNdbnDTU7N6SR4a0eJP+/cvpayUcVFSU9JTNxTUse638R5uPmcn1WgdCWzbfZ57zUs4ExQ5HFxHaPoMD1K6jKYaeN7pXCOJjS97uQaBkn0AU2LpSh8yyWFg1varaP2faHZ6zROAdUVUc0wH3d7DR6nJ9At3LvFfNzNoJLx0l0t0kDtx9dH1bPusDgGt9wC7/FXMla1zXt11xzCpNJJIPfY5b/SFjHW2Sb70M7D6OafzXHGaROPMkAf79y7R09HrbTZZs53Z52Z82tP5LjLGGTqYmDL3nQeJOArLhMzZ9HdEFILfsJQbwxJUl9Q7yc7A+DQtqutybb7ZWVrhltNTySkHnutJx+SxNA1luoaWgZo2lhZCMfhaB8wVr/SbdDS7DXIh2DUGOnb47zsn4NKy5kW4RutBdI66gpayIDcqIWSt15OAKxO01qjvs9okcGl1vr2VJ/wx9YfBvuWndF96dWbIRQkgvopXQkcw09pvzI9FtIrHlxcHHuR7MGw+1u5nUrknTrcy+ex0AfoxstU8eZDW/5XLd31bsEFxz5rjPStWGo2yrmZyKOCOmHmGgu+LnK1W0slZ8GkuO8STxOqhFUij33a5x4cSkU5MqTDC6U6A4zgY5nuXQujzZGa8VJe4uhoY9KipaNT/wBNneTzPJW2wWyE20NQZJC6C3wnE04HH8DO8nv5cSu2UbKaipoqSjiZBR07Oy0HDWN5kn4knivQrr7NbckrK3MnRwwUlNHTUkTIKeFuGMboGgePxJK5ht10lPhrBSWGo3I4X5dO3jKR3fh+ax3SP0hsqY32qySk0vCWYaGbwH4fmuUTTOkeXOcS48Sqzcall8/T+Qmd62R6TKO6vZSXcx0lSdGzA4jefH7p+Hktk2msdJtBR9TU/RVUY/q1W368LuWvNp5j3L5gimcw5yQe9dI2B27kg6my3iUvo5SI4pXHJhzpjP3e77p8ErsjLdbM57upLqiaXtBQvoq2WOWMRyskdHKxvBr2nXHgeIWJws3tPVPqblXyTkGV1W7LgMbxGQTjvOMnxKwwAKrek57GkZNrLPBUaKqGb3PAXhwAOMrmcWWTPB4qF6KgrNkkIiKpIU4UL0OKlLIPbAML1oNF5BXpoycLoj5FkRjvUmJ3EDKqtjJIw3ODwWQEX0W8BghdFdHXk0jX1FhPPUdXHHJJlsbd1uWjIHdlZbY+gdc7/bqR2T18zQfInX4ZWNnjyd08TwW+dFVMxm08tUWksoqdxGB9rG4Pi4p0NScm+C0Yvqy/A7kJ4mN3W5DRoBjktB6Xq9sGy7aaIbrqqoAd5NGfmQs5Pe4WMJa3ecG53c4XMelm6yVFTb6Z4Deqg61zQc4Ljn5YXPSu/nyJisZZziodlzsc3fJXuzdCbnfaCiaM9fUMYfIkZ+GVjXnJW5dE9L121Bqjwo6eSUH8RG434uVW8yyc/LPoEytH1cBvLHdyWg9Ml29n2WjpGuG9V1GMc91gyfi4LOvlfhu7I9rR+LiuZdLEdZUXO200ENRNGyk3w5rHODnPcSeHdoFEHh5NW8HORku9V9NWARWuy0NDvAGnpo2OGftYyfiSuF7ObK3We5001Vb56eiika+aWojLG7oOSBniTjQBdV/aYkmeXODQ9xON3A1KrulgpAye198jptlrxI09r2fqmkd7yB8srgtgts14u8FJA3efI8NHmuidKFzEWztHQB/0lTKZ3Nxg7jRutz5ne9ypdFlqNDTSXqdvbkBipwf/ACd7tPUreGEk34bl8ZaOq2iKms1sgoKZwEEDQ1p5uPM+ZOSre7zRV9LPRzxl9NO3ckAeWkjPDI1wVYwTumexg1c4gAeK0TaDpPZS19TS2ygp54opCxk8j3nrANM4BHE/BZbyeSX5s2Wm2csNHMyaltFLHLG4PZId5zmkcDkkrIkjILSR3rm1p6RrvX3qgpnwUEUM1THG8Mp8ktLgDq4nkugTzmOeRvDdeRgeapJFco1zpaBk2SpJND1dwDf+6N3/APK57sLR/tHbG1QEZZ7Q17v4Wdo/Bq6B0hy+1bFVIGT1NbA8+GQ9v5rVOjKmmZW1tzbGSyCndEx2OMj8DA8d3eKnO2DN8nZH1JJLydXHJXP+ma4EWa00IP76aWocB3NAY34lyzMTbpIB1NNUkeETj+S590pVj59oo6V51oqWOFw7nEb7vi/4KiJb2L7oguPVXirtj3YbWQFzBn+8j7Q/8d5dMfLucCuAWa4S2q60lwhzv08rZABzwdR6jIXXqnafZ6Nznftym3CctDWSPIHLOG8VPJCZsdLIJamFruBcN7Pdz+C4Nfq83K419cT2qurkl9CSR810Su24skFJU+x1k89S6nkZFu0xa0Pc0tBJJGmvcuWTAtDGHk3PvUx2TZEnloptbkrb9jdl33iYVFW50FvjOJJBxf8AgZ4+PJYWyQW8ydfdqnq4GH90zJfKe4dw7z7srZv+MIXQtZTUr3siG7FTDsxtaOG8c8PwjjzPJd+lrrXemzaqEH3ps6dTV1LQWzeb1VDaqYbrXE4b5Dm4/MrnG2/SBNdo32+3B1Pb86j7c/i/w/CtWvl+r7vOJK6p60sGGMZ2Y4x3NA0HosTkk6ce9Wu1C4gjOySb24Ej3OcS45d4rxgqvBSTTnEUbnn8IUzU01Od2aNzD4hcbhNrqaMuuOcZ3Lchem6cV73cnAVxHFGImlzXF5JPhjkoUd9iHLB5qNzLImneawauH2nHj+noqW7g9ngrxlO6R3ZafJZ+wbJ194m6ujpZJj9rdGjfM8B6rbpcnkwnfGC3NV3HEaZXhzccV2u3dG9sp4//ALasdJNjWKkwd0+Ljp7lpm3myjbHV7sJMlPI0Phlx9Zp/MHQqzpeMnPV7QqnZ0J7miELyqz27pIKpkrlkj0U8nlEKLNliF6C8qUQJB1VaEZcDjIVDmrpsj9xrS7Rn1R3LerncmPJkaTdaRvMBDuYXo1JMMjOZ0bhWULpJZGxsBc5xDQBzJV1DEXEndwRofNepXY2sROqM21hFKCMmqY9xy1mXnPhquidHrWUWzlZVzMcZayoDGO7gwZPxcPctLhoppi2GCN0k9SRHExoy55J1wF1em2cqaGz0NC/qmOgjPWvdK1rd9xJdgk68hnwVLKsR6fFmkK28pFGje+oqY4GjWV4aHcSclc26RbiLjtVcZWHLBL1bP4W6D5BdNppbbaKyOasu9BFuE/34eQcEA4bnhx9FxS57v7RmYydk433YlbnD/EZ5Lk6XXFp8sysThFpli7Ulbv0W1bI6y4UQIFTUwt6gc3lrslo8SM4HPC0gjGhUsc5j2uY4tc05DgcEFcnicq2O3yXoseWuaGho1zka93mrMXepyRFNMxhOdyOQgErRIdvto44gyWriqQBgOqaaOV3/cRn4rzNt9tNICG3Lqh3QwsZ8gtOleZZzZvw/aFXIzq4KiQ8Qd1zlbXC4UezrDNdZWuqNdyijeDI8/iI+oPPXuC5zVbTX2rBFTd62QHiDO7HzWJc4k5JJJ5lR3VvyR1M2SGWbbDaPrbjWU1JG8jekleGRxMGgAz3DgOfvXSpbtYKKOKBt5oY6aBgjiYxzpCGjv3W8TqT4lcTa5m7rvb2dMLyST3+qs7E1uXU8Lg63dttrJTWmtZbrhNNXSQOjgLKZzWtcdM5cRyzyXJHcUAJOGjJ7grh1vrepfOaOoETRl0nVO3QPE4ws28rZFHJsurLvUs0Ny6nr20s7XGMkgEjUAkeS2as6SbjLI50dqt0RcSS5zHvOT5ux8FqtojulVP7FaGVMss2MxQAkux4Duytqh6Ldr6kB09NDDnX6erYCPTJWuYyrSitxnyMRW7aXqrhlhMtPFFMwskbFTMbvNPI6ZVhTbQ3mkpGUlJdKuCnZndjhlLAM8eC3H/4d2h6su9rte+ODOvdr67uFo10tlZabhLQXCB0NTC7D2O5fqPFZOMlyiuSKi5V1T/aK2pl/wASZzvmVQJb1QAyXk6+AXX6LoctxjY+qvdUS5gcWspmtIyAcauPesnTdEmzEbvpam5T+HWMb8mrRUzfgVc4o4ZGWDPWAkY0x3qOPDK7ftTsJspY9l7ncIrdUGaCA9U+WoeQHkhrdNAdSsb0P7O2esslbcbzQ0lSXVAjh9pAw0Nbk4yRxLh7lHZNbMr2kcZORtIH2QfNVHCaqmc9sZc5x4MavqGlt9iijDqK12rcyQHQ08ThkcsgFeLptHZtn+qbX1dNROlaXRtEeC4A4yA0d607B43exm9Qs7Lc+bHUs9HTNlntsoycdbO1wYT3AYA4eJVnLUSzaPd2RwaBgD0C6L0tbYUO0baCltdU6oih33yOLXNG8cAYz4D4rnLW6qJZ91PY1hNyjlrBDWkrZtmdnZrlWQQx07p55T9HCNB/E48gFjbNQTV1ZFDTwullkcGxxji5x4L6G2NsEGzdB1bS2WvmA9pnHM/cb+EfE69y6qIxrXW1l+H3ZyarUqCxkvdlNlaCwUzAI4p60gB8wjAA8GDkPHiVy3pnu9lr7hHT2xrH1UILZ5owN1xzoBjiRrqs10l7emlEtms030py2pnYeHexp+Z9O9aFs9slc76HTRxBlOD9JVTuDI2fzH5BMSk3JvcxojKXeaNWhic46BbLs5sndL5ITR0r3xt+vK7ssYPFx0C3WgsuzNiDS8C71Y+1Keqpmn5v+AU3Laaash6mnaKiCLQRsaIKSL0HH1Wteim95bfH7f8Ah2yqskt9i4tey9htI36yY3WoZ9aOA7lOw/ikPH0V9UbVRNiNNQNY6FhAMNI3q6ePJx2nc/MrVaamuF9pzUOqYZGxybrKQksZJgZ0xgd3iVVultrqe2iWukEUQcGtgZusY0nUdgeR1K7IaaK459Tx9Vp3LaTePz9TMMv08b3uqGtZ1cvUzRtH7o/ZPiDgjPf5qht86vuFqt9JQUMlTDIDN17GF5DzoWDHDxHPRa9BXsfGKt46zqmiCtYOMsJwGvHiNBnvDSsrYaytprky2wVDt90jere15DZGu+q7Hkoce0XS2cK00dNLtYR3Xgctqo3RSuZICHA4IKtnaLbOkOqoq7aKqqLfE5jS7EmRgOeNHOA5AnXC1N/FeJbHDwfT0T64KXB4RSUXMbkKQoRSD0NDqvYcTz1VML1z0C0iwVm5GDgg4yrqORwcMEadyto2vce04N/iOVe076KJwMrZqh33c7jfzK7ac+Lwaw+RkWslqo2VEUhiqIW7vHALeAx4q1qzW4+llncBz1wrwbSVEERjo4aWlacatjBdj+J2SsRW1k9U4vqJZJXHmTouy+2rp7reTqnZWo91vP7FrM85IJJPiVUtlDWXCpEVvpJamYDe3ImF5wOeArV/HQLoHRJSFtwq7g4kCGHq2n8T9PkHLzK4yttwjlrg7ZpGGi2A2pm1FmqG55yAM+ZCvIui/aZ47cFJF/HVxj5Ero1/2ipLBTQz1rZZOue5jGREZ0AJOvmF5se0UN9opaqmglgjjlEY6yQO3zjJ4AYxp711rR1ufRnc7FpK+vo6tzj20OzV02dnZFdKfqzIN6N7XBzXjvDhoVtezPRpFebLS3Oa89Q2cO+ibSlxGHEcS4A8FkuletD7ZaqLG9I6WSYd4GjfiQfctxtcRoqGgtrTumnhjhP8X2j/ANxKrDRxdjj4IpDTRdji+Ea1B0U2Nh/rF1rpP4I2M+eVd/8Axfsu6JzBLcmOPCXrmOx/LugH3rS7rt3f6m81EFrr5Iqd87mU8cbWjDc4aM4z3LrEMrmyRwzS772BsckhP1iAA5x9QSr1VVWZSXAhCqeUlwcGvVjmtG0c9nLmzSQzCNrmjR+cbpx4gjRd+prLZaV4jistra9uhd7Iw5IGp1B8VyGxyjaHpN9vlGYjVPqndwYzLgPg0LplZUTTUVWynkY2pfA9sbpH7rQ5wxqfUn0VdNQpRlLHBjVFYbLs7XbN0GjLtaYfCAA/5GrTukrb223bZqS2Wy4vqpZ5mdZhj2tDG5PFwHMNWu03RpXTSNZLdrdHvHHZMj//ANVo8rWslexj99ocQHYxvDvXPbKcFiUcZM5yfGDu3RtbobLstSysY1tVXM66eTHaLSTuNz3AYOO8q02r6SmWC7zWyK3GqkhDd+R0+43eLQcYAPDOOKr7OX6gvFvphQzxiVkTGOpXOAkYWtAwBzGmhC83rZ2w3mV8lxoXMq3/AFqiB5jkJ7yDlpPmF2djJ1LsjFtIylv2xtlRaaOsrbhb6SaaIPkg9qBMZJOmOPDHvXNtoZ6favpQpYqKRk9M+WngEjOD2tA3j/m9y83/AKOpaSmmq7NWisiiaXvgkZuSho1JGMh2Brpr4K26K4N7aOStcMijpnvB/E7sD/MT6Lll2spxrksMplYbTO3yXBrDJO/HVsDpHfwgE/ILiE9/27ucjjBU3l0bzkNga8DB5dkLp812ioYHVVRUspoo8AyPJwCdANNVi5tvrIBiS9vkHMRxSu+YC69RTDOHLGDnVjXEcnJLzPeo53Ul6mrhKMF0VVI8kZ1GQ4+qxwPLJwsptXdG3naK4XBhcY55iY94YO4NG59AFa2aidcbrSUTM5qJmR+84Xk8zwjqziOWd72PiFs2UtNKQGuFOJXj8T+2fmFzLpeuBrNrTAHZbSQRwjzxvH4uK6iJmS1YYzDYt7db4MGnyC4Lf643K9VtaTnrp3vHkScfDC9LVx7OuMTy9DN22ykbtsr0YTXW3w3C4XGKmp5270TI29a9w8dQB78rXNptm5rDeZaGR2+1pzHJjAew6h3u/Nbh0UbRufDPZJ36gGamyeY+u0eY19CtxuFLb7lVUVXWR789E4mIYyH51Ad4A6pXRGcMxM7tdZRe42cGN6O9mxYqMV9azFxqGdljhrTxnl4OcOPcNOZVTpC2x/YdEaChkxcahnacDrCw/Jx+A15hVdo9oo7Da5K6YiSokJbTxu/vJO8+A4n0HNcWqqqetnmrq6R0kkji5znHV7jyVrcQ7q5MdLCWrn28+PA8Nkc+fekOSTldaiqTQbFWOknxLO98k9Oxg3sRu4eGc50XH43OL+sPwXR9mrlQVljbQ3cuEED+sgkZkmJ54twNd131h45WuieX1c43PodPFdpgsZ6llSJKicPe6GT6aF3HqzpvDxB+Y8Va1FSKV7oquQ1Do2j2ck5YWkdlwHkry/RyQVn7YgmhqqaolcHFgIB07THA6jIWDnhD2uhjJk6tvXUxPF8R1LfMan0K73bJPq8S1sJQbX4zbrZc6OqgMdEx8Zjw58b26nOmc8/h5KltBLSz0EsEtbA2ameXiMSgkuxgtI7+71WrW2oropnVNC9lOwtLDLJgMA8zz56ar1S08X142e14Os85LIAfm5Q7pSj0pHDdDqSbPVsfVtnNRTU75YI2kTaYY5h+sCTpqFeMrC18cVA58zqV+/Tzg4PVHtFp8QdR45WTpbVNXQNnqniSlj4zVJ6ilj/hbplKi92C1OcaKAXOr/50jOrp2kfdaNXfBc0o9HvP7/wefOUpvCjn6G0UtHS7Q26pN0t9JH18Z364QNY6N3EPc7zGveuJ1kYjne1rg4AkAjgfJbDeNqK26PxXVTnQg5ELOzGPANGi1qZ4c8lucZ0yvP1c4S3WEdPs/T20p9bzn9imUQovOZ6ZCIpx4qAAvbXY5LzkDlnzQFaR2BUDnOIaMkngArxtK6M4qpmwaasAy73cvVWbZXNGG6eS9GRzwN8knvJXTCUVzuy8WlyXZfSRNxFG5zvvPP5K1mkc/u8gpY7Qs3QSfUr26F0bWvdjtDsjOvHHorylKa2WES25FruneA711TYhnsOzkRIw6pldMf4R2W/Jx9VzGnjdLOGtGXHRo8ToF1GECN0NHG/EcTWxA+DRgn4Ert9lUKU3N8I7vZ1eZuXkW22dlr79U0fs89HHTQQ4BlnAO845doMnuHosnY6cWm1U1ujkZK9hc572A4e9x1xnwwM+C1mbbK2scRFSVcuObpWtB9wKxN02rrKuCSGjpxSxPGHuaS55HdvHgPIBbdrpKpyti3KRr22mrm7E8tmVrKyO+7fUoa4SUlIWjPItjG870Jz71uQuI6x0kuX74dvAOx9YEHUcOK59sPBuMrq13EBsLP5jk/BvxWS2kuc1DZ2immfDNUTYD43brtxo1183D3K+mcYaaeosXJWqWKpWy8TO0VtsdDUxzUVpiZUMcDG+SR8ha7kQCcZ9FZ7T7VRW2mnpqeZktfI10ZDDvCHOhJPDe46D1UR1Lqi30VSXkulp2OLidS4DdJ97Vpu2cAiv88jW7rKhrZ2/zDJ+OU1slp9Op0xwpEX/ANqrNaxkzPR7GYYrhXnQkMp2HzO874NHvWfvO0DLPQxVEsDqh80jmMYJNzgASc4PeFh9n4zS2GlaRjrS6c+pwPg1XVxp7ZdGUza9lVmna4ARStaCSck6tJ7h6K1NFsNElV7z3+Zh0uNaS5MXP0gVBikbS2+CJ7mOaHule4tyCMjUDOq1uyWuW8XBtJDJHGS1znSSZ3WNaMknAJW6U1ksBlaP2bK6MZc8yVTjhoGSeyByBWA2OrKanuVUJXxwe0QlkTpHYa07wOCeWQMZK8y6i3toR1Mufocs1LPeK9x2QbbbbUVxu8L3QNDgyOJ4yS4AAE47/gr/AGEv96qbpHRTVclRQsje+Vsw391oB4OOrdcAa81mmuqGxuI9nMTsZ6x8TmnHA9o4VN9zZGwtmudDEzi5jZ2Y9zM5XW9HXXYpQniK9TnnL0M3XXEUlquFXvDMNLIW6/aI3W/FwWr9HjPZbJWVJ0dU1DYwfwsbk/Fw9yw+1G0kNXS/s62l7oXODp53N3esI4NaOIaOOupOOGFfWnaSyUFkoqSU1rpYmuMgjhbgvc4k6l3kOHJZS1NMtWpN92K/cxcZdHHJn9pqOpvdmjoqOamY41HWSmaYMwGtw3z1cfctah6PKpx+lu9tb4MMjz8Gq4ftlaWfuqCulP452M+TSqP/AB6I3B1PaIgWnI66oe75YVb56K2bnKTbMktTFYgjWr/bP2Pd6m3mds7qd+46RgIBONePuWY6OYA7aEVTvq0kL5v5sbrfi4LX7jUy1lbPV1H72okdK7He45V7ZrldLU2WS1SOj64Br3Nja7ONcag4XnVuMbU8bI6LYzlS4p7tHUbjcBR2O5VQdh0dM5rD+J/YH+ZcaPFZyqut8uzDTV9fM+FxyWSPDW6ajTRYMjUrfWX9vJSSwYaHTuiLUnlvyLy1V09sr6eupXbs0Egew+I/JdgZtJYZYY6t11poY5GCR0JcTJHpkt3ccRwHouO0DqUPcyuEvVkaOjAJafI8Qrl8FszltweW9xgdlNPfKqPdaK6zS16hrryseSL2/wB3n2lvD6h30dOwbsMZOkMY/Pme8lYqR5qJmxwNcY26MaBqfHzKq1c9O2EU9AXlrtZZHtwXnkAO5Wsb3MILXEEcCDghVcsvGc+Z01wUYpRWEuCqCAMYVaCd0egcQHLzVQOpcRTNeyoH143NxgEAjXnnKonTU/WB+C0jY4Syi8cPc6BdGCfZq3m2xf1eQkz8XP64DB3j8vDC1+OKsjYxrWFj4Zd+OQ8Wd4x7ldbP7QuoqIwQ176WRxy4bocx2OGcjQq/rtsWsYHxUNC2sI7VSDv58WsOgPnlevmDh1t7ej+p6zVNkVOUsPBRorC400dTXbsEDRj2itdiNvgxnP8A3opq75ara4GhgNwqG/Vqa1uI2/wRDj648lq91vdVcJutqZpJZOAc92SPLkPRYxznPOXFcdvtCMe7X+33OO6cGumC2Mtdr/W3OUSVtTJO4fVDjhrP4WjRvoFi3yyPOS4rxgISvOsunPl7HOopEKERc5YFERVJIREUAlEUhXRAwVWi1ODwzw5KlvYPBC4k93ktItJkozUT42MeGwRExbrnYOCRnh45WPqpzI52GBgyeyBjHgrcOwdSSoJJ8l02alzj0rY0la5LBnNkaYzXaFxblsZMx/lGnxIW1XEy0VprauRr27sJYxxBGXO7I+ZWnWyerggfNbqp9POwbsm7JuFzSeXqvD562tlY24VcssW8N7fmJHxK7dPqHVQ64R3l4nbRqFVS4KO78THNc6LdkbjJ4ZGVMtRNPgSSOcBwHL3Kvc2xNqjHA9r44wGh7To7vPvVpwOi8mzqg3BPY4HmLccm3WO4Wyjs0UM9buSF7pJGNic45OABwxwHxWL2mucFwqKdtI97oIYt0F7d0lxJJOPd7li5ZIn4IicHY7Xa0JXjrBuOaGDXmTqF1WaucqVTldK9DeeolKtV7YNit+0kFLaqeknpZpZId4Nc2UNbgnOOBPesffruLu6nc2m6nqIzHnf3iRkkZ0HeVjC8lobgaeCjfdggHQ8VlZq7J1quT7q9Ckr7JQUG9jYBtXWshjijpKJjY2BjT1JccAYHElUDtReM5jqGxf4cLG/ksKXOPElQQ4HBBB7iqy1drWOp4+JV22PxMlUXq7VTXNnuNS5rhhzTKQCO7Cx7g1ryN7IHML1PTT05aJ4nxlwyN5uMhexRVBhM3V4jEfWbxOm7nd+azk5yeGnkzbfiUiGfe/8AFS3q89ovx4BVaOk9q6z6aKIRtLzv54DjjAKt3ABxAOQDx71V5STwR6Ht7mnRjd0eJyVLpGk5EbR6lXFppI6ytbFPKYocF0kgGd0Af+lWu9uitzaaMTdZO9jnTBv1WkOIwDz4HVWUJuPX4FXKKko+Jj9/HBrfcvQmeOGB5ALLR0NEy1umn1c+AvbKJRpJnAYG8/HP/u0tElNFUSOq44nxiJ5DZQTlwHZAx44Rxkmk3yV6002lnBZSSPkcDI4uIGNe5QCcYycK7o5YHXOCWra1sHXNdI1jNN3OSAF6gqYRdWVc9O2SETiR8IAAc3eyW+7RRjO5LeNsFoWObjeaRkZGRxV1S26sqmxup6WWRskvVMc1uhfjO7nhnGuFkb9eW3GCGnjNRKyOWSXrqkjfO9jsgDRrQBwHPK923aWottAKKCCN0e7JnfJP0jtBIByc0DA8yrqKzyZynY4pqO5gsar02F7ziNjnH8IJRrcnCycVTWSDqvapxphoEhACRjktObiWcdsrpD9HRVDvKJ36K4bZbhjLqcs8ZHtb8yqL+uLiJHPJ/E4lVG0z8bxbujvwtIwRSU35oq/sydpcZKmkYSMEuqWuPwyqbqBjfrVtLw4NLj8mqhKXN714aQ/Rz8aEg4zr3K+YEpS8z1JDCD/aQ7+GM/nhUX7n33n0Usw47rjugnjjgqbt3IwCNNdeJWM2vI1SYy3dxj1QgjGQRkZHihAAaQck8fBHve4ND3OIaMNBPALPgsRlQmFCjICIoVcglFCKpIREQEoiKyICZRSDjgpB7ZE9+ugHe44CuI2UkY+mlfIfuxDH/kf0VqSXHU581cwUxe0lzdPvE4A/Vb1LLxFZLx52R6dUtxu0tLHH+J3bd7z+ir0tBWVj2nce/JwrmiFFCQZCXkdww33rNwbWMoG7lDBG0/fA195/RelVRW97Z/ojqrrg97ZYXoY92x1zYC+aIRR8nSODR8Vj57ZFTktfUQOd/ijCylxulxvUEkzXOc5mr8ZJwtae15JySSmoVMEuiOc+JF/Yx/xp/FlV1NFnWqhH8IcfyVGZkbMdXIXnn2cLyQ7OOa8kHmvNm01sjlb9C8tZpY5+trC1zGkAMLd7OeZHcB+Sp0r4Ya9kjzvRMk3tBnIB00VtgqMKvaYSWONyMlV7o/ad4uL2b2Sd3dJ79FUNW43D2wgOd1vWYPnlWyKnW1x8QXVbVCpMe7EI2sBHHLnEnJJPMqZLhUPpzAXARFjWbo4Ybw+OqtER2TbbzyQemSvY17WOwHt3XeIzn8l4UoqZySSHObndJGRg4PEISTxPBQikglEC9BhPAKQQF6AydF7ZFr2jhXDI9Oy3dHeeJV0mUlNIt90tPiqjYnPdw1PJZW32eesIMbCGZ1e4aLMxW2GmcIaeN1RU4+yOHieQHmt4USay+Djt1kIPC3ZrraMxN3pND4q4o6d5mEoBw05aO8rZ6LZyateSQH7v1n8I2evPzV8LbDSNLaMCSRo7c7tGt78Z0Hmt40Pk4LPaMPdW7NYNIwb01UN3XUcz/qsdW1RLiGgNaNAzjhX16r4mSFkD+tfwMvAD+EfnxPgsE92Qc6k8PBZ2SS2R2aeEpJSkU3uzkuGeS8A4Oo0VSN7WPzJH1jcEbpcRrjQ6KiTzPFc7Z3o9EYZvbwBzw5nxVMjQHIQuyocQTpnHiqNlkFGcoioSERFDAUKUKgkhERQAiIgJREViAvQbnicBeUyrLAKzZGRjsMy77ztfgodO9xy5xJHDKpKVftJcInLPRe53Ekqowc8qkDjkvbXYV4epBsOz9cbdVtqGND2EbssZ5hbDe9lIqqmbdbMQ+mk1cwfYPctHp5ix2Qf9VtezO0ktskHVdqFx+kidqHDyXtaecLIdDPS01sJR7Kzj6GuT0ToyQ5pGOI5j/RWckOM59PFdbq7TbdpGCotrhFUEZ6snXPh3/NaVc7PPRyOiqI9zXjjQ/p6JbolL3RdopR3jujU3twvGFlaqgfGA7HZPA5yD6qxkiczi0heXbp5Qe6OCUHF7lEDKgtwqgHcoLe9YuKwVKZUKoGk8sr0Gd7Vn2bZGSjhAFXETTwB96qNpgeAf8FZUSZGUWwaTyXoR54kDzKvY7bPKfo4ZHK9isFRxl6mEd8sgCutPLyMpXQjyzEBkbeZcfBVmNc7RrN0LP09rs0JzW3QOx9imZvfFZiivVgtTgbfazLNyknAcc+AOVrGheLRyW6tpdyLk/l9TB2jZe53HD4qZzYucsvZaPUrYabZ+gou09xuE4Goi0iafFx095XutvN3uOHyQtij4t9oOno06fBUQwThslxqZ6rd+rE07rB+noF0QjCPurJ5tt18/feF5L7/+F+3NQ4QtJmcdBTUWjf5pMf5R6rLUdBFTtDKoMznIoqThn8TufqSsDJe4qWIxMLYWc2Q6Z83cSsVW7TSCIx030TDx3Tq7zPFXdkVvJnJ/TXW92Cwvz8/6bld7zT08XV1L2MY3hSwHT+YrRr3fai4AxxfR07fsMBDR3Z7z5rDVFUZO1I8+AVrJO97GtLiGN+qM6Lns1Dlsj09J7NhT3nuyrFV9W7L4o5BhwIfnXPM47laOPEZUuLTnBIPLTiqROq5XI9aMUtz0Tx5ryXuLQwuJaCcDuUZUKrZokF5UoVRkkIiKAERFAGVClQoJCIigBERASiIpAREUogKQoRSD0NMooB70V4ywCo0nGeWVXjl3SCDwOmFaL1vHjlbQtceCU2jYqC8zUxD45N14PofMLcKDa2GsgENzhZK3gd4Z+K5i2QB3PdB4Z1VZlQQBr5YXpVa9rae520a2dXqjpktptVcOtttUaZzuR1af9+KwtfsxWRhxdRNmZ/zaV4+XD5LWqe6ywuBbI4EfaacH/X1WYotq6yD+8a/wd2T7xou1amixYf7nZ/U6W731gx1TZ2tOkpjP3Z4y34jIVjJbaluSxu+BzjeHfJbj/wAZQyN/rtI4/iLQ74rybts5V6yxtY488Y+YKylptNPiSX6lJaXTS9yxfQ0aSGaM9tjh/EwrxvuHMe8hbs9tgf8Auq5zPDOfzVrNQWqU6XOID8QK5p+z3/rJHNPQtcST/VGqiWTkXe8qo2ao5SPH8xWaktNvGS260w/lcrd1Db2HtXeE/wAELisJaOyPLXzRzT0s1zj5r7lm01D9HSyY83fqvbKZpOS4k+Q/UquIbazOK6pkP/TpgPmVTfLSt0aap38b2t+So6MctHNOuS8V+fAuoKaPGsef8SQgfDCvoZ4KZvZqY4j3U7AHe/isC+pi+yxvq4uVF1Sfs6DwGFXqhHxOaWnlPlmfkusMW8Y4i5x+3Id4rH1N4qJeLsDzysW6QuOV58VnK1vgtDS1x3wXElU951Oq8CTQ5+KpL0N3n7gs85N+lLg9FxecleXHTC8ueeA0HcvOdFXJKRJUHxUEqCVXJbBOccOajKhFGSScqERQAiIgCIigkIUQqAQiIgCIigE5RQpUgIiKSAiIpAREQEuJJ1JONEBwoRTkE5UkY5g+S8plMg9A4K99YfNUkyrqbQLhsuBoSPJC7PNpVDKZVu1ZOSoT4H0Ubx7yqeVOT3qO0IKgkd94qetf9/4qlkqMqO0YKpcTxf8AEqOxzcfQKmir1NjBUy3kCfMqd7uACphMpkjB63kyvKZTJOD1lQSoyoUZBOdUJUIoAREQBERAEREAREQBERQSMonNFAIREQBERAFKKEBKIikgIiISEREICIikBERQAiImSQiIpICImVGSQiImSAiIpAREQBERQAiIhIREUkBERQAiIgCIiEhERAERFACBFCAkooRASoREAUqEQEoiIAiIpAREQBERCAiIhIRQigBSoRASiIgIREQEoihASihEAREQBSiIAiIpAREQBERAEREARMooARFCAIiIAiIoAREQBERAFKKFIJRQiAlEChASihEAREQBERQAiIgCIiAIiIAiIgCIiAIiICcqERAFKhFIJRAoQEooRASoREBKKEQBERAERFACIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIgCIiAIiIAiIpAREUAIiIAiIgP//Z]]

local function b64decode(data)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, 64 do lookup[chars:sub(i, i)] = i - 1 end
	data = data:gsub("[^%w%+/=]", "")
	local out = {}
	for i = 1, #data, 4 do
		local a = lookup[data:sub(i, i)]
		local b = lookup[data:sub(i + 1, i + 1)]
		local c = lookup[data:sub(i + 2, i + 2)]
		local d = lookup[data:sub(i + 3, i + 3)]
		local n = a * 262144 + b * 4096 + (c or 0) * 64 + (d or 0)
		out[#out + 1] = string.char(math.floor(n / 65536) % 256)
		if c then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
		if d then out[#out + 1] = string.char(n % 256) end
	end
	return table.concat(out)
end

local bgImage = Instance.new("ImageLabel", frame)
bgImage.Size = UDim2.fromScale(1, 1)
bgImage.BackgroundTransparency = 1
bgImage.ImageTransparency = 0.45
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ZIndex = 0
Instance.new("UICorner", bgImage).CornerRadius = UDim.new(0, 12)
task.spawn(function()
	if not (writefile and getcustomasset) then return end
	pcall(function()
		writefile("tuan_pvp_logo.jpg", b64decode(LOGO_B64))
		bgImage.Image = getcustomasset("tuan_pvp_logo.jpg")
	end)
end)

-- thanh tiêu đề + avatar
local bar = Instance.new("Frame", frame)
bar.Size = UDim2.new(1, 0, 0, 34)
bar.BackgroundColor3 = PANEL
bar.BackgroundTransparency = 0.25
bar.BorderSizePixel = 0
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 12)

local THUMB = "rbxthumb://type=AvatarHeadShot&id=" .. lp.UserId .. "&w=150&h=150"
local avatar = Instance.new("ImageLabel", bar)
avatar.Size = UDim2.fromOffset(26, 26)
avatar.Position = UDim2.fromOffset(8, 4)
avatar.BackgroundColor3 = BTN_OFF
avatar.BorderSizePixel = 0
avatar.Image = THUMB
Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", avatar)
	st.Color = ACCENT
	st.Thickness = 1.5
end

local title = Instance.new("TextLabel", bar)
title.Size = UDim2.new(1, -90, 1, 0)
title.Position = UDim2.fromOffset(42, 0)
title.BackgroundTransparency = 1
title.Text = "TUAN MOD GAME •  " .. lp.DisplayName
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextTruncate = Enum.TextTruncate.AtEnd

local mini = Instance.new("TextButton", bar)
mini.Size = UDim2.fromOffset(28, 22)
mini.Position = UDim2.new(1, -34, 0, 6)
mini.Text = "-"
mini.BackgroundColor3 = BTN_OFF
mini.TextColor3 = Color3.new(1, 1, 1)
mini.Font = Enum.Font.GothamBold
mini.TextSize = 16
Instance.new("UICorner", mini)

-- nút avatar nổi: bấm để ẩn/hiện menu, kéo để dời chỗ
local toggleBtn = Instance.new("ImageButton", gui)
toggleBtn.Size = UDim2.fromOffset(46, 46)
toggleBtn.Position = UDim2.new(0, 12, 0.5, -23)
toggleBtn.BackgroundColor3 = BTN_OFF
toggleBtn.Image = THUMB
toggleBtn.AutoButtonColor = false
toggleBtn.ZIndex = 20
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", toggleBtn)
	st.Color = ACCENT
	st.Thickness = 2
end
do
	local dragging, moved, startPos, startInput = false, false, nil, nil
	toggleBtn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, toggleBtn.Position, i.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				toggleBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then frame.Visible = not frame.Visible end
		end
	end)
end

-- thanh bên + nội dung
local sidebar = Instance.new("Frame", frame)
sidebar.Position = UDim2.fromOffset(8, 42)
sidebar.Size = UDim2.new(0, 96, 1, -50)
sidebar.BackgroundColor3 = PANEL
sidebar.BackgroundTransparency = 0.35
sidebar.BorderSizePixel = 0
Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
do
	local l = Instance.new("UIListLayout", sidebar)
	l.Padding = UDim.new(0, 6)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	Instance.new("UIPadding", sidebar).PaddingTop = UDim.new(0, 8)
end

local body = Instance.new("Frame", frame)
body.Position = UDim2.fromOffset(112, 42)
body.Size = UDim2.new(1, -120, 1, -50)
body.BackgroundTransparency = 1

local pageLayouts = {}
local listPages = {}
local function makePage(isList)
	local p = Instance.new("ScrollingFrame", body)
	p.Size = UDim2.new(1, 0, 1, -38)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 6
	p.ScrollBarImageColor3 = ACCENT
	p.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	p.ScrollingDirection = Enum.ScrollingDirection.Y
	p.AutomaticCanvasSize = Enum.AutomaticSize.None
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	local g
	if isList then
		g = Instance.new("UIListLayout", p)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Padding = UDim.new(0, 6)
		listPages[p] = true
	else
		g = Instance.new("UIGridLayout", p)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.CellPadding = UDim2.fromOffset(6, 6)
		g.CellSize = UDim2.new(0.5, -9, 0, 40)
	end
	pageLayouts[p] = g
	local function refresh() p.CanvasSize = UDim2.fromOffset(0, g.AbsoluteContentSize.Y + 8) end
	g:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refresh)
	refresh()
	return p
end

local pageAim, pageEsp, pageMove, pageCombo = makePage(), makePage(), makePage(), makePage(true)
pageEsp.Visible = false
pageMove.Visible = false
pageCombo.Visible = false
local list = pageAim

local tabs = {}
local function selectPage(page)
	for _, t in ipairs(tabs) do
		local on = t.page == page
		t.page.Visible = on
		t.btn.BackgroundColor3 = on and ACCENT or BTN_OFF
	end
	task.defer(function()
		local g = pageLayouts[page]
		if g then page.CanvasSize = UDim2.fromOffset(0, g.AbsoluteContentSize.Y + 8) end
	end)
end
local function makeTab(text, page)
	local b = Instance.new("TextButton", sidebar)
	b.Size = UDim2.new(1, -12, 0, 34)
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = BTN_OFF
	Instance.new("UICorner", b)
	tabs[#tabs + 1] = { btn = b, page = page }
	b.MouseButton1Click:Connect(function() selectPage(page) end)
end
makeTab("Aim", pageAim)
makeTab("ESP", pageEsp)
makeTab("Di chuyển", pageMove)
makeTab("Combo", pageCombo)
selectPage(pageAim)

local minimized = false
mini.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	sidebar.Visible = not minimized
	frame.Size = minimized and UDim2.fromOffset(W, 34) or UDim2.fromOffset(W, H)
	mini.Text = minimized and "+" or "-"
end)

-- kéo menu bằng thanh tiêu đề
do
	local dragging, startPos, startInput
	bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startPos, startInput = true, frame.Position, i.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
end

local order = 0
local function addToggle(name, key, store, onChange)
	store = store or CFG
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	if listPages[list] then b.Size = UDim2.new(1, -6, 0, 40) end
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 12
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Text = name
	b.BackgroundTransparency = 0.15
	Instance.new("UICorner", b)
	local pad = Instance.new("UIPadding", b)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 22)
	local dot = Instance.new("Frame", b)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.AnchorPoint = Vector2.new(1, 0.5)
	dot.Position = UDim2.new(1, 8, 0.5, 0)
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local function paint()
		b.BackgroundColor3 = store[key] and BTN_ON or BTN_OFF
		dot.BackgroundColor3 = store[key] and Color3.fromRGB(110, 255, 170) or Color3.fromRGB(120, 120, 135)
	end
	paint()
	b.MouseButton1Click:Connect(function()
		store[key] = not store[key]
		paint()
		if onChange then pcall(onChange, store[key]) end
	end)
end

-- thanh kéo chỉnh giá trị
local function addSlider(label, key, minV, maxV, step, store, onChange)
	store = store or CFG
	order += 1
	local pg = list
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	if listPages[list] then row.Size = UDim2.new(1, -6, 0, 40) end
	row.BackgroundColor3 = BTN_OFF
	row.BackgroundTransparency = 0.15
	Instance.new("UICorner", row)

	local lbl = Instance.new("TextLabel", row)
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, -12, 0, 16)
	lbl.Position = UDim2.fromOffset(8, 3)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 12
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local track = Instance.new("Frame", row)
	track.Position = UDim2.new(0, 12, 1, -13)
	track.Size = UDim2.new(1, -24, 0, 6)
	track.BackgroundColor3 = PANEL
	track.BorderSizePixel = 0
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame", track)
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local knob = Instance.new("Frame", track)
	knob.Size = UDim2.fromOffset(14, 14)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local function refresh()
		local rel = (store[key] - minV) / (maxV - minV)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		lbl.Text = label .. ": " .. tostring(store[key])
	end
	refresh()

	local function setFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = minV + rel * (maxV - minV)
		v = math.floor(v / step + 0.5) * step
		store[key] = math.clamp(math.floor(v * 100 + 0.5) / 100, minV, maxV)
		refresh()
		if onChange then pcall(onChange, store[key]) end
	end

	local hit = Instance.new("TextButton", row)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Position = UDim2.new(0, 4, 1, -28)
	hit.Size = UDim2.new(1, -8, 0, 28)
	local dragging = false
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			pg.ScrollingEnabled = false
			setFromX(i.Position.X)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			setFromX(i.Position.X)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			pg.ScrollingEnabled = true
		end
	end)
end

-- khung trạng thái
local dbgLabel = Instance.new("TextLabel", body)
dbgLabel.Position = UDim2.new(0, 0, 1, -34)
dbgLabel.Size = UDim2.new(1, 0, 0, 34)
dbgLabel.BackgroundColor3 = PANEL
dbgLabel.BackgroundTransparency = 0.25
dbgLabel.TextColor3 = Color3.fromRGB(215, 205, 255)
dbgLabel.Font = Enum.Font.Code
dbgLabel.TextSize = 11
dbgLabel.TextWrapped = true
dbgLabel.TextXAlignment = Enum.TextXAlignment.Left
dbgLabel.TextYAlignment = Enum.TextYAlignment.Top
dbgLabel.Text = ""
Instance.new("UICorner", dbgLabel)
do
	local pd = Instance.new("UIPadding", dbgLabel)
	pd.PaddingLeft = UDim.new(0, 8)
	pd.PaddingTop = UDim.new(0, 3)
end

--================= TIỆN ÍCH CHUNG =================--
local cachedPing, lastPingAt = 0.06, 0
local function pingSec()
	local now = os.clock()
	if now - lastPingAt < 0.5 then return cachedPing end
	lastPingAt = now
	local ok, ms = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	cachedPing = (ok and type(ms) == "number" and ms > 0) and math.clamp(ms / 1000, 0.03, 0.16) or 0.06
	return cachedPing
end

local function validChar(model)
	if not model or not model.Parent then return false end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 then return false end
	return true, hum, root
end

-- đồng đội: theo cách của Blox Fruits (tag Ally, phe Marines, team)
local function isTeammate(plr)
	local okAlly, ally = pcall(function()
		return lp:HasTag("Ally" .. plr.Name) and plr:HasTag("Ally" .. lp.Name)
	end)
	if okAlly and ally then return true end
	local t1 = lp.Team and lp.Team.Name or nil
	local t2 = plr.Team and plr.Team.Name or nil
	if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
		return t1 == "Marines" and t2 == "Marines"
	end
	if lp.Neutral or plr.Neutral then return false end
	if lp.Team ~= nil and plr.Team ~= nil and lp.Team == plr.Team then return true end
	return false
end

local function screenCenter(cam)
	if UIS.TouchEnabled and not UIS.MouseEnabled then
		local vp = cam.ViewportSize
		return Vector2.new(vp.X / 2, vp.Y / 2)
	end
	return UIS:GetMouseLocation()
end

--================= ESP: BOX / LINE / MÁU =================--
local esp = {}

local function newEsp()
	local o = {}
	o.box = Instance.new("Frame", espGui)
	o.box.BackgroundTransparency = 1
	o.box.BorderSizePixel = 0
	o.boxStroke = Instance.new("UIStroke", o.box)
	o.boxStroke.Thickness = 1.5

	o.line = Instance.new("Frame", espGui)
	o.line.AnchorPoint = Vector2.new(0.5, 0.5)
	o.line.BorderSizePixel = 0

	o.hpBack = Instance.new("Frame", espGui)
	o.hpBack.BackgroundColor3 = Color3.new(0, 0, 0)
	o.hpBack.BackgroundTransparency = 0.35
	o.hpBack.BorderSizePixel = 0
	o.hpFill = Instance.new("Frame", o.hpBack)
	o.hpFill.AnchorPoint = Vector2.new(0, 1)
	o.hpFill.Position = UDim2.fromScale(0, 1)
	o.hpFill.BorderSizePixel = 0
	o.hpText = Instance.new("TextLabel", espGui)
	o.hpText.BackgroundTransparency = 1
	o.hpText.Font = Enum.Font.GothamBold
	o.hpText.TextSize = 10
	o.hpText.TextColor3 = Color3.new(1, 1, 1)
	o.hpText.TextStrokeTransparency = 0.3
	o.hpText.AnchorPoint = Vector2.new(0.5, 0)
	o.hpText.Size = UDim2.fromOffset(80, 12)

	o.name = Instance.new("TextLabel", espGui)
	o.name.AnchorPoint = Vector2.new(0.5, 1)
	o.name.Size = UDim2.fromOffset(170, 14)
	o.name.BackgroundTransparency = 1
	o.name.Font = Enum.Font.GothamBold
	o.name.TextSize = 12
	o.name.TextStrokeTransparency = 0.3
	return o
end

local function hideEsp(o)
	o.box.Visible = false
	o.line.Visible = false
	o.hpBack.Visible = false
	o.hpText.Visible = false
	o.name.Visible = false
end

local function removeEsp(plr)
	local o = esp[plr]
	if not o then return end
	for _, k in ipairs({ "box", "line", "hpBack", "hpText", "name" }) do pcall(function() o[k]:Destroy() end) end
	esp[plr] = nil
end
connect(Players.PlayerRemoving, removeEsp)

--================= NGẮM: CHỌN MỤC TIÊU + DỰ ĐOÁN =================--
local target = { model = nil, hum = nil, part = nil, pos = nil, dist = 0, score = 0 }
local lastCastAt = 0

local motion = { part = nil, prev = Vector3.zero, smooth = Vector3.zero, accel = Vector3.zero, last = 0 }
local function predicted(part, localRoot)
	local pos = part.Position
	if not CFG.Predict then return pos end
	local now = os.clock()
	local vel = part.AssemblyLinearVelocity
	if motion.part ~= part or (now - motion.last) > 0.25 then
		motion.part, motion.prev, motion.smooth, motion.accel, motion.last = part, vel, vel, Vector3.zero, now
	else
		local dt = math.max(0.004, now - motion.last)
		local alpha = math.clamp(dt * 20, 0.18, 0.78)
		local sv = motion.smooth:Lerp(vel, alpha)
		local ra = (sv - motion.prev) / dt
		local ha = Vector3.new(ra.X, 0, ra.Z)
		if ha.Magnitude > 140 then ha = ha.Unit * 140 end
		motion.prev, motion.smooth, motion.accel, motion.last = sv, sv, ha, now
	end
	local horiz = Vector3.new(motion.smooth.X, 0, motion.smooth.Z).Magnitude
	if horiz <= 1 or motion.smooth.Magnitude >= 280 then return pos end
	local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 40
	local travel = math.clamp(dist / 250, 0, 0.20)
	local lead = math.clamp((pingSec() + 0.04 + travel) * math.clamp(CFG.PredictStrength, 0.3, 2.0), 0.04, 0.34)
	if horiz > 65 then lead = lead * 0.35 end
	local hl = Vector3.new(motion.smooth.X, 0, motion.smooth.Z) * lead + motion.accel * (0.28 * lead * lead)
	local vl = math.clamp(motion.smooth.Y * 0.045, -2.5, 2.5)
	return Vector3.new(pos.X + hl.X, pos.Y + vl, pos.Z + hl.Z)
end

local function findTarget()
	local alive, _, localRoot = validChar(lp.Character)
	if not alive then return nil end
	local cam = Workspace.CurrentCamera
	local center = cam and screenCenter(cam)
	local best, bestScore

	local function consider(model)
		local ok, hum, root = validChar(model)
		if not ok then return end
		local aimPart = model:FindFirstChild("HumanoidRootPart") or root
		local dist = (localRoot.Position - root.Position).Magnitude
		if dist > CFG.Range then return end
		local score = dist
		if CFG.Crosshair and cam then
			local vp, on = cam:WorldToViewportPoint(aimPart.Position)
			if not on or vp.Z <= 0 then return end
			local sd = (Vector2.new(vp.X, vp.Y) - center).Magnitude
			if sd > CFG.Fov then return end
			score = sd + dist * 0.08
		end
		if not bestScore or score < bestScore then
			bestScore = score
			best = { model = model, hum = hum, part = aimPart, dist = dist, score = score }
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and not (CFG.IgnoreTeam and isTeammate(plr)) then consider(plr.Character) end
	end
	if CFG.NPC then
		local enemies = Workspace:FindFirstChild("Enemies")
		if enemies then
			for _, npc in ipairs(enemies:GetChildren()) do
				if npc:IsA("Model") then consider(npc) end
			end
		end
	end
	return best
end

--================= SILENT AIM (theo cách của MarciPvP) =================--
-- Blox Fruits đọc vị trí chuột từ module ReplicatedStorage.Mouse, nên ghi đè Hit/Target ở đó;
-- thêm hook __index cho Mouse và ghi MousePos của vũ khí đang cầm.
genv.__TUAN_SILENT = genv.__TUAN_SILENT or { Active = false, TargetPos = nil, TargetPart = nil, OriginPos = nil }
local silent = genv.__TUAN_SILENT
silent.Active = false

local bfMouse
pcall(function()
	local m = ReplicatedStorage:FindFirstChild("Mouse")
	if m and m:IsA("ModuleScript") then
		local t = require(m)
		if type(t) == "table" then bfMouse = t end
	end
end)

local function aimCFrame(aimPos, originPos)
	if originPos then
		local d = aimPos - originPos
		if d.Magnitude > 0.05 then return CFrame.lookAt(aimPos, aimPos + d.Unit) end
	end
	return CFrame.new(aimPos)
end

-- hook hàm updateMouse của game (cần filtergc + hookfunction)
local hookUpdate = false
if bfMouse and not genv.__TUAN_UPDATE_HOOK and type(filtergc) == "function" and type(hookfunction) == "function" then
	pcall(function()
		local fn = filtergc("function", { Name = "updateMouse" }, true)
		if type(fn) == "function" then
			local orig
			orig = hookfunction(fn, function(...)
				orig(...)
				local s = genv.__TUAN_SILENT
				if s and s.Active and s.TargetPos then
					bfMouse.Hit = aimCFrame(s.TargetPos, s.OriginPos)
					if s.TargetPart and s.TargetPart.Parent then bfMouse.Target = s.TargetPart end
				end
			end)
			genv.__TUAN_UPDATE_HOOK = true
		end
	end)
end
hookUpdate = genv.__TUAN_UPDATE_HOOK == true

-- hook __index của chuột (Hit / Target / Origin / UnitRay)
local localMouse = lp:GetMouse()
genv.__TUAN_INDEX_HANDLER = function(self, key)
	local s = genv.__TUAN_SILENT
	if not s or not s.Active or not s.TargetPos or not rawequal(self, localMouse) then return nil end
	if key == "Hit" then
		return aimCFrame(s.TargetPos, s.OriginPos)
	elseif key == "Target" and s.TargetPart and s.TargetPart.Parent then
		return s.TargetPart
	elseif key == "Origin" and s.OriginPos then
		return aimCFrame(s.OriginPos, s.TargetPos)
	elseif key == "UnitRay" then
		local cam = Workspace.CurrentCamera
		local o = (cam and cam.CFrame.Position) or s.OriginPos or Vector3.zero
		local d = s.TargetPos - o
		if d.Magnitude > 0.05 then return Ray.new(o, d.Unit) end
	end
	return nil
end
if not genv.__TUAN_INDEX_HOOKED and type(hookmetamethod) == "function" and type(checkcaller) == "function" then
	local origIndex
	local ok = pcall(function()
		local fn = function(self, key)
			local s = genv.__TUAN_SILENT
			if s and s.Active and not checkcaller() and genv.__TUAN_INDEX_HANDLER then
				local ov = genv.__TUAN_INDEX_HANDLER(self, key)
				if ov ~= nil then return ov end
			end
			return origIndex(self, key)
		end
		origIndex = hookmetamethod(game, "__index", (type(newcclosure) == "function" and newcclosure(fn)) or fn)
	end)
	if ok then genv.__TUAN_INDEX_HOOKED = true end
end
local hookIndex = genv.__TUAN_INDEX_HOOKED == true

local hookStatus = "Mouse:" .. (bfMouse and "OK" or "không") .. " updateMouse:" .. (hookUpdate and "OK" or "không") .. " __index:" .. (hookIndex and "OK" or "không")
dbgLabel.Text = hookStatus

-- ghi đè sau khi game cập nhật chuột (priority rất muộn)
pcall(function() RunService:UnbindFromRenderStep("TUAN_SilentPost") end)
RunService:BindToRenderStep("TUAN_SilentPost", Enum.RenderPriority.Last.Value + 5, function()
	if silent.Active and silent.TargetPos and bfMouse then
		bfMouse.Hit = aimCFrame(silent.TargetPos, silent.OriginPos)
		if silent.TargetPart and silent.TargetPart.Parent then bfMouse.Target = silent.TargetPart end
	end
end)

local function clearSilent()
	if genv.__TUAN_COMBO_RUNNING then return end -- combo đang giữ silent aim
	silent.Active = false
	silent.Owner = nil
	genv.__TUAN_AIMBOT_ACTIVE = false
	silent.TargetPos, silent.TargetPart, silent.OriginPos = nil, nil, nil
end

-- quay nhân vật về phía mục tiêu khi bấm chiêu (phím Z X C V F R hoặc click) - dành cho PC
local SKILL_KEYS = { [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true, [Enum.KeyCode.C] = true,
	[Enum.KeyCode.V] = true, [Enum.KeyCode.F] = true, [Enum.KeyCode.R] = true }
local function faceTarget()
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and target.part and target.part.Parent then
		local p = predicted(target.part, root)
		local flat = Vector3.new(p.X, root.Position.Y, p.Z)
		if (flat - root.Position).Magnitude > 0.3 then root.CFrame = CFrame.lookAt(root.Position, flat) end
	end
end
connect(UIS.InputBegan, function(input)
	if UIS:GetFocusedTextBox() or not CFG.Aimbot then return end
	if SKILL_KEYS[input.KeyCode] or input.UserInputType == Enum.UserInputType.MouseButton1 then
		lastCastAt = os.clock()
		if CFG.FaceCast and target.model then faceTarget() end
	end
end)

--================= VÒNG FOV, ĐƯỜNG KẺ MỤC TIÊU, GHIM =================--
local fovFrame = Instance.new("Frame", espGui)
fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovFrame.BackgroundTransparency = 1
fovFrame.Visible = false
Instance.new("UICorner", fovFrame).CornerRadius = UDim.new(1, 0)
do
	local st = Instance.new("UIStroke", fovFrame)
	st.Color = Color3.fromRGB(190, 140, 255)
	st.Thickness = 1.5
end

local tLine = Instance.new("Frame", espGui)
tLine.AnchorPoint = Vector2.new(0.5, 0.5)
tLine.BorderSizePixel = 0
tLine.BackgroundColor3 = Color3.fromRGB(80, 255, 170)
tLine.Visible = false
local tDot = Instance.new("Frame", espGui)
tDot.AnchorPoint = Vector2.new(0.5, 0.5)
tDot.Size = UDim2.fromOffset(10, 10)
tDot.BackgroundColor3 = Color3.fromRGB(255, 80, 120)
tDot.BorderSizePixel = 0
tDot.Visible = false
Instance.new("UICorner", tDot).CornerRadius = UDim.new(1, 0)

local pin
local function clearPin()
	if pin then pcall(function() pin:Destroy() end) pin = nil end
end
local function setPin(model)
	if not CFG.Pin or not model then clearPin() return end
	if pin and pin.Adornee == model then return end
	clearPin()
	pin = Instance.new("Highlight")
	pin.Adornee = model
	pin.FillColor = Color3.fromRGB(80, 255, 170)
	pin.OutlineColor = Color3.fromRGB(190, 140, 255)
	pin.FillTransparency = 0.72
	pin.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	pin.Parent = espGui
end

local function drawLine(frameObj, from, to, thick)
	local d = to - from
	frameObj.Size = UDim2.fromOffset(d.Magnitude, thick)
	frameObj.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
	frameObj.Rotation = math.deg(math.atan2(d.Y, d.X))
end

--================= VÒNG LẶP CHÍNH =================--
local ENEMY, TEAM = Color3.fromRGB(255, 70, 90), Color3.fromRGB(90, 255, 150)
local lastSearch, nextStatus = 0, 0

connect(RunService.RenderStepped, function()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local now = os.clock()
	local myChar = lp.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	---------------- ESP ----------------
	local anyEsp = CFG.Box or CFG.Line or CFG.Health or CFG.NameInfo
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp then
			local o = esp[plr]
			local ok, hum, root = validChar(plr.Character)
			local team = isTeammate(plr)
			local dist = (ok and myRoot) and (root.Position - myRoot.Position).Magnitude or 0
			if anyEsp and ok and (not team or CFG.EspTeam) and dist <= CFG.EspRange then
				local pos, on = cam:WorldToViewportPoint(root.Position)
				if on and pos.Z > 0 then
					if not o then o = newEsp() esp[plr] = o end
					local color = team and TEAM or ENEMY
					local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 3, 0))
					local bottom = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
					local h = math.max(math.abs(bottom.Y - top.Y), 8)
					local w = h * 0.55
					local left = pos.X - w / 2

					o.box.Visible = CFG.Box
					if CFG.Box then
						o.boxStroke.Color = color
						o.box.Position = UDim2.fromOffset(left, top.Y)
						o.box.Size = UDim2.fromOffset(w, h)
					end

					o.line.Visible = CFG.Line
					if CFG.Line then
						o.line.BackgroundColor3 = color
						drawLine(o.line, Vector2.new(vp.X / 2, vp.Y), Vector2.new(pos.X, bottom.Y), 1.5)
					end

					local hpOn = CFG.Health
					o.hpBack.Visible = hpOn
					o.hpText.Visible = hpOn
					if hpOn then
						local mx = math.max(hum.MaxHealth, 1)
						local ratio = math.clamp(hum.Health / mx, 0, 1)
						o.hpBack.Position = UDim2.fromOffset(left - 6, top.Y)
						o.hpBack.Size = UDim2.fromOffset(3, h)
						o.hpFill.Size = UDim2.fromScale(1, ratio)
						o.hpFill.BackgroundColor3 = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(70, 255, 110), ratio)
						o.hpText.Text = math.floor(hum.Health) .. "/" .. math.floor(mx)
						o.hpText.Position = UDim2.fromOffset(pos.X, top.Y + h + 2)
					end

					o.name.Visible = CFG.NameInfo
					if CFG.NameInfo then
						o.name.TextColor3 = color
						o.name.Text = plr.DisplayName .. " [" .. math.floor(dist) .. "m]"
						o.name.Position = UDim2.fromOffset(pos.X, top.Y - 2)
					end
				elseif o then
					hideEsp(o)
				end
			elseif o then
				hideEsp(o)
			end
		end
	end

	---------------- AIM ----------------
	local crosshairMode = CFG.Crosshair
	fovFrame.Visible = CFG.ShowFov and CFG.Aimbot and crosshairMode
	if fovFrame.Visible then
		local c = screenCenter(cam)
		fovFrame.Position = UDim2.fromOffset(c.X, c.Y)
		fovFrame.Size = UDim2.fromOffset(CFG.Fov * 2, CFG.Fov * 2)
	end

	if not CFG.Aimbot then
		clearSilent()
		target.model, target.part, target.pos = nil, nil, nil
		tLine.Visible, tDot.Visible = false, false
		clearPin()
		return
	end

	if now - lastSearch >= 0.04 then
		lastSearch = now
		local b = findTarget()
		if b then
			target.model, target.hum, target.part, target.dist = b.model, b.hum, b.part, b.dist
		else
			target.model, target.hum, target.part, target.pos = nil, nil, nil, nil
		end
	end

	local valid = target.model and target.part and target.part.Parent and target.hum and target.hum.Health > 0
	if not valid then
		target.model, target.part, target.pos = nil, nil, nil
		clearSilent()
		tLine.Visible, tDot.Visible = false, false
		clearPin()
		if now > nextStatus then nextStatus = now + 0.3 dbgLabel.Text = hookStatus .. "\nMục tiêu: không có" end
		return
	end

	setPin(target.model)
	local aimPos = predicted(target.part, myRoot)
	target.pos = aimPos

	local lockNow = (not CFG.OnlyOnCast) or (now - lastCastAt) <= 0.45
	if lockNow and CFG.Silent and not genv.__TUAN_COMBO_RUNNING then
		genv.__TUAN_AIMBOT_ACTIVE = true
		silent.Owner = "Aimbot"
		silent.Active = true
		silent.TargetPos = aimPos
		silent.TargetPart = target.part
		silent.OriginPos = myRoot and myRoot.Position or nil
		if bfMouse then
			bfMouse.Hit = aimCFrame(aimPos, silent.OriginPos)
			bfMouse.Target = target.part
		end
		local tool = myChar and myChar:FindFirstChildOfClass("Tool")
		local mp = tool and tool:FindFirstChild("MousePos")
		if mp and mp:IsA("Vector3Value") then mp.Value = aimPos end
	else
		clearSilent()
	end

	if CFG.FaceAlways and myRoot then faceTarget() end

	-- đường kẻ và chấm dự đoán
	local sp, on = cam:WorldToViewportPoint(target.part.Position)
	if on and sp.Z > 0 then
		tLine.Visible = true
		drawLine(tLine, Vector2.new(vp.X / 2, vp.Y * 0.88), Vector2.new(sp.X, sp.Y), 1.6)
	else
		tLine.Visible = false
	end
	local pp, pon = cam:WorldToViewportPoint(aimPos)
	tDot.Visible = pon and pp.Z > 0
	if tDot.Visible then tDot.Position = UDim2.fromOffset(pp.X, pp.Y) end

	if now > nextStatus then
		nextStatus = now + 0.3
		dbgLabel.Text = hookStatus .. "\n" .. string.format("Khóa: %s | %.0f studs | máu %d", target.model.Name, target.dist, target.hum.Health)
	end
end)

-- khoá camera (tuỳ chọn): chạy sau camera của game để không bị ghi đè
pcall(function() RunService:UnbindFromRenderStep("TUAN_CamLock") end)
RunService:BindToRenderStep("TUAN_CamLock", Enum.RenderPriority.Camera.Value + 1, function()
	if CFG.Aimbot and CFG.CamLock and target.pos then
		local cam = Workspace.CurrentCamera
		if cam then cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, target.pos), 0.4) end
	end
end)

--================= CHẠY NHANH / NHẢY CAO =================--
-- Blox Fruits liên tục đặt lại WalkSpeed/JumpPower nên không dùng 2 thuộc tính đó:
-- chạy nhanh = dịch chuyển thêm theo hướng đang đi; nhảy cao = bơm vận tốc lên mỗi lần nhảy (nhảy liên tục được)
connect(RunService.Heartbeat, function(dt)
	if not CFG.Speed then return end
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then return end
	local dir = hum.MoveDirection
	if dir.Magnitude > 0.1 then
		local extra = math.max(0, CFG.SpeedValue - hum.WalkSpeed)
		hrp.CFrame = hrp.CFrame + dir.Unit * extra * dt
	end
end)

local lastJump = 0
local function doJump()
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then return end
	local v = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(v.X, CFG.JumpPower, v.Z)
	lastJump = os.clock()
end
connect(UIS.JumpRequest, function()
	if CFG.Jump then doJump() end
end)
connect(RunService.Heartbeat, function()
	if not CFG.Jump then return end
	local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
	-- giữ nút nhảy -> lặp lại sau mỗi 0,25 giây
	if hum and hum.Jump and os.clock() - lastJump > 0.25 then doJump() end
end)

--================= ĐI TRÊN MẶT NƯỚC =================--
-- Nước trong Blox Fruits là Terrain (địa hình), không phải 1 Part cố định tên "WaterBase-Plane"
-- (phần đó không có thật nên bản cũ luôn đo được Y=0 -> tấm sàn ảo đặt sai chỗ, không có tác dụng).
-- Cách mới: mỗi khung hình bắn 1 tia thẳng xuống dưới chân để tìm đúng mặt nước Terrain ở vị trí hiện tại,
-- rồi tắt trạng thái Bơi (Swimming) của Humanoid và giữ nhân vật nổi ngay trên mặt nước đó.
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false -- false = tia CÓ dò được mặt nước Terrain
local inWater = false

local function findWaterY(hrp, char)
	waterParams.FilterDescendantsInstances = { char }
	local origin = hrp.Position + Vector3.new(0, 6, 0)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -40, 0), waterParams)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y
	end
	return nil
end

connect(RunService.Heartbeat, function()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then return end
	if not CFG.WaterWalk then
		if inWater then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
			inWater = false
		end
		return
	end
	local waterY = findWaterY(hrp, char)
	-- chỉ nổi khi đang ở sát/trên mặt nước (lặn sâu xuống dưới thì thôi, khỏi kéo ngược lên)
	if waterY and hrp.Position.Y <= waterY + 3 then
		if not inWater then
			inWater = true
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) end)
		end
		if hum:GetState() == Enum.HumanoidStateType.Swimming then
			hum:ChangeState(Enum.HumanoidStateType.Running)
		end
		if hrp.Position.Y < waterY - 0.2 then
			local pos = hrp.Position
			hrp.CFrame = CFrame.new(pos.X, waterY, pos.Z) * (hrp.CFrame - hrp.CFrame.Position)
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0), v.Z)
		end
	elseif inWater then
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
		inWater = false
	end
end)

--================= NÚT TRÊN MENU =================--
list = pageAim
addToggle("Bật Aimbot", "Aimbot")
addToggle("Silent Aim", "Silent")
addToggle("Khoá camera", "CamLock")
addToggle("Dự đoán chuyển động", "Predict")
addSlider("Độ mạnh dự đoán", "PredictStrength", 0.4, 2.0, 0.1)
addToggle("Bỏ qua đồng đội", "IgnoreTeam")
addToggle("Cả quái NPC", "NPC")
addToggle("Chỉ khoá khi bấm chiêu", "OnlyOnCast")
addToggle("Ưu tiên gần tâm (FOV)", "Crosshair")
addToggle("Hiện vòng FOV", "ShowFov")
addToggle("Ghim mục tiêu", "Pin")
addSlider("Tầm ngắm", "Range", 30, 500, 10)
addSlider("Bán kính FOV", "Fov", 40, 600, 10)

list = pageEsp
addToggle("ESP Box", "Box")
addToggle("ESP Line", "Line")
addToggle("ESP Máu", "Health")
addToggle("ESP Tên + khoảng cách", "NameInfo")
addToggle("Hiện cả đồng đội", "EspTeam")
addSlider("Tầm ESP", "EspRange", 100, 5000, 50)

list = pageMove
addToggle("Chạy nhanh", "Speed")
addSlider("Tốc độ", "SpeedValue", 16, 300, 2)
addToggle("Nhảy cao (nhảy liên tục)", "Jump")
addSlider("Lực nhảy", "JumpPower", 50, 300, 5)
addToggle("Đi trên mặt nước", "WaterWalk")


--================= MACRO COMBO (lấy từ MarciPvP_Clean) =================--
-- Core + Components thu nhỏ để module combo gốc chạy được trên menu này
local cfgPending, cfgScheduled = {}, false
local function flushCfg()
	cfgScheduled = false
	if type(writefile) ~= "function" then cfgPending = {} return end
	pcall(function()
		if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder("ZenHub") then makefolder("ZenHub") end
	end)
	for path, data in pairs(cfgPending) do
		pcall(function() writefile(path, game:GetService("HttpService"):JSONEncode(data)) end)
	end
	cfgPending = {}
end
cleanups[#cleanups + 1] = flushCfg

function Core.SafeReadJson(path, default)
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return false, default end
	local ok, res = pcall(function()
		if not isfile(path) then return nil end
		return game:GetService("HttpService"):JSONDecode(readfile(path))
	end)
	if ok and res ~= nil then return true, res end
	return false, default
end
function Core.SafeWriteJson(path, data)
	cfgPending[path] = data
	if not cfgScheduled then
		cfgScheduled = true
		task.delay(0.5, flushCfg)
	end
end
function Core.Connect(sig, fn) return connect(sig, fn) end
function Core.SpawnTask(fn) return task.spawn(fn) end
function Core.OnCleanup(fn) cleanups[#cleanups + 1] = fn end
function Core.SetModuleStatus() end

local Components = {}

local function styleCell(b)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 12
	b.TextWrapped = true
	b.BackgroundColor3 = BTN_OFF
	b.BackgroundTransparency = 0.15
	Instance.new("UICorner", b)
end

local function mkLabel(parent, size, color, font)
	local l = Instance.new("TextLabel", parent)
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextSize = size
	l.TextColor3 = color
	l.Font = font
	l.Text = ""
	return l
end

function Components.Section(tab, _, text)
	list = tab
	order += 1
	local l = Instance.new("TextLabel", list)
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, -6, 0, 20)
	l.Text = "— " .. text .. " —"
	l.Font = Enum.Font.GothamBold
	l.TextSize = 12
	l.TextColor3 = ACCENT
	l.TextXAlignment = Enum.TextXAlignment.Left
end

function Components.Paragraph(tab, _, title, text)
	list = tab
	order += 1
	local box = Instance.new("Frame", list)
	box.LayoutOrder = order
	box.Size = UDim2.new(1, -6, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = PANEL
	box.BackgroundTransparency = 0.2
	box.BorderSizePixel = 0
	Instance.new("UICorner", box)
	local pd = Instance.new("UIPadding", box)
	pd.PaddingLeft, pd.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pd.PaddingTop, pd.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	local ll = Instance.new("UIListLayout", box)
	ll.Padding = UDim.new(0, 2)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	local t = mkLabel(box, 12, Color3.fromRGB(120, 235, 255), Enum.Font.GothamBold)
	t.LayoutOrder = 1
	t.Text = title
	local body = mkLabel(box, 11, Color3.fromRGB(215, 205, 255), Enum.Font.Gotham)
	body.LayoutOrder = 2
	body.Text = text
	return { title = t, body = body }
end

function Components.UpdateParagraph(p, _, title, text)
	if p then
		p.title.Text = title
		p.body.Text = text
	end
end

function Components.Toggle(tab, _, title, _, default, cb)
	list = tab
	local st = { v = default and true or false }
	addToggle(title, "v", st, cb)
end

function Components.Slider(tab, _, title, _, minV, maxV, default, step, cb)
	list = tab
	local st = { v = tonumber(default) or minV }
	addSlider(title, "v", minV, maxV, step or 1, st, cb)
end

function Components.Dropdown(tab, _, title, _, options, default, cb)
	list = tab
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.Size = UDim2.new(1, -6, 0, 40)
	styleCell(b)
	local idx = 1
	for i, o in ipairs(options) do if o == default then idx = i end end
	local function paint() b.Text = title .. ": " .. tostring(options[idx]) .. "  ▸ (bấm để đổi)" end
	paint()
	b.MouseButton1Click:Connect(function()
		idx = idx % #options + 1
		paint()
		pcall(cb, options[idx])
	end)
	return { Set = function(_, v) for i, o in ipairs(options) do if o == v then idx = i paint() end end end }
end

function Components.Input(tab, _, title, _, placeholder, default, cb)
	list = tab
	order += 1
	local row = Instance.new("Frame", list)
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -6, 0, 58)
	row.BackgroundColor3 = BTN_OFF
	row.BackgroundTransparency = 0.15
	Instance.new("UICorner", row)
	local lbl = Instance.new("TextLabel", row)
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromOffset(8, 3)
	lbl.Size = UDim2.new(1, -16, 0, 16)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 12
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = title
	local tb = Instance.new("TextBox", row)
	tb.Position = UDim2.fromOffset(8, 24)
	tb.Size = UDim2.new(1, -16, 0, 28)
	tb.BackgroundColor3 = PANEL
	tb.BorderSizePixel = 0
	tb.TextColor3 = Color3.new(1, 1, 1)
	tb.PlaceholderText = placeholder or ""
	tb.PlaceholderColor3 = Color3.fromRGB(140, 130, 175)
	tb.Font = Enum.Font.Code
	tb.TextSize = 12
	tb.TextXAlignment = Enum.TextXAlignment.Left
	tb.ClearTextOnFocus = false
	tb.Text = tostring(default or "")
	Instance.new("UICorner", tb)
	tb.FocusLost:Connect(function() pcall(cb, tb.Text) end)
	return { Set = function(_, text) tb.Text = tostring(text or "") end }
end

function Components.Keybind(tab, _, title, _, defaultKey, onTrigger)
	list = tab
	order += 1
	local b = Instance.new("TextButton", list)
	b.LayoutOrder = order
	b.Size = UDim2.new(1, -6, 0, 40)
	styleCell(b)
	local key = tostring(defaultKey or "F6")
	local listening, changed = false, nil
	local obj = {}
	function obj:OnChanged(fn) changed = fn end
	local function paint()
		b.Text = listening and (title .. ": bấm 1 phím... (Esc = hủy)") or (title .. ": [" .. key .. "]  (bấm để đổi)")
	end
	paint()
	b.MouseButton1Click:Connect(function() listening = true paint() end)
	connect(UIS.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if listening then
			listening = false
			if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Unknown then
				key = input.KeyCode.Name
				if changed then pcall(changed, key) end
			end
			paint()
			return
		end
		if UIS:GetFocusedTextBox() then return end
		if input.KeyCode.Name == key then pcall(onTrigger) end
	end)
	return obj
end

local toast = Instance.new("TextLabel", gui)
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 60)
toast.Size = UDim2.fromOffset(320, 34)
toast.BackgroundColor3 = PANEL
toast.BackgroundTransparency = 0.1
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Font = Enum.Font.GothamBold
toast.TextSize = 12
toast.TextWrapped = true
toast.Visible = false
toast.ZIndex = 30
Instance.new("UICorner", toast)
do
	local st = Instance.new("UIStroke", toast)
	st.Color = ACCENT
	st.Thickness = 1.5
end
local toastId = 0
function Components.Notify(_, _, title, text, dur)
	toastId += 1
	local id = toastId
	toast.Text = tostring(title) .. ": " .. tostring(text)
	toast.Visible = true
	task.delay(dur or 2, function()
		if id == toastId then toast.Visible = false end
	end)
end

-- Module AutoCombo (nguyên bản MarciPvP_Clean, chỉ chỉnh để dùng chung silent aim + menu này)
local AutoCombo = (function()
--[[
    ZEN AUTO COMBO - AutoCombo.lua
    Trách nhiệm: Hệ thống Macro Combo (1-Key Toggle) + Target ESP + Pure Silent Aim:
    - KHÔNG BAO GIỜ tự động tung combo. Bấm phím Macro (mặc định F6) lần 1 để chạy combo,
      bấm lần 2 khi đang chạy để hủy ngay lập tức và thả toàn bộ phím.
    - Pure Silent Aim (ReplicatedStorage.Mouse + LocalPlayer:GetMouse() __index + Tool.MousePos),
      KHÔNG xoay Camera.
    - Hỗ trợ Target Selection (Nearest / Closest To Crosshair / Máu thấp nhất, Players Only / Players+NPC),
      Movement Prediction, FaceTargetOnCast, Target ESP, Auto Buso Haki (J) định kỳ,
      full sequence parsing + TOOL_ALIASES + CustomComboBuilder hooks.
]]

local AutoCombo = {}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")

local CONFIG_PATH = "ZenHub/tuan_combo.json"
local COMBO_TIMEOUT = 25
local ALL_SKILLS_SEQ = "Melee:Z, Melee:X, Melee:C, Melee:V, Fruit:Z, Fruit:X, Fruit:C, Fruit:V, Fruit:F, Sword:Z, Sword:X, Gun:Z, Gun:X"

local KEYCODE_MAP = {
    ["1"] = Enum.KeyCode.One,
    ["2"] = Enum.KeyCode.Two,
    ["3"] = Enum.KeyCode.Three,
    ["4"] = Enum.KeyCode.Four,
    ["5"] = Enum.KeyCode.Five,
    ["6"] = Enum.KeyCode.Six,
    ["7"] = Enum.KeyCode.Seven,
    ["8"] = Enum.KeyCode.Eight,
    ["9"] = Enum.KeyCode.Nine,
    Q = Enum.KeyCode.Q,
    E = Enum.KeyCode.E,
    R = Enum.KeyCode.R,
    T = Enum.KeyCode.T,
    F = Enum.KeyCode.F,
    J = Enum.KeyCode.J,
    Z = Enum.KeyCode.Z,
    X = Enum.KeyCode.X,
    C = Enum.KeyCode.C,
    V = Enum.KeyCode.V,
    G = Enum.KeyCode.G,
    SPACE = Enum.KeyCode.Space,
}

local SLOT_KEYS = {
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true,
    ["6"] = true, ["7"] = true, ["8"] = true, ["9"] = true,
}

local DEFAULT_CFG = {
    ConfigVersion = 34,
    TriggerKey = "F6",
    DetectionRange = 350,
    ComboRange = 200,
    TargetPriority = "Nearest",
    TargetMode = "Players Only",
    SavedCombo = "Không có",
    SequenceText = "",
    StepDelay = 0.04,
    SlotDelay = 0.12,
    FastComboMode = true,
    FaceTargetOnCast = true,
    AutoBusoHaki = true,
    IgnoreTeammates = true,
    RequirePvPCheck = true,
    CancelOnTargetLost = true,
    TargetESP = false,
    AutoLoop = false,
    UseAllSkills = true,
    AutoDelay = 0.5,
    SilentAim = true,
    PredictMovement = true,
    PredictStrength = 1.0,
}

local isBloxFruits = ReplicatedStorage:FindFirstChild("AllianceUtil") ~= nil

local okGlobal, bfGlobalTable = pcall(function()
    local mod = ReplicatedStorage:FindFirstChild("Global")
    if mod and mod:IsA("ModuleScript") then
        return require(mod)
    end
    return nil
end)
if not okGlobal or type(bfGlobalTable) ~= "table" then
    bfGlobalTable = nil
end

local okMouseMod, bfMouseTable = pcall(function()
    local mod = ReplicatedStorage:FindFirstChild("Mouse")
    if mod and mod:IsA("ModuleScript") then
        return require(mod)
    end
    return nil
end)
if not okMouseMod or type(bfMouseTable) ~= "table" then
    bfMouseTable = nil
end

local function parseSequence(seqText)
    local steps = {}
    for token in string.gmatch(tostring(seqText or ""), "[^,]+") do
        local clean = string.gsub(token, "^%s*(.-)%s*$", "%1")
        if #clean > 0 then
            if SLOT_KEYS[clean] then
                table.insert(steps, {
                    Kind = "Slot",
                    Key = clean,
                    HoldDuration = 0,
                    Label = "Slot " .. clean,
                })
            else
                local parenKey, parenSec = string.match(clean, "^([A-Za-z])%((%d+%.?%d*)s?%)$")
                if parenKey and parenSec then
                    local k = string.upper(parenKey)
                    local sec = tonumber(parenSec) or 0
                    if KEYCODE_MAP[k] then
                        table.insert(steps, {
                            Kind = "Skill",
                            Key = k,
                            HoldDuration = math.clamp(sec, 0, 10),
                            Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                        })
                    end
                else
                    local holdKey, holdSecStr = string.match(clean, "^([A-Za-z]):(%d+%.?%d*)s?$")
                    if holdKey and holdSecStr then
                        local k = string.upper(holdKey)
                        local sec = tonumber(holdSecStr) or 0
                        if KEYCODE_MAP[k] then
                            table.insert(steps, {
                                Kind = "Skill",
                                Key = k,
                                HoldDuration = math.clamp(sec, 0, 10),
                                Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                            })
                        end
                    else
                        local tTypeHold, kHold, secHold = string.match(clean, "^([^:]+):([A-Za-z0-9]+):([%d%.]+)$")
                        if tTypeHold and kHold and secHold then
                            local k = string.upper(kHold)
                            local dur = math.clamp(tonumber(secHold) or 0, 0, 8)
                            if KEYCODE_MAP[k] then
                                table.insert(steps, {
                                    Kind = "Skill",
                                    ToolType = tTypeHold,
                                    Key = k,
                                    HoldDuration = dur,
                                    Label = string.format("%s:%s(%.1fs)", tTypeHold, k, dur),
                                })
                            end
                        else
                            local toolType, keyPart = string.match(clean, "^([^:]+):([A-Za-z0-9]+)$")
                            if toolType and keyPart then
                                local k = string.upper(keyPart)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        ToolType = toolType,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = toolType .. ":M1",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        ToolType = toolType,
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = toolType .. ":" .. k,
                                    })
                                end
                            else
                                local k = string.upper(clean)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = "M1",
                                    })
                                elseif k == "SORU" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "R",
                                        HoldDuration = 0,
                                        Label = "SORU",
                                    })
                                elseif k == "V3" or k == "RACE" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "T",
                                        HoldDuration = 0,
                                        Label = "V3",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = k,
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return steps
end

local function isValidCharacter(char)
    if typeof(char) ~= "Instance" or not char:IsA("Model") or not char.Parent then
        return false, nil, nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
        return false, nil, nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp or not hrp:IsA("BasePart") then
        return false, nil, nil
    end
    return true, hum, hrp
end

local function isPlayerHostile(localPlr, targetPlr, ignoreTeammates)
    if not targetPlr or targetPlr == localPlr or targetPlr.Parent ~= Players then
        return false
    end
    if localPlr:GetAttribute("InSafeZone") == true or targetPlr:GetAttribute("InSafeZone") == true then
        return false
    end
    if localPlr:GetAttribute("PvPEnabled") == false or targetPlr:GetAttribute("PvPEnabled") == false then
        return false
    end
    local targetChar = targetPlr.Character
    if targetChar and (targetChar:FindFirstChild("PvPDisabled") or targetChar:GetAttribute("SafeZone") == true) then
        return false
    end

    if ignoreTeammates then
        local t1 = localPlr.Team and localPlr.Team.Name or nil
        local t2 = targetPlr.Team and targetPlr.Team.Name or nil
        local inBloxFruits = isBloxFruits or (t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines")
        if inBloxFruits then
            local okAlly, isAlly = pcall(function()
                return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
            end)
            if okAlly and isAlly then
                return false
            end
            if t1 == "Marines" and t2 == "Marines" then
                return false
            end
        else
            if not localPlr.Neutral and not targetPlr.Neutral and localPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
                return false
            end
            local f1 = localPlr:GetAttribute("Faction")
            local f2 = targetPlr:GetAttribute("Faction")
            if f1 ~= nil and f2 ~= nil and f1 == f2 then
                return false
            end
        end
    end
    return true
end

local function getEquippedTool(char)
    if not char then
        return nil
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

local function getHotbarItemName(localPlr, slotStr)
    local pg = localPlr:FindFirstChildOfClass("PlayerGui")
    local bpGui = pg and pg:FindFirstChild("Backpack")
    local hotbar = bpGui and bpGui:FindFirstChild("Hotbar")
    local container = hotbar and hotbar:FindFirstChild("Container")
    if not container then
        return nil
    end
    for _, slotObj in ipairs(container:GetChildren()) do
        if slotObj:IsA("GuiObject") then
            local h = slotObj:FindFirstChild("Hotkey") or slotObj:FindFirstChild("Number")
            if h and h:IsA("TextLabel") and h.Text == slotStr then
                local itemName = slotObj:GetAttribute("ItemName")
                if type(itemName) == "string" and #itemName > 0 then
                    return itemName
                end
            end
        end
    end
    return nil
end

local function pressKeyDown(key, heldKeys)
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    if heldKeys then
        heldKeys[key] = true
    end
    VirtualInputManager:SendKeyEvent(true, kc, false, game)
end

local function releaseKeyUp(key, heldKeys)
    if heldKeys then
        heldKeys[key] = nil
    end
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    VirtualInputManager:SendKeyEvent(false, kc, false, game)
end

local function releaseAllHeldKeys(heldKeys)
    if not heldKeys then
        return
    end
    for k, isHeld in pairs(heldKeys) do
        if isHeld then
            pcall(releaseKeyUp, k, heldKeys)
        end
    end
    table.clear(heldKeys)
end

local function performLeftClick()
    local cam = Workspace.CurrentCamera
    local cx = cam and (cam.ViewportSize.X * 0.5) or 500
    local cy = cam and (cam.ViewportSize.Y * 0.5) or 300
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
end

local function waitNotBusy(char, maxWaitSec, shouldAbortFn)
    if not char then
        return
    end
    local deadline = os.clock() + (maxWaitSec or 1.40)
    while os.clock() < deadline do
        if shouldAbortFn and shouldAbortFn() then
            return
        end
        local busyVal = char:FindFirstChild("Busy")
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        local isBusy = busyVal and busyVal:IsA("BoolValue") and busyVal.Value
        local isHolding = holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value
        local isGlobalBusy = bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil
        if not isBusy and not isHolding and not isGlobalBusy then
            return
        end
        RunService.Heartbeat:Wait()
    end
    if bfGlobalTable and bfGlobalTable.busy then
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        if not (holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value) then
            bfGlobalTable.busy = false
        end
    end
end

local function equipSlot(localPlr, char, hum, slotStr, slotDelay, heldKeys)
    if not char or not hum then
        return getEquippedTool(char)
    end
    local itemName = getHotbarItemName(localPlr, slotStr)
    local prevEquipped = getEquippedTool(char)
    if itemName and prevEquipped and prevEquipped.Name == itemName then
        return prevEquipped
    end

    local minEquipSec = math.max(0.11, tonumber(slotDelay) or 0.12)
    local equipStart = os.clock()
    pressKeyDown(slotStr, heldKeys)
    task.wait(0.055)
    releaseKeyUp(slotStr, heldKeys)

    local maxWait = math.max(0.24, minEquipSec)
    local deadline = equipStart + maxWait
    while os.clock() < deadline do
        local eq = getEquippedTool(char)
        local matched = false
        if eq then
            if itemName then
                matched = (eq.Name == itemName)
            else
                matched = (eq ~= prevEquipped)
            end
        end
        if matched then
            local rem = (equipStart + minEquipSec) - os.clock()
            if rem > 0 then
                task.wait(rem)
            end
            return eq
        end
        task.wait(0.02)
    end

    local eqAfterKey = getEquippedTool(char)
    if itemName and (not eqAfterKey or eqAfterKey.Name ~= itemName) then
        local bp = localPlr:FindFirstChildOfClass("Backpack")
        local tool = bp and bp:FindFirstChild(itemName)
        if tool and tool:IsA("Tool") then
            equipStart = os.clock()
            hum:EquipTool(tool)
            local retryEnd = equipStart + 0.10
            while os.clock() < retryEnd do
                if tool.Parent == char then
                    local rem = (equipStart + minEquipSec) - os.clock()
                    if rem > 0 then
                        task.wait(rem)
                    end
                    return tool
                end
                task.wait(0.02)
            end
        end
    end

    return getEquippedTool(char)
end

local cachedPingSec = 0.06
local lastPingReadAt = 0

local function getLivePingSec()
    local now = os.clock()
    if (now - lastPingReadAt) < 0.50 then
        return cachedPingSec
    end
    lastPingReadAt = now
    local ok, pingMs = pcall(function()
        return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(pingMs) == "number" and pingMs > 0 then
        cachedPingSec = math.clamp(pingMs / 1000, 0.03, 0.16)
    else
        cachedPingSec = 0.06
    end
    return cachedPingSec
end

local TOOL_FALLBACK_SLOT = {
    melee = "1",
    fruit = "2",
    sword = "3",
    gun = "4",
}

local function getExplicitToolCategory(t)
    if not t then
        return nil
    end
    local wType = string.lower(tostring(t:GetAttribute("WeaponType") or t:GetAttribute("Category") or t:GetAttribute("Type") or t.ToolTip or ""))
    if wType:find("blox fruit", 1, true) or wType == "fruit" or wType:find("devil fruit", 1, true) then
        return "fruit"
    end
    if wType:find("sword", 1, true) then
        return "sword"
    end
    if wType:find("gun", 1, true) then
        return "gun"
    end
    if wType:find("melee", 1, true) or wType:find("fighting", 1, true) or wType:find("combat", 1, true) then
        return "melee"
    end
    return nil
end

local function findToolByType(localPlr, char, desiredType)
    if not desiredType or not char then
        return getEquippedTool(char), true
    end
    local desiredLower = string.lower(desiredType)
    local current = getEquippedTool(char)
    local bp = localPlr:FindFirstChildOfClass("Backpack")

    -- 1. Đọc trực tiếp tên item tại đúng ô hotbar (1: Melee, 2: Fruit, 3: Sword, 4: Gun)
    local slotStr = TOOL_FALLBACK_SLOT[desiredLower]
    if slotStr then
        local hotbarName = getHotbarItemName(localPlr, slotStr)
        if hotbarName then
            if current and current.Name == hotbarName then
                return current, true
            end
            local hotbarTool = bp and bp:FindFirstChild(hotbarName)
            if hotbarTool and hotbarTool:IsA("Tool") then
                return hotbarTool, false
            end
        end
    end

    -- 2. Chỉ dùng nhãn phân loại chính thức của game (ToolTip / WeaponType), không đoán theo tên vũ khí/trái
    if current and getExplicitToolCategory(current) == desiredLower then
        return current, true
    end
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and getExplicitToolCategory(tool) == desiredLower then
                return tool, false
            end
        end
    end

    return nil, false
end

local function equipToolByType(localPlr, char, hum, desiredType, slotDelay, heldKeys)
    if not desiredType or not char or not hum then
        return getEquippedTool(char)
    end
    local desiredLower = string.lower(desiredType)
    local prevEquipped = getEquippedTool(char)
    local tool, alreadyEquipped = findToolByType(localPlr, char, desiredType)
    if tool and alreadyEquipped then
        return tool
    end

    local function clearStaleBusy()
        local eq = getEquippedTool(char)
        local hVal = eq and eq:FindFirstChild("Holding")
        local isHolding = hVal and hVal:IsA("BoolValue") and hVal.Value
        if not isHolding then
            if bfGlobalTable and bfGlobalTable.busy then
                bfGlobalTable.busy = false
            end
            local busyVal = char:FindFirstChild("Busy")
            if busyVal and busyVal:IsA("BoolValue") and busyVal.Value then
                busyVal.Value = false
            end
        end
    end

    local minEquipSec = math.max(0.16, tonumber(slotDelay) or 0.16)
    local function tryHumEquip(targetTool, timeoutSec)
        if not targetTool then
            return false
        end
        local equipStart = os.clock()
        local deadline = equipStart + (timeoutSec or 0.40)
        local lastTry = 0
        local triedUnequip = false
        while os.clock() < deadline do
            if targetTool.Parent == char then
                local settled = os.clock() - equipStart
                local rem = minEquipSec - settled
                if rem > 0 then
                    task.wait(rem)
                end
                return true
            end
            if not triedUnequip and (os.clock() - equipStart) >= 0.08 then
                triedUnequip = true
                pcall(function()
                    hum:UnequipTools()
                end)
            end
            if (os.clock() - lastTry) >= 0.04 then
                lastTry = os.clock()
                pcall(function()
                    hum:EquipTool(targetTool)
                end)
            end
            task.wait(0.02)
        end
        return targetTool.Parent == char
    end

    -- Ưu tiên 1: Bấm thẳng phím số slot chuẩn (1: Melee, 2: Fruit, 3: Sword, 4: Gun) — không phụ thuộc tên vũ khí/trái
    local slotKey = TOOL_FALLBACK_SLOT[desiredLower]
    if slotKey and heldKeys then
        clearStaleBusy()
        local slotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if slotTool and slotTool.Parent == char and (slotTool == tool or slotTool ~= prevEquipped) then
            return slotTool
        end
    end

    -- Ưu tiên 2: EquipTool trực tiếp nếu tìm thấy tool theo hotbar/ToolTip
    if tool and not alreadyEquipped then
        if tryHumEquip(tool, 0.40) then
            return tool
        end
    end

    -- Ưu tiên 3: Thử bấm lại phím số slot 1 lần nữa sau khi dọn Busy
    if slotKey and heldKeys then
        task.wait(0.05)
        clearStaleBusy()
        local retrySlotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if retrySlotTool and retrySlotTool.Parent == char and (retrySlotTool == tool or retrySlotTool ~= prevEquipped) then
            return retrySlotTool
        end
    end

    local matchedEq, isMatch = findToolByType(localPlr, char, desiredType)
    if isMatch and matchedEq and matchedEq.Parent == char then
        return matchedEq
    end
    if tool and tool.Parent == char then
        return tool
    end
    return nil
end

local function isSkillOnCooldown(localPlr, tool, key)
    if not tool then
        return false
    end
    local playerGui = localPlr:FindFirstChildOfClass("PlayerGui")
    local mainGui = playerGui and playerGui:FindFirstChild("Main")
    local skillsGui = mainGui and mainGui:FindFirstChild("Skills")
    local toolFrame = skillsGui and skillsGui:FindFirstChild(tool.Name)
    local keyFrame = toolFrame and toolFrame:FindFirstChild(key)
    local cdFrame = keyFrame and keyFrame:FindFirstChild("Cooldown")
    if cdFrame and cdFrame:IsA("GuiObject") and cdFrame.Visible then
        return cdFrame.Size.X.Scale > 0.02
    end
    return false
end

local motionTracker = {
    Root = nil :: BasePart?,
    PrevVel = Vector3.zero,
    SmoothVel = Vector3.zero,
    Accel = Vector3.zero,
    LastTime = 0,
}

local function updateMotionTracker(targetRoot)
    local now = os.clock()
    local vel = targetRoot.AssemblyLinearVelocity
    if motionTracker.Root ~= targetRoot or (now - motionTracker.LastTime) > 0.25 then
        motionTracker.Root = targetRoot
        motionTracker.PrevVel = vel
        motionTracker.SmoothVel = vel
        motionTracker.Accel = Vector3.zero
        motionTracker.LastTime = now
        return vel, Vector3.zero
    end

    local dt = math.max(0.008, now - motionTracker.LastTime)
    local alpha = math.clamp(dt * 18, 0.15, 0.75)
    local smoothVel = motionTracker.SmoothVel:Lerp(vel, alpha)
    local rawAccel = (smoothVel - motionTracker.PrevVel) / dt
    local horizAccel = Vector3.new(rawAccel.X, 0, rawAccel.Z)
    if horizAccel.Magnitude > 140 then
        horizAccel = horizAccel.Unit * 140
    end

    motionTracker.PrevVel = smoothVel
    motionTracker.SmoothVel = smoothVel
    motionTracker.Accel = horizAccel
    motionTracker.LastTime = now
    return smoothVel, horizAccel
end

local function getPredictedPos(targetRoot, predictMovement, localRoot, predictStrength)
    local pos = targetRoot.Position
    if not predictMovement then
        return pos
    end

    local vel, accel = updateMotionTracker(targetRoot)
    local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
    if horizSpeed <= 1 or vel.Magnitude >= 280 then
        return pos
    end

    local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 30
    local travelTime = math.clamp(dist / 240, 0, 0.18)
    local strength = math.clamp(tonumber(predictStrength) or 1.0, 0.3, 2.0)
    local leadTime = math.clamp((getLivePingSec() + 0.045 + travelTime) * strength, 0.05, 0.36)
    if horizSpeed > 65 then
        leadTime = leadTime * 0.32
    end

    local horizLead = Vector3.new(vel.X, 0, vel.Z) * leadTime + accel * (0.30 * leadTime * leadTime)
    local vertLead = math.clamp(vel.Y * 0.045, -2.5, 2.5)
    return Vector3.new(pos.X + horizLead.X, pos.Y + vertLead, pos.Z + horizLead.Z)
end

function AutoCombo.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" then
        if tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
            for k, v in pairs(saved) do
                if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                    cfg[k] = v
                end
            end
        else
            for _, keepKey in ipairs({
                "TriggerKey", "DetectionRange", "ComboRange",
                "TargetPriority", "TargetMode", "SavedCombo", "SequenceText",
                "StepDelay", "SlotDelay", "FastComboMode", "FaceTargetOnCast",
                "IgnoreTeammates", "RequirePvPCheck", "CancelOnTargetLost",
                "TargetESP", "SilentAim", "PredictMovement", "PredictStrength",
            }) do
                if saved[keepKey] ~= nil and type(saved[keepKey]) == type(cfg[keepKey]) then
                    cfg[keepKey] = saved[keepKey]
                end
            end
        end
    end
    cfg.AutoBusoHaki = true

    local state = "SẴN SÀNG"
    local currentTarget = nil
    local currentDist = nil
    local currentSkill = "-"
    local stepIdx = 0
    local totalSteps = #parseSequence(cfg.SequenceText)
    local lastReason = "Sẵn sàng kích hoạt Macro"
    local comboRunning = false
    local cancelRequested = false
    local comboRunId = 0
    local activeComboThread = nil
    local uiDirty = true
    local heldKeys = {}

    local genv = type(getgenv) == "function" and getgenv() or {}
    genv.__TUAN_COMBO_RUNNING = false
    local silentMouse = genv.__TUAN_SILENT

    local function clearOwnedSilentMouse()
        if silentMouse.Owner == "AutoCombo" or not genv.__TUAN_AIMBOT_ACTIVE then
            silentMouse.Active = false
            silentMouse.TargetPos = nil
            silentMouse.TargetPart = nil
            silentMouse.OriginPos = nil
            silentMouse.Owner = nil
        end
    end

    local function buildAimCFrame(aimPos, originPos)
        if originPos then
            local dir = aimPos - originPos
            if dir.Magnitude > 0.05 then
                return CFrame.lookAt(aimPos, aimPos + dir.Unit)
            end
        end
        return CFrame.new(aimPos)
    end

    -- (hook updateMouse / __index / ghi đè Mouse đã do Aimbot_Roblox đảm nhiệm, dùng chung genv.__TUAN_SILENT)

    -- Target ESP
    local espHighlight = nil
    local espBillboard = nil
    local espNameLabel = nil
    local espTargetModel = nil
    local tracerLine = nil
    local predictCircle = nil
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local okLine, lineObj = pcall(Drawing.new, "Line")
        if okLine and lineObj then
            lineObj.Color = Color3.fromRGB(0, 229, 255)
            lineObj.Thickness = 1.6
            lineObj.Transparency = 0.85
            lineObj.Visible = false
            tracerLine = lineObj
        end
        local okCircle, circleObj = pcall(Drawing.new, "Circle")
        if okCircle and circleObj then
            circleObj.Color = Color3.fromRGB(157, 78, 221)
            circleObj.Radius = 6
            circleObj.Thickness = 2
            circleObj.Filled = false
            circleObj.Transparency = 0.9
            circleObj.Visible = false
            predictCircle = circleObj
        end
    end

    local function clearESP()
        if espHighlight then
            pcall(function() espHighlight:Destroy() end)
            espHighlight = nil
        end
        if espBillboard then
            pcall(function() espBillboard:Destroy() end)
            espBillboard = nil
            espNameLabel = nil
        end
        espTargetModel = nil
        if tracerLine then
            pcall(function() tracerLine.Visible = false end)
        end
        if predictCircle then
            pcall(function() predictCircle.Visible = false end)
        end
    end

    local function ensureESPForTarget(targetModel, targetName, dist, hp, maxHp, inComboRange)
        if not cfg.TargetESP or not targetModel or not targetModel.Parent then
            clearESP()
            return
        end
        local root = targetModel:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") then
            clearESP()
            return
        end

        if espTargetModel ~= targetModel then
            clearESP()
            espTargetModel = targetModel

            local hl = Instance.new("Highlight")
            hl.Name = "ZEN_TargetESP"
            hl.FillColor = Color3.fromRGB(0, 229, 255)
            hl.OutlineColor = Color3.fromRGB(157, 78, 221)
            hl.FillTransparency = 0.65
            hl.OutlineTransparency = 0.1
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = targetModel
            hl.Parent = targetModel
            espHighlight = hl

            local bb = Instance.new("BillboardGui")
            bb.Name = "ZEN_TargetBillboard"
            bb.Size = UDim2.fromOffset(220, 44)
            bb.StudsOffset = Vector3.new(0, 4.2, 0)
            bb.AlwaysOnTop = true
            bb.Adornee = root
            bb.Parent = targetModel
            espBillboard = bb

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 13
            lbl.TextStrokeTransparency = 0.2
            lbl.TextColor3 = Color3.fromRGB(0, 229, 255)
            lbl.Parent = bb
            espNameLabel = lbl
        end

        if espHighlight then
            espHighlight.FillColor = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
        end
        if espNameLabel then
            espNameLabel.TextColor3 = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
            espNameLabel.Text = string.format("%s\n[%.1f studs | HP %d/%d]", tostring(targetName), dist or 0, math.floor(hp or 0), math.max(1, math.floor(maxHp or 1)))
        end
    end

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI COMBO", "")
    local targetCard = Components.Paragraph(tab, Core, "THÔNG TIN MỤC TIÊU", "")
    local sequenceInput = nil
    local savedComboMap = {}
    local savedComboMetaMap = {}
    local lastSyncedSeqText = nil

    local function loadSavedCombosFromBuilder()
        local options = { "Không có" }
        local map = {}
        local metaMap = {}
        local okRead, builderData = Core.SafeReadJson("ZenHub/customcombo_builder_v3.json", nil)
        if okRead and type(builderData) == "table" and type(builderData.Slots) == "table" then
            for idx, slot in ipairs(builderData.Slots) do
                if type(slot) == "table" and type(slot.Blocks) == "table" then
                    local tokens = {}
                    local stepMetas = {}
                    local stepDelays = {}
                    local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions or {}
                    local slotSoruOn = extra.SoruAim == true
                    local slotV3On = extra.RaceV3 == true
                    local slotM1On = extra.BlockM1 == true

                    for bIdx, blk in ipairs(slot.Blocks) do
                        if type(blk) == "table" and blk.Enabled ~= false then
                            local w = tostring(blk.Weapon or "Melee")
                            local s = tostring(blk.Skill or "Z")
                            local tok
                            if w == "SORU" or w == "V3" then
                                tok = w
                            elseif blk.Mode == "HOLD" and s ~= "M1" then
                                tok = string.format("%s:%s:%.1f", w, s, math.max(0.1, tonumber(blk.Hold) or 0.5))
                            else
                                tok = string.format("%s:%s", w, s)
                            end
                            local dVal = tonumber(blk.Delay) or 0.08
                            table.insert(tokens, tok)
                            table.insert(stepDelays, dVal)
                            table.insert(stepMetas, {
                                Type = "SkillBlock",
                                BlockIndex = bIdx,
                                Weapon = w,
                                Skill = s,
                                Mode = blk.Mode,
                                Hold = blk.Hold,
                                Jumps = tonumber(blk.Jumps) or 0,
                                Backup = blk.Backup or "Không Có",
                                Delay = dVal,
                                soruAim = slotSoruOn and ((blk.soruAim == true) or (blk.SoruAim == true)),
                                raceV3 = slotV3On and ((blk.raceV3 == true) or (blk.RaceV3 == true)),
                                m1 = slotM1On and ((blk.m1 == true) or (blk.M1 == true)),
                            })
                        end
                    end

                    if #tokens > 0 then
                        local label = string.format("Slot %d: %s", idx, tostring(slot.Name or ("Combo " .. idx)))
                        table.insert(options, label)
                        map[label] = table.concat(tokens, ", ")
                        metaMap[label] = {
                            ExtraActions = {
                                SoruAim = slotSoruOn,
                                RaceV3 = slotV3On,
                                BlockM1 = slotM1On,
                            },
                            Steps = stepMetas,
                            Delays = stepDelays,
                        }
                    end
                end
            end
        end
        savedComboMap = map
        savedComboMetaMap = metaMap
        return options
    end

    local function getActiveSequenceText()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMap[cfg.SavedCombo]) == "string" and #savedComboMap[cfg.SavedCombo] > 0 then
            return savedComboMap[cfg.SavedCombo]
        end
        local custom = tostring(cfg.SequenceText or "")
        if cfg.UseAllSkills and not custom:match("%S") then
            return ALL_SKILLS_SEQ
        end
        return custom
    end

    local function getActiveBlockMeta()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMetaMap[cfg.SavedCombo]) == "table" then
            return savedComboMetaMap[cfg.SavedCombo]
        end
        return type(genv.__ZEN_CUSTOM_BLOCK_META) == "table" and genv.__ZEN_CUSTOM_BLOCK_META or nil
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    genv.__ZEN_APPLY_CUSTOM_COMBO = function(seqText, perStepDelays, blockMeta)
        if type(seqText) == "string" then
            lastSyncedSeqText = seqText
            cfg.SequenceText = seqText
            totalSteps = #parseSequence(getActiveSequenceText())
            genv.__ZEN_CUSTOM_STEP_DELAYS = perStepDelays
            genv.__ZEN_CUSTOM_BLOCK_META = blockMeta
            if sequenceInput and type(sequenceInput.Set) == "function" then
                pcall(function()
                    sequenceInput:Set(seqText, true)
                end)
            end
            saveCfg()
            uiDirty = true
        end
    end

    local function isPointInPart(part, pos)
        if not part or not part:IsA("BasePart") then
            return false
        end
        if part.Shape == Enum.PartType.Ball then
            local r = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
            return (part.Position - pos).Magnitude <= r
        end
        local rel = part.CFrame:PointToObjectSpace(pos)
        local half = part.Size * 0.5
        return math.abs(rel.X) <= half.X
            and math.abs(rel.Y) <= (half.Y + 12)
            and math.abs(rel.Z) <= half.Z
    end

    local function isInSafeZone(char, root)
        if not char or not root then
            return false
        end
        if char:FindFirstChildOfClass("ForceField") ~= nil then
            return true
        end
        if char:GetAttribute("SafeZone") == true or char:GetAttribute("InSafeZone") == true then
            return true
        end
        local szVal = char:FindFirstChild("SafeZone") or char:FindFirstChild("InSafeZone")
        if szVal and szVal:IsA("BoolValue") and szVal.Value then
            return true
        end
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local szFolder = (wo and wo:FindFirstChild("SafeZones")) or Workspace:FindFirstChild("SafeZones")
        if szFolder then
            for _, part in ipairs(szFolder:GetChildren()) do
                if isPointInPart(part, root.Position) then
                    return true
                end
            end
        end
        return false
    end

    local function isPvpReady(plr, char, root, isLocal)
        if not plr or not char then
            return false
        end
        if not root then
            root = char:FindFirstChild("HumanoidRootPart")
        end
        if isInSafeZone(char, root) then
            return false
        end
        if plr:GetAttribute("PvpDisabled") == true or plr:GetAttribute("PVPDisabled") == true then
            return false
        end
        if plr:GetAttribute("PvP") == false or plr:GetAttribute("PvPEnabled") == false then
            return false
        end
        if plr:GetAttribute("SafeZone") == true or plr:GetAttribute("InSafeZone") == true then
            return false
        end
        local pvpOffVal = char:FindFirstChild("PvpDisabled")
        if pvpOffVal and pvpOffVal:IsA("BoolValue") and pvpOffVal.Value then
            return false
        end
        if isLocal then
            local pg = plr:FindFirstChildOfClass("PlayerGui")
            local mainGui = pg and pg:FindFirstChild("Main")
            if mainGui then
                local pvpBtn = mainGui:FindFirstChild("PvpDisabled", true)
                if pvpBtn and pvpBtn:IsA("GuiObject") and pvpBtn.Visible then
                    return false
                end
            end
        end
        return true
    end

    local function findBestTarget(maxRange)
        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            return nil, nil
        end

        local rangeLimit = tonumber(maxRange) or cfg.DetectionRange
        local useCrosshair = (cfg.TargetPriority == "Closest To Crosshair")
        local useLowestHp = (cfg.TargetPriority == "Máu thấp nhất")
        local cam = useCrosshair and Workspace.CurrentCamera or nil
        local mousePos2D = (useCrosshair and cam) and screenCenter(cam) or nil

        local bestScore = math.huge
        local bestHealth = math.huge
        local bestDist = nil
        local bestModel = nil
        local bestPlayer = nil
        local bestName = nil
        local bestHum = nil
        local bestRoot = nil
        local bestTeam = "Neutral"

        local function evaluateCandidate(model, plrObj, displayName, hum, root, teamName)
            local dist = (localRoot.Position - root.Position).Magnitude
            if dist > rangeLimit then
                return
            end

            local isBetter = false
            if useLowestHp then
                local hp = hum.Health
                if (hp < bestHealth - 0.01) or (math.abs(hp - bestHealth) <= 0.01 and (not bestDist or dist < bestDist)) then
                    isBetter = true
                end
            else
                local score = dist
                if useCrosshair and cam and mousePos2D then
                    local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen and vp.Z > 0 then
                        score = (Vector2.new(vp.X, vp.Y) - mousePos2D).Magnitude
                    else
                        score = 100000 + dist
                    end
                end
                if score < bestScore then
                    bestScore = score
                    isBetter = true
                end
            end

            if isBetter then
                bestHealth = hum.Health
                bestDist = dist
                bestModel = model
                bestPlayer = plrObj
                bestName = displayName
                bestHum = hum
                bestRoot = root
                bestTeam = teamName
            end
        end

        for _, candidate in ipairs(Players:GetPlayers()) do
            if isPlayerHostile(localPlr, candidate, cfg.IgnoreTeammates) then
                local alive, hum, root = isValidCharacter(candidate.Character)
                if alive and hum and root then
                    if not cfg.RequirePvPCheck or isPvpReady(candidate, candidate.Character, root, false) then
                        evaluateCandidate(
                            candidate.Character,
                            candidate,
                            candidate.DisplayName .. " (@" .. candidate.Name .. ")",
                            hum,
                            root,
                            candidate.Team and candidate.Team.Name or "Neutral"
                        )
                    end
                end
            end
        end

        if cfg.TargetMode == "Players + Enemies (NPC)" then
            local enemiesFolder = Workspace:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, npc in ipairs(enemiesFolder:GetChildren()) do
                    local alive, hum, root = isValidCharacter(npc)
                    if alive and hum and root then
                        evaluateCandidate(npc, nil, "[NPC] " .. npc.Name, hum, root, "Enemy NPC")
                    end
                end
            end
        end

        if not bestModel then
            return nil, nil
        end
        return {
            Model = bestModel,
            Player = bestPlayer,
            Name = bestName,
            Humanoid = bestHum,
            Root = bestRoot,
            Team = bestTeam,
        }, bestDist
    end

    local function updateSilentAim(tool, targetRoot, faceTarget, maxAimDist)
        if not targetRoot or not targetRoot.Parent then
            return
        end
        local char = localPlr.Character
        local lRoot = char and char:FindFirstChild("HumanoidRootPart")
        local aimPos = getPredictedPos(targetRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength)
        local originPos = lRoot and lRoot.Position or nil
        if maxAimDist and originPos then
            local delta = aimPos - originPos
            if delta.Magnitude > maxAimDist then
                aimPos = originPos + delta.Unit * maxAimDist
            end
        end

        if cfg.SilentAim then
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = aimPos
            silentMouse.TargetPart = targetRoot
            silentMouse.OriginPos = originPos

            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(aimPos, originPos)
                bfMouseTable.Target = targetRoot
            end
        end

        local mousePosVal = tool and tool:FindFirstChild("MousePos")
        if mousePosVal and mousePosVal:IsA("Vector3Value") then
            mousePosVal.Value = aimPos
        end

        -- Chỉ xoay HumanoidRootPart phẳng ngang lúc tung chiêu (KHÔNG xoay Camera)
        if faceTarget and cfg.FaceTargetOnCast then
            if lRoot and lRoot:IsA("BasePart") then
                local flatTarget = Vector3.new(aimPos.X, lRoot.Position.Y, aimPos.Z)
                if (flatTarget - lRoot.Position).Magnitude > 0.3 then
                    lRoot.CFrame = CFrame.lookAt(lRoot.Position, flatTarget)
                end
            end
        end
    end

    local function getPriorityLabel()
        if cfg.TargetPriority == "Closest To Crosshair" then
            return "Gần tâm chuột"
        elseif cfg.TargetPriority == "Máu thấp nhất" then
            return "Máu thấp nhất"
        end
        return "Gần nhất"
    end

    local function refreshUI()
        local activeSeq = getActiveSequenceText()
        totalSteps = #parseSequence(activeSeq)
        Components.UpdateParagraph(statusCard, Core, string.format("TRẠNG THÁI: %s  |  MACRO (%s)", state, tostring(cfg.TriggerKey)), string.format(
            "Bước hiện tại: %s  (%d / %d)\nChuỗi chiêu: %s\nTình trạng: %s",
            currentSkill,
            stepIdx,
            totalSteps,
            #activeSeq > 0 and activeSeq or "(Trống)",
            lastReason
        ))

        local priorityLabel = getPriorityLabel()
        if currentTarget and currentDist then
            local hp = currentTarget.Humanoid and math.floor(currentTarget.Humanoid.Health) or 0
            local maxHp = currentTarget.Humanoid and math.max(1, math.floor(currentTarget.Humanoid.MaxHealth)) or 1
            local inCombo = currentDist <= cfg.ComboRange
            local inRange = inCombo and "TRONG TẦM COMBO" or "NGOÀI TẦM COMBO"
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: " .. tostring(currentTarget.Name), string.format(
                "Khoảng cách: %.1f studs (%s)\nƯu tiên: %s  |  Phe: %s  |  Máu: %d / %d",
                currentDist,
                inRange,
                priorityLabel,
                tostring(currentTarget.Team),
                hp,
                maxHp
            ))
            ensureESPForTarget(currentTarget.Model, currentTarget.Name, currentDist, hp, maxHp, inCombo)
        else
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: Không có", string.format(
                "Ưu tiên: %s  |  Quét: %d studs  |  Tầm combo: %d studs",
                priorityLabel,
                cfg.DetectionRange,
                cfg.ComboRange
            ))
            clearESP()
        end
    end

    local function stopCombo(reason)
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        genv.__TUAN_COMBO_RUNNING = false
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        currentSkill = "-"
        stepIdx = 0
        lastReason = reason or "Đã dừng"
        state = "SẴN SÀNG"
        uiDirty = true
        refreshUI()
    end

    local function ensureBusoHaki()
        if Core.State.Disposed or not cfg.AutoBusoHaki then
            return
        end
        if UserInputService:GetFocusedTextBox() then
            return
        end
        local alive, _, _ = isValidCharacter(localPlr.Character)
        if not alive then
            return
        end
        local char = localPlr.Character
        local hasBuso = char:FindFirstChild("HasBuso") ~= nil
            or char:GetAttribute("HasBuso") == true
            or char:GetAttribute("Buso") == true
            or localPlr:GetAttribute("HasBuso") == true
        if hasBuso then
            return
        end
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local commE = remotes and remotes:FindFirstChild("CommE")
        if commE and commE:IsA("RemoteEvent") then
            pcall(function()
                commE:FireServer("Buso")
            end)
            return
        end
        local cam = Workspace.CurrentCamera
        local isMobileOnly = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or (cam and cam.ViewportSize.X <= 980))
        if isMobileOnly then
            return
        end
        pressKeyDown("J", heldKeys)
        task.wait(0.03)
        releaseKeyUp("J", heldKeys)
    end

    local function executeCombo(targetData, myRunId)
        comboRunning = true
        genv.__TUAN_COMBO_RUNNING = true
        cancelRequested = false
        state = "ĐANG CHẠY COMBO"
        local steps = parseSequence(getActiveSequenceText())
        totalSteps = #steps
        local startedAt = os.clock()
        local lastSlotKey = nil

        local function shouldAbort()
            return Core.State.Disposed or cancelRequested or (myRunId ~= comboRunId)
        end

        ensureBusoHaki()

        for i, step in ipairs(steps) do
            if shouldAbort() then
                break
            end
            if (os.clock() - startedAt) > COMBO_TIMEOUT then
                lastReason = "Hết thời gian chờ combo"
                break
            end

            local localAlive, localHum, localRoot = isValidCharacter(localPlr.Character)
            local targetAlive, _, targetRoot = isValidCharacter(targetData.Model)
            if not localAlive or not localHum or not localRoot then
                lastReason = "Nhân vật đã chết"
                break
            end
            if not targetAlive or not targetRoot then
                lastReason = "Mục tiêu đã chết hoặc mất dấu"
                break
            end

            local dist = (localRoot.Position - targetRoot.Position).Magnitude
            currentDist = dist
            if cfg.CancelOnTargetLost and dist > math.max(cfg.ComboRange + 120, 260) then
                lastReason = "Mục tiêu ra ngoài tầm combo"
                break
            end
            if cfg.RequirePvPCheck then
                if not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
                    lastReason = "Bạn đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
                if targetData.Player and not isPvpReady(targetData.Player, targetData.Model, targetRoot, false) then
                    lastReason = "Mục tiêu đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
            end

            local char = localPlr.Character
            if not step.NoToolRequired then
                if cfg.FastComboMode then
                    waitNotBusy(char, 0.62, shouldAbort)
                else
                    local _, alreadyEq = findToolByType(localPlr, char, step.ToolType)
                    if not step.IsClick or not alreadyEq then
                        waitNotBusy(char, 0.90, shouldAbort)
                    end
                end
            end
            if shouldAbort() then
                break
            end

            currentSkill = step.Label
            stepIdx = i

            if step.Kind == "Slot" then
                lastSlotKey = step.Key
                lastReason = "Đang rút " .. step.Label
                if cfg.SilentAim then
                    updateSilentAim(getEquippedTool(char), targetRoot, false)
                end
                equipSlot(localPlr, char, localHum, step.Key, cfg.SlotDelay, heldKeys)
                refreshUI()
            else
                local tool = nil
                local activeStep = step
                local blockMetaTable = getActiveBlockMeta()
                local stepMeta = blockMetaTable and ((type(blockMetaTable.Steps) == "table" and blockMetaTable.Steps[i]) or blockMetaTable[i]) or nil

                local function tryResolveBackup()
                    if type(stepMeta) ~= "table" then
                        return nil, nil
                    end
                    local bType = stepMeta.BackupToolType
                    local bKeyRaw = stepMeta.BackupKey
                    if (type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0)
                        and type(stepMeta.Backup) == "string"
                        and #stepMeta.Backup > 0
                        and stepMeta.Backup ~= "Không Có"
                    then
                        local parsedType, parsedKey = string.match(stepMeta.Backup, "^([^:]+):([A-Za-z0-9]+)$")
                        if parsedType and parsedKey then
                            bType = parsedType
                            bKeyRaw = parsedKey
                        end
                    end
                    if type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0 then
                        return nil, nil
                    end
                    local bKey = string.upper(bKeyRaw)
                    local bIsClick = (bKey == "M1" or bKey == "CLICK")
                    if not bIsClick and not KEYCODE_MAP[bKey] then
                        return nil, nil
                    end
                    local bCand = findToolByType(localPlr, char, bType)
                    if bCand and not bIsClick and isSkillOnCooldown(localPlr, bCand, bKey) then
                        return nil, nil
                    end
                    local bTool = equipToolByType(localPlr, char, localHum, bType, cfg.SlotDelay, heldKeys)
                    if bTool and bTool.Parent == char and (bIsClick or not isSkillOnCooldown(localPlr, bTool, bKey)) then
                        return bTool, {
                            Kind = "Skill",
                            ToolType = bType,
                            Key = bIsClick and "M1" or bKey,
                            IsClick = bIsClick,
                            HoldDuration = 0,
                            Label = bType .. ":" .. (bIsClick and "M1" or bKey),
                        }
                    end
                    return nil, nil
                end

                if not activeStep.NoToolRequired then
                    local usedBackup = false
                    local candidateTool = findToolByType(localPlr, char, activeStep.ToolType)
                    if candidateTool and not activeStep.IsClick and isSkillOnCooldown(localPlr, candidateTool, activeStep.Key) then
                        local bTool, bStep = tryResolveBackup()
                        if bTool and bStep then
                            tool = bTool
                            activeStep = bStep
                            usedBackup = true
                            currentSkill = activeStep.Label .. " (Dự phòng)"
                        else
                            lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                    end
                    if not usedBackup then
                        tool = equipToolByType(localPlr, char, localHum, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                        if (not tool or tool.Parent ~= char) and lastSlotKey then
                            tool = equipSlot(localPlr, char, localHum, lastSlotKey, cfg.SlotDelay, heldKeys)
                        end
                        if not tool or tool.Parent ~= char then
                            lastReason = activeStep.Label .. " chưa trang bị vũ khí (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                        if not activeStep.IsClick and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            local bTool, bStep = tryResolveBackup()
                            if bTool and bStep then
                                tool = bTool
                                activeStep = bStep
                                currentSkill = activeStep.Label .. " (Dự phòng)"
                            else
                                lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                                refreshUI()
                                continue
                            end
                        end
                    end
                end

                lastReason = "Đang tung " .. activeStep.Label

                if activeStep.IsClick and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and dist > 18 then
                    lastReason = activeStep.Label .. " quá xa (" .. string.format("%.0f", dist) .. "s -> Bỏ qua)"
                    refreshUI()
                    continue
                end

                if cfg.SilentAim or cfg.FaceTargetOnCast then
                    local clampDist = (activeStep.Label == "SORU") and 95 or nil
                    updateSilentAim(tool or getEquippedTool(char), targetRoot, true, clampDist)
                end

                local effectiveHold = activeStep.HoldDuration or 0
                if effectiveHold <= 0 and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and activeStep.Key == "X" then
                    effectiveHold = 0.18
                end

                if activeStep.IsClick then
                    performLeftClick()
                    task.wait((activeStep.ToolType and string.lower(activeStep.ToolType) == "sword") and 0.04 or 0.02)
                elseif effectiveHold > 0 then
                    pressKeyDown(activeStep.Key, heldKeys)
                    local holdEnd = os.clock() + effectiveHold
                    local lastUiTick = os.clock()
                    while os.clock() < holdEnd do
                        if shouldAbort() then
                            break
                        end
                        local lOk = isValidCharacter(localPlr.Character)
                        local tOk, _, tRoot = isValidCharacter(targetData.Model)
                        if not lOk or not tOk then
                            cancelRequested = true
                            lastReason = "Mục tiêu đã chết khi đang giữ chiêu"
                            break
                        end
                        if (cfg.SilentAim or cfg.FaceTargetOnCast) and tRoot then
                            updateSilentAim(getEquippedTool(localPlr.Character), tRoot, true)
                        end
                        local remaining = holdEnd - os.clock()
                        currentSkill = string.format("%s (%.1fs)", activeStep.Key, math.max(0, remaining))
                        if (os.clock() - lastUiTick) >= 0.20 then
                            lastUiTick = os.clock()
                            refreshUI()
                        end
                        task.wait(math.min(0.04, math.max(0.01, remaining)))
                    end
                    local tOkEnd, _, tRootEnd = isValidCharacter(targetData.Model)
                    if (cfg.SilentAim or cfg.FaceTargetOnCast) and tOkEnd and tRootEnd then
                        updateSilentAim(getEquippedTool(localPlr.Character), tRootEnd, true)
                    end
                    releaseKeyUp(activeStep.Key, heldKeys)
                else
                    local function tapSkillKey()
                        releaseKeyUp(activeStep.Key, heldKeys)
                        pressKeyDown(activeStep.Key, heldKeys)
                        task.wait(0.08)
                        releaseKeyUp(activeStep.Key, heldKeys)
                    end

                    local function isSkillStarted()
                        local busyV = char and char:FindFirstChild("Busy")
                        if busyV and busyV:IsA("BoolValue") and busyV.Value then
                            return true
                        end
                        if bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil then
                            return true
                        end
                        if tool and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            return true
                        end
                        return false
                    end

                    tapSkillKey()

                    if not activeStep.NoToolRequired and tool then
                        local verifyEnd = os.clock() + 0.09
                        local started = isSkillStarted()
                        while not started and os.clock() < verifyEnd do
                            if shouldAbort() then
                                break
                            end
                            RunService.Heartbeat:Wait()
                            started = isSkillStarted()
                        end
                        if not started and not shouldAbort() then
                            local tOkRetry, _, tRootRetry = isValidCharacter(targetData.Model)
                            local lOkRetry, lHumRetry = isValidCharacter(localPlr.Character)
                            if tOkRetry and tRootRetry and lOkRetry and lHumRetry then
                                if tool.Parent ~= localPlr.Character then
                                    tool = equipToolByType(localPlr, localPlr.Character, lHumRetry, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                                end
                                if (cfg.SilentAim or cfg.FaceTargetOnCast) then
                                    local clampDistR = (activeStep.Label == "SORU") and 95 or nil
                                    updateSilentAim(tool or getEquippedTool(localPlr.Character), tRootRetry, true, clampDistR)
                                end
                                tapSkillKey()
                            end
                        end
                    end
                end

                if not activeStep.NoToolRequired and not activeStep.IsClick then
                    waitNotBusy(char, cfg.FastComboMode and 0.55 or 0.85, shouldAbort)
                end
                refreshUI()

                if type(stepMeta) == "table" and tonumber(stepMeta.Jumps) and tonumber(stepMeta.Jumps) > 0 then
                    local jumpCount = math.clamp(math.floor(tonumber(stepMeta.Jumps) or 0), 0, 5)
                    waitNotBusy(char, 0.45, shouldAbort)
                    releaseKeyUp("SPACE", heldKeys)
                    task.wait()
                    for j = 1, jumpCount do
                        if shouldAbort() then
                            break
                        end
                        local lOkJ, lHumJ, lRootJ = isValidCharacter(localPlr.Character)
                        if not lOkJ or not lHumJ or not lRootJ then
                            break
                        end
                        local prevY = lRootJ.Position.Y
                        pressKeyDown("SPACE", heldKeys)
                        if lHumJ.FloorMaterial ~= Enum.Material.Air then
                            lHumJ.Jump = true
                        end
                        task.wait(0.07)
                        releaseKeyUp("SPACE", heldKeys)

                        local curVel = lRootJ.AssemblyLinearVelocity
                        local jumped = (curVel.Y > 12)
                            or (lRootJ.Position.Y > prevY + 1.0)
                            or (lHumJ:GetState() == Enum.HumanoidStateType.Jumping)
                        if not jumped then
                            pcall(function()
                                lHumJ:ChangeState(Enum.HumanoidStateType.Jumping)
                            end)
                            lHumJ.Jump = true
                            task.wait(0.02)
                            local afterVel = lRootJ.AssemblyLinearVelocity
                            if afterVel.Y < 15 then
                                local jp = (lHumJ.JumpPower and lHumJ.JumpPower > 0) and lHumJ.JumpPower or 52
                                lRootJ.AssemblyLinearVelocity = Vector3.new(afterVel.X, math.max(afterVel.Y, jp), afterVel.Z)
                            end
                        end

                        if j < jumpCount then
                            task.wait(0.22)
                        else
                            task.wait(0.10)
                        end
                    end
                end

                if type(stepMeta) == "table" and not shouldAbort() then
                    local slotExtra = blockMetaTable and type(blockMetaTable.ExtraActions) == "table" and blockMetaTable.ExtraActions or nil
                    local wantV3 = (stepMeta.raceV3 == true) and (not slotExtra or slotExtra.RaceV3 == true)
                    local wantSoru = (stepMeta.soruAim == true) and (not slotExtra or slotExtra.SoruAim == true)
                    local wantM1 = (stepMeta.m1 == true) and (not slotExtra or slotExtra.BlockM1 == true)

                    if wantV3 and not shouldAbort() then
                        local tAliveV3, _, tRootV3 = isValidCharacter(targetData.Model)
                        if tAliveV3 and tRootV3 then
                            pressKeyDown("T", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("T", heldKeys)
                            if wantSoru or wantM1 then
                                task.wait(0.03)
                            end
                        end
                    end

                    if wantSoru and not shouldAbort() then
                        local tAliveS, _, tRootS = isValidCharacter(targetData.Model)
                        if tAliveS and tRootS then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootS, true, 95)
                            end
                            pressKeyDown("R", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("R", heldKeys)
                            if wantM1 then
                                task.wait(0.05)
                            end
                        end
                    end

                    if wantM1 and not shouldAbort() then
                        local tAliveM1, _, tRootM1 = isValidCharacter(targetData.Model)
                        if tAliveM1 and tRootM1 then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootM1, true)
                            end
                            performLeftClick()
                            task.wait(0.03)
                        end
                    end
                end

                local aliveAfter = isValidCharacter(targetData.Model)
                if not aliveAfter then
                    lastReason = "Đã hạ gục mục tiêu"
                    break
                end

                local customDelay = type(genv.__ZEN_CUSTOM_STEP_DELAYS) == "table" and tonumber(genv.__ZEN_CUSTOM_STEP_DELAYS[i]) or nil
                if customDelay then
                    task.wait(math.max(0.01, customDelay))
                elseif activeStep.NoToolRequired then
                    task.wait(0.02)
                else
                    task.wait(math.max(0.01, cfg.StepDelay))
                end
            end
        end

        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        if myRunId == comboRunId then
            comboRunning = false
            genv.__TUAN_COMBO_RUNNING = false
            activeComboThread = nil
            cancelRequested = false
            currentSkill = "-"
            stepIdx = 0
            state = "SẴN SÀNG"
            if lastReason:find("Đang tung") or lastReason:find("Đang rút") then
                lastReason = "Hoàn thành combo"
            end
            uiDirty = true
            refreshUI()
        end
    end

    local lastToggleAt = 0
    local lastAutoAt = 0
    local function toggleCombo(triggerSource)
        if Core.State.Disposed then
            return
        end
        local now = os.clock()
        if (now - lastToggleAt) < 0.15 then
            return
        end
        lastToggleAt = now
        if comboRunning then
            stopCombo("Đã dừng bằng phím Macro")
            return
        end

        local activeSeq = getActiveSequenceText()
        local parsed = parseSequence(activeSeq)
        if #parsed == 0 then
            lastReason = "Chuỗi chiêu trống"
            uiDirty = true
            refreshUI()
            if triggerSource ~= "Auto" then Components.Notify(Library, Core, "Macro Combo", "Chưa có chiêu nào! Hãy nhập Chuỗi chiêu tùy chỉnh hoặc Áp dụng từ Tạo Combo Riêng.", 2) end
            return
        end

        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            lastReason = "Nhân vật đã chết"
            uiDirty = true
            refreshUI()
            return
        end

        if cfg.RequirePvPCheck and not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
            lastReason = "Bạn chưa bật PvP hoặc đang trong Vùng An Toàn"
            state = "TẮT PVP / VÙNG AN TOÀN"
            uiDirty = true
            refreshUI()
            if triggerSource ~= "Auto" then Components.Notify(Library, Core, "Macro Combo", lastReason, 2) end
            return
        end

        local tgt, dist = findBestTarget(cfg.ComboRange)
        if not tgt or not dist then
            lastReason = string.format("Không có mục tiêu trong %d studs", cfg.ComboRange)
            uiDirty = true
            refreshUI()
            if triggerSource ~= "Auto" then Components.Notify(Library, Core, "Macro Combo", lastReason, 2) end
            return
        end

        currentTarget = tgt
        currentDist = dist
        lastReason = "Đã kích hoạt (" .. tostring(triggerSource or "Macro") .. ")"
        comboRunId += 1
        local myRunId = comboRunId
        activeComboThread = task.spawn(function()
            local okExec, errExec = pcall(executeCombo, tgt, myRunId)
            if not okExec and myRunId == comboRunId then
                comboRunning = false
                genv.__TUAN_COMBO_RUNNING = false
                activeComboThread = nil
                clearOwnedSilentMouse()
                releaseAllHeldKeys(heldKeys)
                lastReason = "Lỗi combo: " .. tostring(errExec)
                state = "SẴN SÀNG"
                uiDirty = true
                refreshUI()
            end
        end)
    end

    genv.__TUAN_TRIGGER_COMBO = function()
        toggleCombo("MobileButton")
    end

    -- RenderStepped: CHỈ bật Silent Aim khi đang COMBO_RUNNING (manual trigger)
    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed then
            return
        end

        local tgt = currentTarget
        local tRoot = tgt and tgt.Root
        local validTgt = tRoot and tRoot.Parent and tgt.Humanoid and tgt.Humanoid.Health > 0

        local lRoot = localPlr.Character and localPlr.Character:FindFirstChild("HumanoidRootPart")
        local needPredict = validTgt and (comboRunning or (cfg.TargetESP and cfg.PredictMovement))
        local predictedAimPos = needPredict and getPredictedPos(tRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength) or nil

        if validTgt and cfg.SilentAim and comboRunning and predictedAimPos then
            local originPos = lRoot and lRoot.Position or nil
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = predictedAimPos
            silentMouse.TargetPart = tRoot
            silentMouse.OriginPos = originPos
            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(predictedAimPos, originPos)
                bfMouseTable.Target = tRoot
            end
        elseif silentMouse.Owner == "AutoCombo" or (not comboRunning and not genv.__TUAN_AIMBOT_ACTIVE) then
            clearOwnedSilentMouse()
        end

        if tracerLine or predictCircle then
            if cfg.TargetESP and validTgt and tRoot then
                local cam = Workspace.CurrentCamera
                if cam then
                    local vpPos, onScreen = cam:WorldToViewportPoint(tRoot.Position)
                    if tracerLine then
                        if onScreen and vpPos.Z > 0 then
                            local vpSize = cam.ViewportSize
                            tracerLine.From = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.88)
                            tracerLine.To = Vector2.new(vpPos.X, vpPos.Y)
                            tracerLine.Color = (currentDist and currentDist <= cfg.ComboRange)
                                and Color3.fromRGB(46, 229, 157)
                                or Color3.fromRGB(0, 229, 255)
                            tracerLine.Visible = true
                        else
                            tracerLine.Visible = false
                        end
                    end
                    if predictCircle then
                        if cfg.PredictMovement and predictedAimPos then
                            local pVp, pOn = cam:WorldToViewportPoint(predictedAimPos)
                            if pOn and pVp.Z > 0 then
                                predictCircle.Position = Vector2.new(pVp.X, pVp.Y)
                                predictCircle.Visible = true
                            else
                                predictCircle.Visible = false
                            end
                        else
                            predictCircle.Visible = false
                        end
                    end
                else
                    if tracerLine then tracerLine.Visible = false end
                    if predictCircle then predictCircle.Visible = false end
                end
            else
                if tracerLine then tracerLine.Visible = false end
                if predictCircle then predictCircle.Visible = false end
            end
        end
    end)

    -- UI Controls
    Components.Section(tab, Core, "Macro Keybind")

    local triggerKeybind = Components.Keybind(tab, Core, "Phím Kích Hoạt Combo", "Bấm lần 1 để chạy combo, bấm lần 2 để hủy ngay (Mặc định: F6)", cfg.TriggerKey, function()
        toggleCombo("Phím Macro")
    end)
    if triggerKeybind and type(triggerKeybind.OnChanged) == "function" then
        triggerKeybind:OnChanged(function(newKey)
            cfg.TriggerKey = tostring(newKey or "F6")
            saveCfg()
            uiDirty = true
        end)
    end

    Components.Section(tab, Core, "Combo")

    local savedComboOptions = loadSavedCombosFromBuilder()
    if not savedComboMap[cfg.SavedCombo] then
        cfg.SavedCombo = "Không có"
    end
    Components.Dropdown(tab, Core, "Combo đã lưu", "Chọn 'Không có' để chạy Chuỗi chiêu tùy chỉnh, hoặc chọn combo đã lưu", savedComboOptions, cfg.SavedCombo, function(selected)
        cfg.SavedCombo = tostring(selected or "Không có")
        totalSteps = #parseSequence(getActiveSequenceText())
        saveCfg()
        uiDirty = true
    end)

    sequenceInput = Components.Input(tab, Core, "Chuỗi Chiêu Tùy Chỉnh", "Tự đồng bộ với Tạo Combo Riêng (VD: Gun:Z, Fruit:M1, SORU, Sword:X)", "Nhập chuỗi chiêu...", cfg.SequenceText, function(text)
        if type(text) == "string" then
            cfg.SequenceText = text
            totalSteps = #parseSequence(getActiveSequenceText())
            if text ~= lastSyncedSeqText then
                genv.__ZEN_CUSTOM_STEP_DELAYS = nil
                genv.__ZEN_CUSTOM_BLOCK_META = nil
            end
            saveCfg()
            uiDirty = true
        end
    end)

    Components.Slider(tab, Core, "Độ Trễ Giữa Chiêu (s)", "Thời gian chờ giữa mỗi kỹ năng", 0.01, 1.0, cfg.StepDelay, 0.01, function(v)
        cfg.StepDelay = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Trễ Đổi Vũ Khí (s)", "Thời gian chờ tối đa khi đổi vũ khí/slot", 0.04, 0.5, cfg.SlotDelay, 0.01, function(v)
        cfg.SlotDelay = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Combo Nhanh / Bỏ Chờ Busy", "Giảm tối đa thời gian chờ Busy để tung combo siêu nhanh", cfg.FastComboMode, function(v)
        cfg.FastComboMode = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Chuỗi trống = dùng TẤT CẢ chiêu", "Không nhập chuỗi thì bấm combo 1 lần là tung hết chiêu của võ, trái, kiếm, súng (chiêu đang hồi hoặc thiếu vũ khí tự bỏ qua)", cfg.UseAllSkills, function(v)
        cfg.UseAllSkills = v
        totalSteps = #parseSequence(getActiveSequenceText())
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "TỰ ĐỘNG COMBO (lặp lại)", "Tự chạy combo liên tục khi có mục tiêu trong tầm combo, không cần bấm phím", cfg.AutoLoop, function(v)
        cfg.AutoLoop = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Nghỉ Giữa 2 Lần Combo (s)", "Thời gian nghỉ sau khi combo xong rồi mới chạy lại", 0.1, 3.0, cfg.AutoDelay, 0.1, function(v)
        cfg.AutoDelay = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Chọn Mục Tiêu & Phạm Vi")

    Components.Dropdown(tab, Core, "Ưu Tiên Mục Tiêu", "Ưu tiên mục tiêu gần nhất, gần tâm chuột hoặc máu thấp nhất", {
        "Nearest",
        "Closest To Crosshair",
        "Máu thấp nhất",
    }, cfg.TargetPriority, function(selected)
        cfg.TargetPriority = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Chế Độ Mục Tiêu", "Chỉ người chơi đối địch hoặc bao gồm Enemy NPC", {
        "Players Only",
        "Players + Enemies (NPC)",
    }, cfg.TargetMode, function(selected)
        cfg.TargetMode = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Phạm Vi Quét (studs)", "Phạm vi hiển thị thông tin & ESP mục tiêu", 20, 1000, cfg.DetectionRange, 5, function(v)
        cfg.DetectionRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Tầm Combo (studs)", "Khoảng cách tối đa cho phép khi kích hoạt combo", 5, 300, cfg.ComboRange, 5, function(v)
        cfg.ComboRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Bỏ Qua Đồng Đội / Ally", "Bỏ qua đồng đội (Hải Quân hoặc Ally trong Blox Fruits)", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Kiểm Tra PvP & Vùng An Toàn", "Không combo nếu bạn hoặc địch chưa bật PvP hoặc đang ở trong vùng an toàn", cfg.RequirePvPCheck, function(v)
        cfg.RequirePvPCheck = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hủy Khi Mất Mục Tiêu", "Hủy combo nếu mục tiêu chết, thoát hoặc ra ngoài phạm vi", cfg.CancelOnTargetLost, function(v)
        cfg.CancelOnTargetLost = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Ngắm Ẩn, Dự Đoán & Hiển Thị")

    Components.Toggle(tab, Core, "Ngắm Ẩn (Không Xoay Camera)", "Chiêu tự bay đúng hướng địch, không xoay Camera", cfg.SilentAim, function(v)
        cfg.SilentAim = v
        if not v then
            clearOwnedSilentMouse()
        end
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Dự Đoán Hướng Địch", "Đoán hướng chạy/lướt & độ cong di chuyển của địch để đón đầu chiêu", cfg.PredictMovement, function(v)
        cfg.PredictMovement = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Mạnh Dự Đoán", "Độ mạnh đón đầu hướng địch (1.0 = cân bằng, 1.4+ = bắt địch lướt nhanh)", 0.4, 2.0, cfg.PredictStrength, 0.1, function(v)
        cfg.PredictStrength = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Xoay Mặt Về Địch Khi Tung Chiêu", "Xoay hướng nhân vật về phía địch lúc tung chiêu (không xoay Camera)", cfg.FaceTargetOnCast, function(v)
        cfg.FaceTargetOnCast = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "ESP Mục Tiêu & Đường Kẻ", "Hiện Highlight, tên/máu và đường kẻ chỉ tới mục tiêu", cfg.TargetESP, function(v)
        cfg.TargetESP = v
        if not v then
            clearESP()
        end
        saveCfg()
        uiDirty = true
    end)

    -- Passive target-preview, periodic Auto Buso Haki (0.75s), & UI refresh loop
    Core.SpawnTask(function()
        local busoAccum = 0
        while not Core.State.Disposed do
            if comboRunning then
                lastAutoAt = os.clock() -- tính thời gian nghỉ từ lúc combo kết thúc
            end
            if not comboRunning then
                local tgt, dist = findBestTarget(cfg.DetectionRange)
                currentTarget = tgt
                currentDist = dist
                refreshUI()
                if cfg.AutoLoop and tgt and dist and dist <= cfg.ComboRange
                    and (os.clock() - lastAutoAt) >= cfg.AutoDelay
                    and not UserInputService:GetFocusedTextBox() then
                    lastAutoAt = os.clock()
                    toggleCombo("Auto")
                end
            elseif uiDirty then
                uiDirty = false
                refreshUI()
            end
            busoAccum += 0.15
            if busoAccum >= 0.75 then
                busoAccum = 0
                ensureBusoHaki()
            end
            task.wait(0.15)
        end
    end)

    Core.OnCleanup(function()
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        genv.__TUAN_COMBO_RUNNING = false
        genv.__TUAN_TRIGGER_COMBO = nil
        genv.__ZEN_INDEX_HANDLER = nil
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        clearOwnedSilentMouse()
        pcall(function()
            RunService:UnbindFromRenderStep("ZEN_SilentAimPost")
        end)
        releaseAllHeldKeys(heldKeys)
        clearESP()
        if tracerLine then
            pcall(function() tracerLine:Remove() end)
            tracerLine = nil
        end
        if predictCircle then
            pcall(function() predictCircle:Remove() end)
            predictCircle = nil
        end
    end)

    refreshUI()
    Core.SetModuleStatus("AutoCombo", true, "Loaded v34 (Macro 1-Key Toggle)")
end

return AutoCombo

end)()

local okCombo, errCombo = pcall(AutoCombo.Build, pageCombo, { Core = Core, Components = Components })
if not okCombo then
	warn("[TUAN] Lỗi tải Macro Combo: " .. tostring(errCombo))
	dbgLabel.Text = "Lỗi Macro Combo: " .. tostring(errCombo)
end

-- nút COMBO nổi cho điện thoại (kéo để dời, chạm để chạy / hủy combo)
if UIS.TouchEnabled then
	local comboBtn = Instance.new("TextButton", gui)
	comboBtn.Size = UDim2.fromOffset(70, 42)
	comboBtn.Position = UDim2.new(1, -160, 0.55, 0)
	comboBtn.Text = "COMBO"
	comboBtn.Font = Enum.Font.GothamBold
	comboBtn.TextSize = 13
	comboBtn.TextColor3 = Color3.new(1, 1, 1)
	comboBtn.BackgroundColor3 = BTN_ON
	comboBtn.AutoButtonColor = false
	comboBtn.ZIndex = 20
	Instance.new("UICorner", comboBtn).CornerRadius = UDim.new(1, 0)
	do
		local st = Instance.new("UIStroke", comboBtn)
		st.Color = ACCENT
		st.Thickness = 2
	end
	local dragging, moved, startPos, startInput = false, false, nil, nil
	comboBtn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, moved, startPos, startInput = true, false, comboBtn.Position, i.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				comboBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and type(genv.__TUAN_TRIGGER_COMBO) == "function" then
				pcall(genv.__TUAN_TRIGGER_COMBO)
			end
		end
	end)
end

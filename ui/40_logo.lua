-- ===== LOGO ORVIX =====
local LOGO_FILE = "orvix_logo_v2.png"
-- Logo Orvix 128x128, base64 dari file PNG asli.
local LOGO_B64 = [==[
iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAVXUlEQVR42u2df7RcVXXHP3PnvfwgEH6EHyIgAQooBkSklCLUUisL
oQICAWwRqyyLsmytCQQqQi1aBTShroWiVmxLQQgRqayYWlBECwWBKlgggFAB+SFBCvIjJHlv5vSPs7ez383MnTv3nHvfzHtz1po1
D/Leveecvfd3/zz71JxzDMf0HclwC4YMMBxDBhiOIQMMx7QcI8MtyD1qIjDOfAZ/UUMvIAg9FUGbg8oUI30oZf00nMzJAfOA/YBH
gCeADUL49Pzr5m+b5uchAuQgvutjhtwKuA/YEngc+DlwL3APcD/wC+CFDs+pm/X1lQrpBwawhN+0jwi/XqRcCdgA3g18q8PfrBF0
uA+4W5jj58BTXVTIpKqPyWYAhcxx4F+Bw2Sj65MM+wC/Bv7ASHVN5nYT8IfAmBCwljHfV4BHgdXAzwQtHhAEWdeGGcanGwOMykZe
BJzZhyryC8BfC4FVp+8L3GUIV0vpfNfGSLSjITbEg4ISXwEeAmYIAzSnCwOMyII/DHxJGKHeJ4agSxF8tcxLUeDLwGky/5Gcz6ED
WtwGvNUwzNh0YAAl/juB78gGJX3mBagq+q7Ms26ke2thii0MY/TKXE72YCZwMnCloEBDPpX5slUP1fn7AMuNZPSbC6iG3+HAkfKz
BoPWAOcbI65IQKkuKtABnwU2k32pFAWrZIBEJL8BvAb4tiza0b8hafVQPi/S6QxaXSruXxEmsHvSBHYCzjI2RH0qMoBy+0zgOmC+
MEM/5yOUQK8HPiI/K1ptABZHiF/oOxYBuwoKVKYOq9r8Edmkhrh7Bxq46/ehBPoEsJ3R32offMeoixCUmQ1caFBmyjBATaR/gyxw
YQ7rud/UQBMfAfy0IY6Gic+QtYUggTLQ8cChVdoCVTDALOBV4EPAkgEjfppA78fnA6xB+ABwSaAtYMdSeV8l8YCy3cAZIh2HA6v6
1N3r1S38IT4SaN3CueIWbhsoWPqOD0mASN3lgUSAuhB/H+CaPnb3ekWBt4kaa5j1vACcS6teIFTdnI9PPjXLRumyEEDh8DX4SNd8
Jj/GH2Oo/n8UWICP5ztD+DuNiii6VlWRNgzdGCQEUAnfJOXuDTrxdb8awC7iAloJbQIfi4Q0TXyIfC/5uT4oCGATI8uBE/Bp1VGm
SAmVcQPXAm8EnjR2TcOsO4Tp9W//HTiiTBSIzQAqDZcCf8HUH9cDxzCxVnBnfE3ArECbR5ngTyTWUIpBGJMBVO/vDfyT6MdBtfjz
2gMJcAq+8MOiwN8B5wW6vGpvPAi8SZ7bjI2kZSDAqMD+dBnW/1eJn43PE+xEWK5DGWgxsKwMFIjNAFrgUZtGDJDeQCXSe4BvBNoC
qlZeBN6Az0ISM0hUhhsYM4TpqDA3XkLM4D+BgyO5hV8DPhgbBcrwAoYHDVoM8LvA7YSneDXodADw3zG9gjKMwFPx0bIQrlcD6BHg
Ux2gdlCY4Ov4HEKIQah7+SPZ23osgzAWA+iE5uMLHGMle07Bp49LjYaVaBw6fDR0Nb74JYZbeCI+tB5FFcSMBDp8undEvIDxgp/1
sthVQvxkQO0AjeA9DXyG8GxhzezxJkSqGYiBADZJcnMkq7cBvFlcqRoVl0pHtom0HuJnwO6BbqHu7d/iE0bBKJBEWKA+Z1mEDdMS
sS/jo2nJABNfGVpPGZ1JvPKxJcDriFBSl0SS/g8QngXTyNqz+EhaaGq1X4buyfXAjcQpH5tDq3wsSA2EqABlnrn4qphtAplKN+p0
fC6h9GKIij2CJj559FNaYeNQg/AQ4JYQpkoiwNG5+GLJZgTi3wP84wAbft1U272i3mKptovNnteqRADl6D2FaCOROPqPge8PqNuX
V9i2FLdwXiTE/AA++VYIMYu83Ob87YGJUOJfN4WJj3HbngM+Sbzysb8HNqcVLSydAdodmQpx+2r41PESpn4oWWMDXxW3MITZVY1s
D3y8qHuZFOS6UXz5cqgVqnbDxcDDU8Dty8PwCFQvjmhcLgZ2K+IWJgVfeDqterUkkPhPAhdMA+KnVd73gH8LRAEVwAfxDS1UGEfz
0qUXI1AfaI9GxzBi3gdcPoV1f6e9dCK1/yN2VBEjWvfwcOA/iuxh0uPvNiVIE1qzrhP/MYOb7Am1BRJRe/9Q0O3VPVxpiK+IsCe+
gUVXGudFACXQvvj2KLUIbl+C74xxWwAD5GHAkAZMeddY5B367E3xOY/X9mDI6fvG8PWCDzGxg8mV+IZWW9Eqz3NFN9BuwNIUp4VI
/5WBxFdJ6vYJmavr4R1F9feLYsX34gGpAF0i+t8WpO6PTxnPxh9hy2SqPAigAYZjgWuJk+17RYzIJyme7RulVXTZ6V0Jvn7/VwVj
HXMlYNMp9arv+LUQsogbq4b1bcDv5dhf3as1+DrBF82cG/iikUNkHv+CL0bpLGTOuaxPzTmXOOdmO+ceds41nXMNV3yMyfc58vx6
l/d3mlPNOTfLObfaObfBObdOvu1nvbzvCefc5uZv87wjke/r5Rmvtnm+vmOdc25B6u96+egeHCT7O95lD/XfTzV/r884MbXPzzjn
tsh6f7fJjcj3x1MvLzIassBHhKGSHgjSaV5LzbM7vdM5546Td430QPwdhbidRlO+7+yRubKY4IoUATsR/y6ZZ12+E+fcHOfco0ZI
x1NrbytsSRcDqwHsCJxN+ElV1XlL8P0CQqJ++ndXm59dm4/q5xN7MNR0jUfh29mMd3j2uJkDhBV96t78DfByjjDxIiaeRWjiG1Xs
bOik8zwp0w7IgFnlmMsjSL/+7U0B0N9pjvdloIBK6QvOua1zSqoiwM0Z627KZ4NzbrcA+G+Haud0eK+iwtVmDxVFd3bOvWxQ1q79
N865bYzq7IoANVrdvA7E97ALNfzUcl0U0ZdWw+abKeMovZaGJEsOJ7utq4117Ab8foanpEbhf+Erl2NEMRsmLP6/qWeqBL8iaGxb
1DiJpM5JeTy69rn484VOAk5d3cDELHAZ4YWHmgC5DN9EOVbQRzfnWrKPULse1IDuxzG0WrfWMpj6msBoaDs1sJaNE2MK65/H9yao
GwIfLDCfJaTvSb2jowqoO+dmyM8nR4B+NUiec85tawwWIn0U1u7qAtdOIHL7LnCt///HOZ63VgxFIq9J1eNN8p4N8s5HxdBLUgbg
nTnm+qqoCZxzo1kqQLt4bobvXhkr2/cp8VtjJ3w0KLUiI9pVkzXNAd5Fq7lTJ+TbC3gLnU/z6Px/iG/6XFYSa7FItdLgbFEBNuL3
Pgn8dJJ+XfssiQymA3sTNmLELPBssf5D4/2JJI6+RDllXrrx19FqreYyAjsnMLF5c7u9ODanmlqewUwxsoU/xdcNzAB+IN5G3aix
zfHFIN2EVP/tJPkea6cCas65mfK9q8CbtShDLP93RrT8s2D7lhxQuM45N78DbGvQ6+4cXsWLotJC/f+sNdXEen9agkTpoM+FXWIG
6XmPO+f2Sq89MdKvcHORxJFjxPtX4duclJntS4xEdlMDM4Gj26CfSta++K5mnfxm3aMbRaXVKaeCSeMXzwJvlzCxzU3sDnyU/P2D
lB4L02tPmHhbxaHAccQp87K9dMtOrYJvPr2OVlvaLDWQdhv13443+jUrg7ecalre1SRT6Mx/ay3mzB6EVAm+MC2M2rZ8TAyFpRFz
3V/Enxcou8Rb3/c4/jx+p5iASusBwB4p+6YhjHNshlunRuFzwA1U07vAIpES7h0SpexFSDUy+EYxGn9r4NoWZ0fgz+PFONb9jFj+
VZV5JUYyu0HhiEGBJMUYe2YYvgr/38U3hiwL/jvtqZO5FxVSZdYTLepZ6byXVmMnF8ix5wLPU12VrxJnpcTSs7wBJ3qVVJr3hAz0
sPB/NdV3PNWU8Wn4JlxFhFSZ+t0mx1FLDMc/hD9mVDQ/r5P6Cb4pQpVlXgppz+Bv9eoEz6ozbzabosbhMV1Cv3rU+wdU27pGabQ1
/jxB0WPh+pz5+JPcAEmSWvRVEQMYVY88EqpMeU3K+Ds4lUnrZJWvlGDMCNWdX1CB/KQwQejxcmeDQklKP6wEXiqg31T6V4h06UZX
CZNWRz/fZg06n7skOGVV3YkZAaJ2NkZVxFfo31vgP/Q4eD3lMv8WARRC14iP2wvE2STGWSm9X+UpH13D8/gq2fQadC4rUmHvOfhs
WS0j9JvgkzC3dLETylrXUhOpDS3EvUKEdARwSRsIvapHI0cfvAx/f661/Gf3iRpQ5tiAP4xhf/9Q/PGqTohl4wzrK4R/RdGjxPWL
EZt5iVYBagKMJ20g9AaJQOVRA2ocPY5vWJAYHVXD97h9S0kx8yw1cJMYhAqhnfL3edLEOu9rKkQ1RdFZwOcIT8qpkF6AT2CN6l4l
bSD0RSFcHjWQLmWqGaPlvSJd50VYQK9q4CWzBlu2vTwlXVvgL4XsBv8PAnd0iRKWofv/sk3QqkgcoY4vMrnYrNOvI5WE0FzxYV2K
LW3S5dZUiVIiVbhPmURF2Qmhdvn0w1LzXOuc28Gss+acW9il5kHn/5lU2VaZH00EbS+lbLGScsfJ82daOrSrS9OS68e6MMG4TOyA
Npmqi+R31sv3/VJokpSUPUtn9ZA1PG7mu6rNPK+VNYxlZNGazrk3TwIDf72HbF/eWsyRbgUhGhRZh8+xd7J4Nfd+uUCjvV17D+Cv
aB0jb+APMJxOybdfGDUwImv4NhMriGsm+rkNviNJJ/hXo1Cvfa8C/lU17Y8v9ohx04qtxdSs6EYGTruY8dUdfkeNvPSRJv3+HBMz
VWpwnYe/Vav0i5DaEP03+LS0zaodgS+Y7GT96+9+syLGtSO4949hHq3FtCl/s8rOJcqdSq4VVs5O/W47vZvWpV+pEEr1IMiaDvC/
qov+1yKKN5RQ95cF/SdFrMX8P1OL2dPBEIXJdMl1u2PN+m+2a0gnaDuV8IxjL3A6DnxLVIGF/x3wByezULCGvwVsNeVnNW3/vwsi
un3n06rFbGT5uO10vMKfJZZO7EzRsbZA8TT8VWrtiFszRFlWEYzqgi8SJrCMeZQEqaos+86TqDlTchIhIV9VV1qLmZ2U6+KOJKZE
Wi3677Vx+7Z2zj0rsJPHdTy+QlVQ5NSPrneXCuA/63RPjFrMTNc1ycGVK1IW5KKATJVC3UX4jtdVBIhqKWN0V/ypH9cl83drm9B2
mfB/IRuf7ilq+OWuxUy6QAkSO18rOt62NyOVqcpj3etm7kLrgGMVHoEl9tGylnE2bgBhr25fXgH8K4EOkZB0rFrMM1J5EIqoAAt9
t8npknmpkyk4527o0WpVC/Ul59xOphy7Cq+g7py7J8cc1zvnXlsB/Oc53dNr74VlvUQtR3LAE/hWpFvhCyJtLPnoApkqVRub4k8f
nVxRokgl5MM51NTLwFMlp35tp/X9idNpfQ3w6V7UVq9t4uwvz8C3OPsdilWp6ILfKlm6fusUVmY9o9olm4m1vl2gutG9PE3UdO6+
wb22iasZRliEP6AQqsdjnEDuVfK6fcq+q0Al9BP4WoQYt4jcLVG/ngSpFwSoMbE8+SH8rRUxOPfP8Q2NpkO/QGWu3cWgHiVOp/U/
whes9tQ1vBfCOSPtYxL1i9Hx2uEvVZpLdXUD/aBaej3dk0X8a4X4PQtQkfsCbJPIn+DP0sW4GfNC/KnkqYwCurbD8HWLMVrurZcI
7C8ocAorKfhiDf/G7Hj9UTEoq4gNTKbkZ+VMilj+y/DVPoUEJzTeHKPjdez6t36Wfj3ds4CwFLMS/wlatZiF9j/k0ihdUGjH67Q+
e4cw1lRSBSpo88Tt2zLSXr0XX+Zd+IKtEKjVSTwMfIF4MfMYNfD9CP+aM5kXyfC7Hd9vOUhQQm8OVQbaVDg7lk/7Efzx8qmAArqG
ffA3f8e4Mi4BDhImCNqjUGNLdVGRjtdlS0q/DUW2GNJ/RQzix0AAJZrC/+34c/Yx3MJL8HXxg4wCOvd34W8OHSO84eZawjutR2UA
u9CD8Hn0GP5tE38d7b0M5kWSKuWb4e9B3jHSc8/BB86i3KwaiwEsE1wJ/GkgE+jf3ihBk0FEAZ3zKaLSQs4Vqtp4Cn+SaT1hN6GU
xgBN4fT78RU/MVydY/BFnYOqCmbiizRi2DLRU9MxI25KsF/iS75C3UJ7zmDWABuE68l/9Uy3T3w9FREBMBI/S3T3/Ehu4VnCVO1Q
YKTPGaAWWcjU8HP9yAAY42Qhvqw6hkH4kli+vyoLCgdoRDH+ymQAewDjZnxDohgG4T+z8QVIs/FH02eWIG39NBqyxu/jj71Hq1Qu
gwGsBbwf/vCo2hshBmENX859BxOrkr+Gr6ub6kPvCHwghv9fNgNYqPoq8EET4AlBgVvxHb1s1+xNiFNX14+jaQzJt+OPqkU9p1Am
AyghthECbR7JLfwz4BtMrE5+P743YRVnDqsa2qFFO5uuiK3/y5YWzRPEahurbuFn8cknRYA6vp7wLqZWClmJf0ZZxK8CLjVzZRtH
NwPm2sQXoi5hYsfMJvCxKQT9Nh+ylNZJpr6PA2QZhEeIBRvDLVyHr6p5lIknlK+i+wVKg0L8lfgkkj3GNpAMYN3CVfhYdgy3cIXo
RmsQvg6feJlN9Q2dYyGm1vgfLMZfaVHAKi1mJcZiWnFxF4goC02MQfv8PIYPHVfVpj62zaQNqY+idUFUqeuo6kxeumlBrPTuslRM
QO/We2zAmEDnuQ6f/PqlBH7Gyn5xUuECVRXYtiXNQBTYT4JADYMyr7Bxz+J+d/eUeU/GB7o0g8hUYQBlghF8M+dziXOqqCku5pYp
t3A5/vqYQXALx427d23ZRt9kMkDDEOgy/L14IQRSBNlOGCp9kcKiAVABY0LwL9KqGRyvkmmr8ALSRBsV6/ZQfFNnrZMrYrXbq9z3
pRUnV7fwMqMi6n0q+eruaUFNpQSpmgGglQ8Yx3chO64NSiiz5GEK2xfnSCZ2Od9WDM+5k4B4ed29Q/CFno5JsFkmgwFqggJj+JZo
l+Jv69qJ9ski6wfXaJ9V1A09UhjB5gnOENdwrE9QQG2hp4ED8a32J81jmQwGUBSwhJ0pQZw98Qco3oTvL7wLPu6fZVPUjG3xgKiC
cfNvoyJpr+8j+H8Ff57/jsk2VCeLATA6LyvYsT2+kcICYYoF+BPE23aQrAR/luCSlE7dEV+eNtknj5Up1+AbbEx6rGIyGSCtFuwn
67KKzQUZ9hKm2FuQYwdalUF74M8s1iZLt/bgxTBkgGzGsDq/0YGYM8SG2APfi/gW4Edmk0OqkcoM/jBkgOJokbQxEodjGjBAHhUy
ZIoeffJBH/2q5/t+JMMtGDLAcAwZYDiGDDAc03L8P/vuig4Lt1i4AAAAAElFTkSuQmCC
]==]

local function b64decode(s)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, 64 do lookup[chars:byte(i)] = i - 1 end
	s = (s:gsub("[^%w%+/=]", ""))
	local out = {}
	for i = 1, #s, 4 do
		local a, b, c, d = s:byte(i, i + 3)
		local v = (lookup[a] or 0) * 262144 + (lookup[b] or 0) * 4096
			+ (lookup[c] or 0) * 64 + (lookup[d] or 0)
		local b1, b2, b3 = math.floor(v / 65536), math.floor(v / 256) % 256, v % 256
		if c == 61 then
			out[#out + 1] = string.char(b1)
		elseif d == 61 then
			out[#out + 1] = string.char(b1, b2)
		else
			out[#out + 1] = string.char(b1, b2, b3)
		end
	end
	return table.concat(out)
end

local logoAsset
local function getLogoAsset()
	if logoAsset ~= nil then return logoAsset or nil end
	local ok, res = pcall(function()
		-- Butuh API file & custom asset. Kalau tidak ada, pakai monogram.
		if not (writefile and (getcustomasset or getsynasset)) then return nil end

		-- Anggap base64 tidak valid bila terlalu pendek (mis. masih
		-- placeholder atau terpotong). Fallback ke monogram.
		if type(LOGO_B64) ~= "string" or #LOGO_B64 < 500 then return nil end

		if not (isfile and isfile(LOGO_FILE)) then
			local raw = b64decode(LOGO_B64)
			-- PNG harus diawali tanda tangan 8 byte.
			if #raw < 100 or raw:sub(1, 4) ~= "\137PNG" then return nil end
			writefile(LOGO_FILE, raw)
		end
		return (getcustomasset or getsynasset)(LOGO_FILE)
	end)
	logoAsset = (ok and res and res ~= "") and res or false
	return logoAsset or nil
end

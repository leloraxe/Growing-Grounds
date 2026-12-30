-- Rebuild from source with lua tools/field_atlas.lua | rsvg-convert > assets/field-atlas.png
-- The deck uses 3.4 pixels/cm. The right strip has material ramps and a separate
-- alpha window for the glass survey display. Nothing is loaded from the game.
local function put(s,...) print(select('#',...)>0 and string.format(s,...) or s) end
local seed=12089
local function rnd(n) seed=seed*48271%2147483647;return seed%n end
put([[<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">
<defs>
<linearGradient id="glass" x2="0" y2="1">
<stop stop-color="#428ea2"/><stop offset=".58" stop-color="#18566c"/><stop offset="1" stop-color="#479ca7"/></linearGradient>
<linearGradient id="pulse" x2="0" y2="1">
<stop stop-color="#4ce4f1" stop-opacity="0"/><stop offset=".35" stop-color="#59dcfa" stop-opacity=".23"/>
<stop offset=".47" stop-color="#dcffff" stop-opacity=".91"/><stop offset=".53" stop-color="#efffff" stop-opacity=".91"/>
<stop offset=".65" stop-color="#59dcfa" stop-opacity=".23"/><stop offset="1" stop-color="#4ce4f1" stop-opacity="0"/></linearGradient>
<linearGradient id="basalt" x2=".5" y2="1">
<stop stop-color="#a7a092"/><stop offset=".52" stop-color="#948e86"/><stop offset=".89" stop-color="#ac9f8e"/><stop offset="1" stop-color="#96866d"/></linearGradient>
<linearGradient id="bevel" x2="0" y2="1"><stop stop-color="#ffffee" stop-opacity=".32"/><stop offset=".09" stop-color="white" stop-opacity="0"/><stop offset=".74" stop-opacity=".03"/><stop offset="1" stop-color="#171716" stop-opacity=".42"/></linearGradient>
<radialGradient id="foot"><stop stop-color="#18191a" stop-opacity=".9"/><stop offset="1" stop-color="#241f1b" stop-opacity="0"/></radialGradient>
<filter id="fleck" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency=".31" numOctaves="3" seed="315"/>
<feColorMatrix values="1.5 1.5 1.5 0 -1.75 1.5 1.5 1.5 0 -1.75 1.5 1.5 1.5 0 -1.75 0 0 0 0 1"/></filter>
<filter id="wear" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency=".014 .019" numOctaves="5" seed="52"/>
<feColorMatrix values="2.7 0 0 0 -1.0 2.6 0 0 0 -.99 2.4 0 0 0 -.98 0 0 0 0 1"/></filter>
<pattern id="grid" width="20" height="20" patternUnits="userSpaceOnUse">
<path d="M0 20V0H20" fill="none" stroke="#efe7d4" stroke-width=".26" opacity=".35"/>
<path d="M.28 20V.28H20" fill="none" stroke="#403e39" stroke-width=".24" opacity=".32"/></pattern>
<path id="pad" d="M-80 -134H80L108 -106V106L80 134H-80L-108 106V-106Z"/>
<path id="inner" d="M-75 -124H75L98 -101V101L75 124H-75L-98 101V-101Z"/>
<path id="trace" d="M-31 -134V-76L-63 -44V30L-42 51V94M-108 70H-77L-56 49H-44M-63 -24H-82L-108 -50"/>
<path id="bars" d="M-91 -109L-76 -94M91 -109L76 -94M-90 109L-75 94M90 109L75 94M-108 9H-63M108 9H63M-31 -87H31M-63 19H-37L-25 31H25L37 19H63M0 31V80"/>
<path id="peak" d="M-38 14L-16 -12L-9 -5L5 -24L33 10H19L5 -8L-8 10L-16 2L-26 14ZM-20 19H32L26 24H-15Z"/>
<g id="pin"><circle r="3.4" fill="#e3d4ba"/><circle cy="-.4" r="3.4" fill="#393732"/>
<circle r="2.25" fill="#958572"/><path d="M-1.25 0H1.25" stroke="#352b24" stroke-width=".65"/></g>
</defs>
<rect width="768" height="960" fill="url(#basalt)"/>
<g transform="translate(384 480) scale(3.4 -3.4)">
<use href="#pad" fill="url(#grid)"/>
<g fill="none" stroke-linejoin="round">
<use href="#pad" stroke="#756751" stroke-width="6"/>
<use href="#pad" stroke="#d0be9e" stroke-width="1.6"/>
<use href="#inner" stroke="#dfd7c6" stroke-width="2.1"/>
<use href="#inner" stroke="#594e40" stroke-width="1.1"/>
<use href="#bars" stroke="#ded4c0" stroke-width="1.15"/>
<use href="#bars" stroke="#544e48" stroke-width=".65" transform="translate(0 .35)"/>
</g>]])
-- A survey contour engraved into the stone around the mountain insignia.
for j=1,9 do
    local points={}
    for i=0,80 do
        local a=2*math.pi*i/80
        local r=13+j*5+math.cos(4*a+j*.25)*2.5+math.sin(6*a)*2
        points[#points+1]=string.format('%.2f,%.2f',math.cos(a)*r,-26+math.sin(a)*r*.86)
    end
    put('<polygon points="%s" fill="none" stroke="#434139" stroke-width=".43" opacity=".44"/>',table.concat(points,' '))
end
put([[<g transform="translate(0 -26) scale(1 -1)">
<use href="#peak" fill="#ddd0b4" transform="translate(0 1)" opacity=".9"/>
<use href="#peak" fill="#605c53"/><path d="M5 -24L0 -6L5 -10L13 -1 11 -9Z" fill="#e3d6bf"/>
<path d="M-16 -24l1.6 5 5 1.6-5 1.6-1.6 5-1.6-5-5-1.6 5-1.6Z" fill="#ebe5cf"/></g>
<ellipse cy="101" rx="68" ry="46" fill="url(#foot)"/>]])
for _,s in ipairs({1,-1}) do
    put('<g transform="scale(%d 1)">',s)
    put([[<path d="M-107 -106L-80 -133H-65L-107 -91ZM-107 106L-80 133H-65L-107 91Z" fill="#6a5c4a" stroke="#ccbaa1" stroke-width="1"/>
<use href="#pin" x="-87" y="111"/><use href="#pin" x="-87" y="-111"/>
<use href="#pin" x="-100" y="57"/><use href="#pin" x="-100" y="-34"/>
<path d="M-94 85H-77L-69 93 M-94 -70H-84L-69 -85H-48" stroke="#564e40" stroke-width="1" fill="none"/>]])
    for i=1,6 do put('<path d="M%d -102l4 3" stroke="#584f44" stroke-width="1.2"/>',-65+4*i) end
    put('</g>')
end
put('</g>')
-- Material bands are UV ramps so a single atlas can shade all the bevels.
local finishes={
 {'352f2a','635b50','948878','b3aa98','dcd7c7'}, -- stone
 {'211e1d','3e3834','554f49','716c64','978d7b'}, -- smoked slate
 {'201b16','554536','897057','b69b76','e8d4ae'}, -- aged metal
 {'0b1215','1f2729','363c40','515654','818782'}, -- gunmetal
 {'28656d','4895a0','7ac7ce','a8e3e3','e3ffff'}, -- indicator
 {'302c26','635c52','a69f93','d2cbbb','f2eddf'}  -- pale ceramic
}
for i,ramp in ipairs(finishes) do
    put('<g transform="translate(768 %d)"><defs><linearGradient id="r%d">',(i-1)*112,i)
    for k,c in ipairs(ramp) do put('<stop offset="%.2f" stop-color="#%s"/>',(k-1)*.25,c) end
    put('</linearGradient></defs><rect width="256" height="112" fill="url(#r%d)"/><rect width="256" height="112" fill="url(#bevel)"/></g>',i)
end
put([[<clipPath id="stoneArea"><path d="M0 0H1024V672H768V960H0Z"/></clipPath><g clip-path="url(#stoneArea)"><rect width="1024" height="960" filter="url(#wear)" opacity=".125"/>
<rect width="1024" height="960" filter="url(#fleck)" opacity=".09"/></g>]])
-- Narrow highlights on the cast edges and a brushed grain on the metal.
for _,band in ipairs({2,3,4}) do
    put('<g transform="translate(768 %d)">',(band-1)*112)
    for i=1,88 do
        put('<path d="M%d %dh%d" stroke="%s" opacity=".115" stroke-width=".8"/>',rnd(214),rnd(106)+2,rnd(38)+3,i%2==0 and '#f2ebd1' or '#251f18')
    end
    put('<path d="M0 5H256" stroke="#ffeed6" stroke-width="2" opacity=".38"/></g>')
end
-- Chips only along the outside edge of the two long stone faces.
for _,s in ipairs({-1,1}) do
    for i=1,68 do
        put('<path d="M%d %dl%d -1" stroke="#574c3b" stroke-width="%d" opacity=".43"/>',384+s*(363-rnd(8)),126+rnd(705),-s*rnd(7),1+rnd(3))
    end
end
for i=1,2700 do
    local x,y=rnd(1024),rnd(960)
    if x<768 or y<672 then
        put('<path d="M%d %dl%d %d" stroke="%s" opacity=".21" stroke-width="%.1f"/>',x,y,1+rnd(5),rnd(4)-2,i%3==0 and '#fff7de' or '#2b221e',.5+rnd(17)*.1)
    end
end
for _,s in ipairs({1,-1}) do
    put('<g transform="translate(384 480) scale(%s -3.4)" stroke-linejoin="bevel" fill="none">',3.4*s)
    put([[<use href="#trace" stroke="#e1d6b8" stroke-width="4.6"/>
<use href="#trace" stroke="#413e39" stroke-width="3.9"/>
<use href="#trace" stroke="#7fbdc2" stroke-width="2.3"/>
<use href="#trace" stroke="#c2ecf1" stroke-width="1.35"/>
<path d="M-31 -79L-38 -86H-47M-84 80H-79L-73 86" stroke="#a1dce0" stroke-width="1.2"/></g>]])
end
-- The floating display is a contour map with a marked survey point and scale.
put([[<g transform="translate(779 709)">
<path d="M2 16L16 2H213L232 21V104L218 118H15L2 105Z" fill="url(#glass)" fill-opacity=".64" stroke="#a2eef8" stroke-width="2"/>
<path d="M8 17L18 7H92M16 113H158M226 102V26L209 8H176" fill="none" stroke="#caffff" stroke-width="2.5"/>
<path d="M173 8V112M15 86H165M37 14V105M66 14V105M95 14V105M124 14V105M153 14V105M10 28H165M10 57H165" stroke="#a2fbfa" opacity=".35" fill="none"/>]])
for j=1,6 do
    local p={}
    for i=0,60 do
        local a=i*math.pi/30
        local r=5+j*6+math.sin(3*a)*4+math.cos(5*a-j*.2)*3
        p[#p+1]=string.format("%.1f,%.1f",87+1.55*r*math.cos(a),59+r*math.sin(a))
    end
    put('<polygon points="%s" stroke="#92ffff" stroke-width="1.55" fill="none" opacity=".92"/>',table.concat(p,' '))
end
put([[<path d="M87 20V43M87 75V102M43 59H68M106 59H156" stroke="#ecffff" stroke-width="2.4"/>
<path d="M87 48l11 11-11 11-11-11Z" fill="#f2ffff" stroke="#b0fafa"/>
<path d="M197 17L208 40L197 34L186 40Z" fill="#d2fffd"/>
<path d="M181 54H216M181 62H201M181 70H209M181 96H217" stroke="#affff9" stroke-width="3.4"/>
<path d="M182 90v-8m8 8v-6m8 6V78m8 12v-9m8 9v-6" stroke="#affff9" stroke-width="3"/></g>
<rect x="780" y="868" width="232" height="64" fill="url(#pulse)"/>
<path d="M781 900l9 -6v12Z M1011 900l-9 -6v12Z" fill="#e8ffff"/></svg>]])

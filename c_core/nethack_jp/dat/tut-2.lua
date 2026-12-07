-- Modified by NetHackJP contributor @satokiyon; latest change date: 2026-05-19.

des.level_init({ style = "solidfill", fg = " " });
des.level_flags("mazelevel", "noflip",
                "nomongen", "nodeathdrops", "noautosearch");

des.map([[
--------------
|............|
|............|
|............|
|............|
|............|
|............|
--------------
]]);


des.region(selection.area(01,01, 73, 16), "lit");

des.stair({ dir = "up", coord = { 2,2 } });

-- DartHack: キー文字にボタンラベルを併記する
local tut_cmd_labels = {
   up = "上る",
};

local function tut_key(command)
   local key_text = nh.eckey(command);
   local label = tut_cmd_labels[command];
   if (label ~= nil) then
      return key_text .. " [" .. label .. "]";
   end
   return key_text;
end

des.engraving({ coord = { 1,1 }, type = "burn", text = "階段を上るには '" .. tut_key("up") .. "' を使う", degrade = false });


des.trap({ type = "magic portal", coord = { 11,5 }, seen = true });

des.non_diggable();


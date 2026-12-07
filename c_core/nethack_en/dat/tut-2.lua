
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

-- DartHack (日本語コア NetHackJP に合わせた独自実装): キー文字にボタンラベルを併記する
local tut_cmd_labels = {
   up = "Up",
};

local function tut_key(command)
   local key_text = nh.eckey(command);
   local label = tut_cmd_labels[command];
   if (label ~= nil) then
      return key_text .. " [" .. label .. "]";
   end
   return key_text;
end

des.engraving({ coord = { 1,1 }, type = "burn", text = "Use '" .. tut_key("up") .. "' to go up the stairs", degrade = false });


des.trap({ type = "magic portal", coord = { 11,5 }, seen = true });

des.non_diggable();

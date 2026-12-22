# grid.sh "pose1,pose2,..." salida.png  -> una captura por pose (cámara 3/4 delantera) y rejilla
cd /c/Users/ivanl/AppData/Local/Temp/claude/s/172913326686/scratchpad/practicas
IFS=, read -ra PS <<< "$1"; files=()
for p in "${PS[@]}"; do
  node sheet_poses.js $p >/dev/null
  (cd ../mcp && timeout 200 node mcp.js execute_luau @../practicas/sheet.json >/dev/null && IMG=../practicas/g_$p.png timeout 200 node mcp.js screen_capture "{\"capture_id\":\"g_$p\",\"camera_position\":[-6,55.5,210],\"look_at_position\":[0,52.3,220],\"datamodel_type\":\"Edit\"}" >/dev/null)
  files+=("g_$p.png")
done
/c/Users/ivanl/AppData/Local/Python/bin/python.exe -I -c "
import sys
from PIL import Image, ImageDraw
fs=sys.argv[2:]; out=sys.argv[1]; W,H=420,300; cols=min(5,len(fs)); rows=(len(fs)+cols-1)//cols
o=Image.new('RGB',(W*cols,H*rows))
for i,f in enumerate(fs):
  im=Image.open(f).convert('RGB'); w,h=im.size; im=im.crop((w*0.25,h*0.12,w*0.75,h*0.72)).resize((W,H))
  ImageDraw.Draw(im).text((8,8),f[2:-4],fill=(0,0,0)); o.paste(im,((i%cols)*W,(i//cols)*H))
o.save(out)" "$2" "${files[@]}"
rm -f "${files[@]}"

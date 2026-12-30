# sheet.py PREFIX OUT keys... : contact sheet, 4 columns
import sys,glob
from PIL import Image,ImageDraw
p,o,*k=sys.argv[1:]; W,H=480,225
g=Image.new("RGB",(W*4,(H+4)*((len(k)+3)//4)))
for i,x in enumerate(k):
    f=glob.glob(f"/tmp/play/s?/{p}-{x}.png")
    if f: g.paste(Image.open(f[0]).convert("RGB").resize((W,H)),((i%4)*W,(i//4)*(H+4)))
g.save(o)

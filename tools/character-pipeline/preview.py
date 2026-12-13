import sys
from PIL import Image
src,dst,scale=sys.argv[1],sys.argv[2],int(sys.argv[3])
im=Image.open(src).convert("RGBA")
bg=Image.new("RGBA",im.size,(0,96,128,255)); bg.alpha_composite(im)
bg.resize((im.width*scale,im.height*scale),Image.NEAREST).save(dst)

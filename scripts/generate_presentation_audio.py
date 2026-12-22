#!/usr/bin/env python3
"""Original short UI tones, mono 22.05 kHz PCM. No third-party samples."""
from pathlib import Path
import math, struct, wave
sounds={
 'stamp':(.16,[(110,0,.12),(220,.02,.10)]),
 'package':(.25,[(190,0,.09),(320,.06,.12),(480,.13,.10)]),
 'bell':(.34,[(880,0,.3),(1320,0,.26)]),
 'combo':(.38,[(523,0,.18),(659,.08,.18),(784,.16,.20)]),
 'big':(.45,[(523,0,.20),(659,.09,.20),(1046,.20,.24)]),
 'final':(.50,[(392,0,.28),(523,.1,.29),(784,.2,.29)])}
for name,(duration,notes) in sounds.items():
 data=[]
 for i in range(round(duration*22050)):
  t=i/22050;v=0
  for frequency,start,length in notes:
   age=t-start
   if 0<=age<length:
    env=min(age/.008,1)*(1-age/length)**2
    v+=math.sin(2*math.pi*frequency*age)*env*.20
  data.append(struct.pack('<h',round(max(-1,min(1,v))*20000)))
 with wave.open(str(Path('assets/audio')/(name+'.wav')),'wb') as f:
  f.setparams((1,2,22050,0,'NONE','not compressed'));f.writeframes(b''.join(data))

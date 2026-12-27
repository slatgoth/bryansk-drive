"""Build seamless mono loop assets from explicitly CC0 public MP3 previews.
Source MP3s must be available in tests/audio/source (see data/ENGINE_AUDIO.md).
"""
import soundfile as sf
import scipy.signal as sig
import numpy as np
from pathlib import Path
src=Path("tests/audio/source")
dst=Path("assets/audio/engine")
dst.mkdir(parents=True,exist_ok=True)
sets=[
 ("idle_880","mini_idle",.22,1.9,880),
 ("low_1530","elantra",10.9,14.4,1530),
 ("mid_2440","elantra",21.2,24.4,2440),
 ("upper_3720","mini_contact",54.0,58.4,3720),
 ("high_4320","mini_contact",29.7,33.6,4320),
]
for name,file,a,b,rpm in sets:
 y,fs=sf.read(src/(file+".mp3"))
 if y.ndim>1: y=y.mean(axis=1)
 y = y[int(a*fs):int(b*fs)]
 from math import gcd
 g=gcd(fs,24000); y=sig.resample_poly(y,24000//g,fs//g)
 y=sig.sosfiltfilt(sig.butter(2,[23,5200],btype="bandpass",fs=24000,output="sos"),y)
 # Find an embedded loop-end with positive correlation to the opening 80 ms.
 # Overlap end into beginning using an amplitude-preserving raised cosine.
 n=1920; head=y[:n]
 candidates=np.arange(len(y)-n-2400,len(y)-n,8)
 scored=[]
 for j in candidates:
  x=y[j:j+n]
  corr=np.dot(x,head)/max(1e-12,np.linalg.norm(x)*np.linalg.norm(head))
  scored.append(corr)
 end=int(candidates[np.argmax(scored)])
 overlap=y[end:end+n]
 w=.5-.5*np.cos(np.linspace(0,np.pi,n))
 loop=np.concatenate((head*w+overlap*(1-w),y[n:end]))
 # Mild harmonic reinforcement, not distortion; normalized RMS allows accurate
 # crossfade loudness. Preserve the actual recordings' harmonic texture.
 loop -= loop.mean(); loop/=max(np.sqrt(np.mean(loop**2)),1e-8)
 loop=np.tanh(loop*.32);loop-=loop.mean()
 sf.write(dst/(name+".wav"),loop,24000,subtype="PCM_16")
 print(name,len(loop),round(len(loop)/24000,2),round(max(scored),3),round(np.sqrt(np.mean(loop**2)),3),round(np.max(np.abs(loop)),3))

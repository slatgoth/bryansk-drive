"""Deterministic original synthesized SFX (not recordings), CC0-compatible project originals."""
import numpy as np, wave, pathlib
root=pathlib.Path(__file__).resolve().parents[1]/'assets/audio/road'
root.mkdir(parents=True,exist_ok=True)
sr=24000; rng=np.random.default_rng(42)
def noise(n,lo,hi):
    f=np.fft.rfftfreq(n,1/sr)
    shape=(1-np.exp(-(f/max(lo,1))**2))*np.exp(-(f/hi)**2)
    a=np.fft.rfft(rng.normal(size=n))*shape
    g=np.fft.irfft(a,n)
    return g/max(np.std(g),1e-8)
def save(name,x):
    x=np.asarray(x); x=x/max(1,np.max(np.abs(x))/.84)
    with wave.open(str(root/(name+'.wav')),'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(sr)
        w.writeframes((x*32767).astype('<i2').tobytes())
n=sr*4;t=np.arange(n)/sr
for name,low,high,tread,mid in [('dry',75,900,0.12,0.18),('wet',100,3800,0.06,0.16),('snow',90,1100,0.08,0.32),('ice',140,1700,0.025,0.1)]:
    modulation=1+0.12*np.sin(2*np.pi*7*t)+0.04*np.sin(2*np.pi*19*t)
    a=(noise(n,low,high)*0.20+noise(n,250,650)*mid+np.sin(2*np.pi*71*t)*tread)*modulation
    if name=='snow': a*=0.87+0.13*np.sin(2*np.pi*13*t)
    save('rolling_'+name,a)
save('wind',0.17*noise(n,350,4800)+0.10*noise(n,100,900))
for name,hiss,tone in [('dry',.14,.20),('wet',.22,.11),('snow',.20,.02),('ice',.14,.03)]:
    a=0.15*noise(n,200,1250)+hiss*noise(n,1400,5400)
    # Quasiperiodic squeal with modulation; non-tonal on snow/ice.
    a+=tone*(np.sin(2*np.pi*790*t+3*np.sin(2*np.pi*4*t))+.55*np.sin(2*np.pi*1360*t+2*np.sin(2*np.pi*6*t)))
    save('slip_'+name,a)
a=0.25*noise(n,140,1100)+0.15*np.sin(2*np.pi*105*t)
save('abs',a*(np.maximum(0,np.sin(2*np.pi*13*t))**2))
for name,dur,lo,hi,base in [('bump',.32,38,800,55),('impact',.56,45,3000,66)]:
    n=int(sr*dur);t=np.arange(n)/sr
    env=(1-np.exp(-t*170))*np.exp(-t*(16 if name=='bump' else 9))
    save(name,env*(.40*noise(n,lo,hi)+.45*np.sin(2*np.pi*base*t)+.18*np.sin(2*np.pi*base*1.7*t)))

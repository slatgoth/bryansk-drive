"""Deterministically synthesize original automotive cabin one-shot SFX.
No external recording, music, or model is used. NumPy + Python wave only.
"""
from pathlib import Path
import math, wave
import numpy as np
RATE=44100
OUT=Path('assets/audio/cabin'); OUT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(87219)

def tt(seconds):return np.arange(int(RATE*seconds))/RATE

def smooth_noise(t, low=100, high=3500):
    n=rng.standard_normal(len(t)); f=np.fft.rfftfreq(len(n),1/RATE); z=np.fft.rfft(n)
    envelope=(1-np.exp(-(f/max(low,1))**2))*np.exp(-(f/high)**2)
    n=np.fft.irfft(z*envelope,n=len(n)); return n/max(1e-6,np.std(n))

def impulse(t,start,amplitude=1.,freq=800,decay=.017,bright=3500):
    u=t-start; gate=(u>=0).astype(float); u=np.maximum(u,0)
    env=(1-np.exp(-u/.0007))*np.exp(-u/decay)*gate
    reson=(np.sin(2*np.pi*freq*u)+.37*np.sin(2*np.pi*freq*1.63*u)+.15*np.sin(2*np.pi*freq*2.7*u))
    return amplitude*env*(.48*reson+.52*smooth_noise(t,180,bright))

def tail(x, seconds=.012):
    n=min(len(x)//2,int(seconds*RATE)); x[:n]*=np.linspace(0,1,n); x[-n:]*=np.linspace(1,0,n);return x

def out(name,x,peak=.76):
    x=np.array(x,float); x-=np.mean(x); x=tail(x,.006)
    x=x/max(1e-8,np.max(np.abs(x)))*peak; pcm=np.asarray(np.clip(x,-1,1)*32767,dtype='<i2')
    with wave.open(str(OUT/(name+'.wav')),'wb') as w:w.setparams((1,2,RATE,len(pcm),'NONE','not compressed'));w.writeframes(pcm.tobytes())

def relay(name,f,b):
    t=tt(.075); x=impulse(t,.004,1,f,.010,b)+impulse(t,.013,.32,f*.69,.006,b*.8);out(name,x,.73)
relay('relay_tick',1370,5800); relay('relay_tock',945,4200)
t=tt(.07);out('switch_click',impulse(t,.004,1,1120,.009,4500)+impulse(t,.013,.4,520,.008,3000),.7)
t=tt(.085);out('stalk_click',impulse(t,.004,.8,570,.018,3000)+impulse(t,.021,.5,1150,.009,4300),.72)
t=tt(.16);out('belt_latch',impulse(t,.011,.65,650,.018,4000)+impulse(t,.033,1,1750,.017,8000)+impulse(t,.045,.36,825,.027,5000),.77)
t=tt(.13);out('belt_release',impulse(t,.007,1,1270,.014,5300)+impulse(t,.034,.40,380,.027,2100),.74)
# Warning sound is a single non-musical dashboard buzzer, shaped transients.
t=tt(.15); a=np.sin(np.pi*np.clip(t/.15,0,1))**.45; f=1120+6*np.sin(2*np.pi*26*t); phase=2*np.pi*np.cumsum(f)/RATE;out('belt_warning',a*(np.sin(phase)+.22*np.sin(3*phase)+.06*np.sin(5*phase)),.72)
t=tt(.22);out('gear_select',impulse(t,.008,.52,230,.055,1800)+impulse(t,.048,.8,560,.022,3700)+impulse(t,.098,.65,290,.034,2400)+.07*smooth_noise(t,350,2300)*np.exp(-((t-.05)/.045)**2),.78)
t=tt(.16);out('gear_neutral',impulse(t,.008,.48,290,.035,2250)+impulse(t,.056,.75,705,.018,3400),.72)
t=tt(.36); x=impulse(t,.012,.65,255,.035,2300)
for i in range(5):x+=impulse(t,.045+i*.039,.70+i*.06,900+i*54,.016,6200)
x+=impulse(t,.264,.4,350,.040,2500);out('handbrake_pull',x,.78)
t=tt(.20);out('handbrake_release',impulse(t,.007,.65,1600,.011,5000)+impulse(t,.029,1,410,.040,2600)+impulse(t,.077,.30,270,.030,2100),.76)
t=tt(.17);out('drivetrain_clunk',impulse(t,.006,1,135,.055,1800)+impulse(t,.018,.5,280,.027,2200),.77)
# Wiper cycles: moving rubber against glass, motor gearing, faint water hiss.
# Runtime pitches the 0.88s recorded-design sweep to actual mechanism position rate.
for direction in ('out','back'):
 for wet in (False,True):
    t=tt(.88); p=t/t[-1]; motion=np.sin(np.pi*p)**.68
    grain=smooth_noise(t,420 if wet else 180,3800 if wet else 2200)
    motor_phase=2*np.pi*np.cumsum(105+16*np.sin(np.pi*p)+4*np.sin(2*np.pi*4.3*t))/RATE
    motor=.12*np.sin(motor_phase)+.04*np.sin(3*motor_phase)
    rubbing=(.17 if wet else .32)*grain*(.62+.38*np.sin(2*np.pi*(6 if wet else 8.5)*t)**2)
    x=motion*(rubbing+motor)+impulse(t,.006,.12,230,.030,1700)+impulse(t,.80,.20,310 if direction=='out' else 225,.035,1900)
    out(f'wiper_{direction}'+('_wet' if wet else ''),x,.59)
t=tt(1.7); motion=np.sin(np.pi*np.clip(t/1.7,0,1))**.50; ph=2*np.pi*np.cumsum(220+14*np.sin(2*np.pi*9*t))/RATE;out('washer_spray',motion*(.34*smooth_noise(t,380,5500)+.09*np.sin(ph)+.035*np.sin(2*ph)),.65)
# Automotive traffic horn: two mechanical resonators with attack, pressure
# modulation and harmonic distortion. Short warning sound, not music.
t=tt(.32); envelope=(1-np.exp(-t/.016))*np.minimum(1,np.maximum(0,(.32-t)/.043)); x=np.zeros_like(t)
for f,amp in [(395,.78),(480,.55)]:
 phase=2*np.pi*np.cumsum(f+3*np.sin(2*np.pi*7*t))/RATE
 x+=amp*(np.sin(phase)+.28*np.sin(2*phase)+.20*np.sin(3*phase)+.06*np.sin(5*phase))
x=np.tanh(x*1.45)+.03*smooth_noise(t,350,3400);out('horn',envelope*x,.80)
print('Generated',len(list(OUT.glob('*.wav'))),'mono 44.1kHz PCM16 clips')

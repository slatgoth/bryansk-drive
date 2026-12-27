"""Decode verified CC0 Freesound HQ preview recordings, seamless stereo loops.
No music sourced. Original previews retained for provenance."""
from pathlib import Path
import hashlib,json,wave
import numpy as np
import miniaudio
project=Path(__file__).resolve().parents[1]
root=project/"assets/audio/world"
source_root=project/"tests/audio/source"
sources=[
 ("523374_field_source.mp3","field_day_loop.wav","523374","nickmaysoundmusic","https://freesound.org/people/nickmaysoundmusic/sounds/523374/","https://cdn.freesound.org/previews/523/523374_1287465-hq.mp3"),
 ("189862_traffic_source.mp3","traffic_far_loop.wav","189862","anjuoh","https://freesound.org/people/anjuoh/sounds/189862/","https://cdn.freesound.org/previews/189/189862_2327772-hq.mp3")
]
rate=22050
records=[]
for src,dst,id,author,url,preview in sources:
 decoded=miniaudio.decode_file(str(source_root/src),output_format=miniaudio.SampleFormat.SIGNED16,nchannels=2,sample_rate=rate)
 x=np.array(decoded.samples,dtype=np.float32).reshape(-1,2)/32768
 # eliminate DC and tiny MP3 edge artifacts; keep original stereo image.
 x=x[int(rate*.25):-int(rate*.25)]; x-=x.mean(axis=0)
 # Actual 1.5 s equal-power overlap; concatenate end-to-start at a smooth boundary.
 n=int(rate*1.5); theta=np.linspace(0,np.pi/2,n,dtype=np.float32)[:,None]
 cross=x[-n:]*np.cos(theta)+x[:n]*np.sin(theta)
 x=np.concatenate([cross,x[n:-n]],axis=0)
 # Similar quiet variation; target RMS -17dBFS with soft peak limit -3dBFS.
 rms=np.sqrt(np.mean(x*x)); gain=10**(-17/20)/max(rms,1e-8)
 x=0.7079*np.tanh(x*gain/0.7079)
 with wave.open(str(root/dst),"wb") as w:
  w.setnchannels(2);w.setsampwidth(2);w.setframerate(rate);w.writeframes(np.rint(np.clip(x,-1,1)*32767).astype("<i2").tobytes())
 # Godot WAV import loop enabled below by runtime, no sample in project source altered.
 rec={"source":"tests/audio/source/"+src,"output":dst,"license":"CC0 1.0","license_url":"https://creativecommons.org/publicdomain/zero/1.0/","author":author,"freesound_id":id,"page":url,"preview":preview,"source_sha256":hashlib.sha256((source_root/src).read_bytes()).hexdigest(),"output_sha256":hashlib.sha256((root/dst).read_bytes()).hexdigest(),"duration_seconds":round(len(x)/rate,3),"sample_rate":rate,"channels":2,"rms_dbfs":round(float(20*np.log10(np.sqrt(np.mean(x*x)))),2),"peak_dbfs":round(float(20*np.log10(np.abs(x).max())),2)}
 records.append(rec);print(rec)
(root/"manifest.json").write_text(json.dumps(records,indent=2),encoding="utf-8")

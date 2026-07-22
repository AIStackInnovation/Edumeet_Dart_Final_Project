import wave
import math
import struct
import os

os.makedirs('assets/sounds', exist_ok=True)

def write_wav(filename, duration_ms, sample_rate, gen_func):
    num_samples = int((sample_rate * duration_ms) / 1000)
    path = os.path.join('assets/sounds', filename)
    
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sample_rate)
        
        frames = bytearray()
        attack_samples = int((sample_rate * 4) / 1000) # 4ms attack ramp
        
        for i in range(num_samples):
            t = i / sample_rate
            val = gen_func(t, duration_ms / 1000)
            
            if i < attack_samples:
                val *= (i / attack_samples)
                
            val = max(-1.0, min(1.0, val))
            sample = int(val * 4095)
            
            frames.extend(struct.pack('<h', sample))
            
        w.writeframes(frames)
    print(f"Generated {filename} ({len(frames)} bytes)")

# 1. tap.wav: 60ms, 1000Hz sine, very fast exponential decay
def gen_tap(t, dur):
    envelope = math.exp(-80 * t)
    return math.sin(2 * math.pi * 1000 * t) * envelope

write_wav('tap.wav', 60, 44100, gen_tap)

# 2. success.wav: ~420ms, two overlapping bell dings
def gen_success(t, dur):
    val1 = math.sin(2 * math.pi * 880 * t) + 0.25 * math.sin(2 * math.pi * 1760 * t)
    env1 = math.exp(-12 * t)
    
    val2 = 0.0
    if t > 0.120:
        t2 = t - 0.120
        val2 = math.sin(2 * math.pi * 1320 * t2) + 0.25 * math.sin(2 * math.pi * 2640 * t2)
        env2 = math.exp(-10 * t2)
        val2 *= env2
        
    return (val1 * env1 + val2) * 0.7

write_wav('success.wav', 420, 44100, gen_success)

# 3. error.wav: 200ms, 300Hz sine + 150Hz undertone, muted thud decay
def gen_error(t, dur):
    val = math.sin(2 * math.pi * 300 * t) + 0.5 * math.sin(2 * math.pi * 150 * t)
    env = math.exp(-15 * t)
    return val * env

write_wav('error.wav', 200, 44100, gen_error)

# 4. page.wav: 180ms, soft airy whoosh
def gen_page(t, dur):
    val = (math.sin(2 * math.pi * 800 * t) + 
           math.sin(2 * math.pi * 1200 * t) + 
           math.sin(2 * math.pi * 1700 * t) + 
           math.sin(2 * math.pi * 2300 * t)) * 0.25
    env = math.sin(math.pi * (t / dur))
    return val * env

write_wav('page.wav', 180, 44100, gen_page)

# 5. notification.wav: 400ms, bell "ting"
def gen_notification(t, dur):
    val = (math.sin(2 * math.pi * 1050 * t) + 
           0.35 * math.sin(2 * math.pi * 1050 * 2.76 * t) + 
           0.12 * math.sin(2 * math.pi * 1050 * 5.4 * t))
    env = math.exp(-8 * t)
    return val * env

write_wav('notification.wav', 400, 44100, gen_notification)

import numpy as np

REC = np.dtype([
    ("sec", "<u4"), ("usec", "<u4"), ("incl", "<u4"), ("orig", "<u4"),  # pcap record header
    ("net", "V42"),                                    # Ethernet + IP + UDP headers
    ("magic", "<u2"), ("rssi", "i1"), ("fc", "u1"),
    ("mac", "u1", 6), ("seq", "<u2"), ("core", "<u2"),
    ("chanspec", "<u2"), ("chip", "<u2"), ("csi", "<u4", 256),
])                                                     # 1100 bytes per record

def read_csi(path):
    r = np.memmap(path, dtype=REC, mode="r", offset=24,
                  shape=((np.memmap(path, mode="r").size - 24) // REC.itemsize,))
    assert (r["incl"] == 1084).all() and (r["magic"] == 0x1111).all(), "unexpected packet"
    return r

def unpack(raw):
    raw = raw.astype(np.int64)
    re, im, e = (raw >> 18) & 0x7FF, (raw >> 6) & 0x7FF, raw & 0x3F
    e = np.where(e >= 32, e - 64, e)
    re = np.where(raw & (1 << 29), -re, re)
    im = np.where(raw & (1 << 17), -im, im)
    H = (re + 1j * im) * np.exp2(e)
    return np.fft.fftshift(H, axes=-1)                 # index 128 = centre of the channel

if __name__ == "__main__":
    import sys
    r = read_csi(sys.argv[1])
    t = r["sec"] + r["usec"] * 1e-6
    core = (r["core"] >> 8) & 7
    H0 = unpack(r["csi"][core == 0])                   # one row per frame, core 0
    print(H0.shape, "%.0f frames/s" % ((len(H0) - 1) / (t[-1] - t[0])))

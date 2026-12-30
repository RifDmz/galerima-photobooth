# Architecture

```text
Canon EOS 1100D
      │ USB PTP
      ▼
Xiaomi Pad 6
┌──────────────────────────────────────┐
│ Flutter                              │
│  Home → Capture → Preview → Process  │
│                                      │
│ MethodChannel                        │
│      ▼                               │
│ Kotlin CanonPtpCamera                │
│                                      │
│ Composer → final.jpg                 │
│       ├──── IPP/Wi-Fi ───► L8050     │
│       └──── HTTPS ───────► Drive     │
└──────────────────────────────────────┘
```

## Photo mapping ke template

Template `1365 × 2048` memiliki enam slot. Foto di-crop dengan mode `cover`, center crop, lalu template transparan diletakkan sebagai overlay paling atas.

```text
1 = kiri atas
2 = kiri tengah
3 = kiri bawah
4 = kanan atas
5 = kanan tengah
6 = kanan bawah
```

Approximate bounding rectangles yang sudah dikalibrasi dari file desain:

```text
1: x=76,  y=460,  w=532, h=364
2: x=99,  y=887,  w=523, h=358
3: x=67,  y=1321, w=542, h=354
4: x=777, y=487,  w=515, h=344
5: x=784, y=916,  w=527, h=342
6: x=752, y=1326, w=544, h=352
```

Rotasi/dekorasi window berasal dari alpha mask template, sehingga foto hanya tampak di area lubang template.

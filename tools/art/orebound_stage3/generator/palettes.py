"""Faction palettes (sRGB 0-1). Concord / Freeholder / Syndicate + neutral industrial."""
def rgb(h):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4))

CONCORD = dict(hull=rgb('#c8ccd0'), dark=rgb('#3a3f45'), engine=rgb('#24272b'), accent=rgb('#1aa7c4'), trim=rgb('#8e969e'),
               glass=rgb('#0a1422'), glow=rgb('#35d8ff'), wear_metal=rgb('#9a9fa5'), hazard_a=rgb('#e8a317'), hazard_b=rgb('#1a1a1c'),
               grime=0.22, rock=rgb('#555555'))
FREEHOLDER = dict(hull=rgb('#8f6a36'), dark=rgb('#33302a'), engine=rgb('#2b2622'), accent=rgb('#6f8560'), trim=rgb('#6b5a44'),
                  glass=rgb('#101a18'), glow=rgb('#ffb04a'), wear_metal=rgb('#7a6a58'), hazard_a=rgb('#e0a020'), hazard_b=rgb('#1c1a16'),
                  grime=0.38, patches=[rgb('#7b3a1d'), rgb('#6b7d58'), rgb('#a98445'), rgb('#5a3a28')], patch_prob=0.28, rock=rgb('#555555'))
SYNDICATE = dict(hull=rgb('#2a2b2f'), dark=rgb('#151618'), engine=rgb('#1b1b1d'), accent=rgb('#b0141f'), trim=rgb('#d98a12'),
                 glass=rgb('#150b0c'), glow=rgb('#ff3a22'), wear_metal=rgb('#6a6c70'), hazard_a=rgb('#d98a12'), hazard_b=rgb('#101012'),
                 grime=0.25, rock=rgb('#555555'))
NEUTRAL = dict(hull=rgb('#9aa0a6'), dark=rgb('#34383d'), engine=rgb('#26292c'), accent=rgb('#c9a227'), trim=rgb('#6f757b'),
               glass=rgb('#0a1422'), glow=rgb('#ffa31a'), wear_metal=rgb('#a5a9ad'), hazard_a=rgb('#f0a010'), hazard_b=rgb('#161618'),
               grime=0.3, rock=rgb('#555555'))

PIRATE = dict(hull=rgb('#4a3f38'), dark=rgb('#22201f'), engine=rgb('#1d1a19'), accent=rgb('#b3141c'), trim=rgb('#6b5a48'), glass=rgb('#140b0b'),
              glow=rgb('#ff3b2a'), wear_metal=rgb('#8a7a68'), hazard_a=rgb('#d98a12'), hazard_b=rgb('#121212'), grime=0.45,
              patches=[rgb('#6d3318'), rgb('#55595e'), rgb('#8a6a30'), rgb('#7a1a18')], patch_prob=0.35, rock=rgb('#555555'))

EXOTIC = dict(CONCORD)
EXOTIC.update(hull=rgb('#3b3552'), dark=rgb('#1a1626'), accent=rgb('#8a5cff'), trim=rgb('#5e5780'), glow=rgb('#a97bff'), wear_metal=rgb('#9a94b8'), grime=0.2)

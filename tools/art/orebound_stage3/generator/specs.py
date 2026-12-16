import palettes as P
import designs2 as D
TRI = dict(S=(8000, 14000), M=(12000, 20000), L=(20000, 32000), XL=(30000, 48000))
LEN = dict(S=24.0, M=36.0, L=52.5, XL=75.0)
def ship(i, name, size, fn, pal, tex, role, cat='ships', kind='npc_ship'):
    return dict(id=i, name=name, size=size, fn=fn, pal=pal, tex=tex, tri=TRI[size], scale='x', val=LEN[size], cat=cat, kind=kind, role=role)
def struct(i, name, fn, pal, tri, val, role, cat='stations', kind='station', tex=2048, nlod=3, scale='max', **kw):
    return dict(id=i, name=name, fn=fn, pal=pal, tex=tex, tri=tri, scale=scale, val=val, cat=cat, kind=kind, role=role, nlod=nlod, center='axis' if cat in ('stations', 'structures') else 'bbox',
                lod_mult=(3, 10, 30) if cat in ('stations', 'structures') else (5, 16.7, 50), **kw)
SP = {}
st = D.STY
SP['pirate_s'] = ship('pirate_s', 'Pirate Raider (S)', 'S', D.pirate_s, P.PIRATE, 1024, 'pirate kit S: fast raider')
SP['pirate_m'] = ship('pirate_m', 'Pirate Gunboat (M)', 'M', D.pirate_m, P.PIRATE, 1024, 'pirate kit M: gunboat with side pods')
SP['pirate_l'] = ship('pirate_l', 'Pirate Cruiser (L)', 'L', D.pirate_l, P.PIRATE, 1024, 'pirate kit L: raider cruiser with hangar and ram')
SP['pirate_xl'] = ship('pirate_xl', 'Pirate Mothership (XL)', 'XL', D.pirate_xl, P.PIRATE, 1024, 'pirate kit XL: scavenged container mothership')
for f, pal in (('concord', P.CONCORD), ('freeholder', P.FREEHOLDER), ('syndicate', P.SYNDICATE)):
    SP[f'{f}_patrol'] = ship(f'{f}_patrol', f'{f.title()} Patrol', 'S', (lambda s: lambda h: D.patrol(h, D.STY[s]))(f), pal, 1024, f'{f} patrol craft')
    SP[f'{f}_escort'] = ship(f'{f}_escort', f'{f.title()} Escort', 'M', (lambda s: lambda h: D.escort(h, D.STY[s]))(f), pal, 1024, f'{f} escort corvette')
SP['civilian_miner'] = ship('civilian_miner', 'Civilian Miner', 'S', D.civilian_miner, P.FREEHOLDER, 1024, 'small independent miner')
SP['civilian_trader'] = ship('civilian_trader', 'Civilian Trader', 'M', D.civilian_trader, P.NEUTRAL, 1024, 'merchant trader with cargo block')
SP['civilian_fabricator'] = ship('civilian_fabricator', 'Civilian Fabricator', 'M', D.civilian_fabricator, P.NEUTRAL, 1024, 'mobile fabricator with gantry arms')
SP['logistics_hauler'] = ship('logistics_hauler', 'Logistics Hauler', 'M', D.logistics_hauler, P.NEUTRAL, 1024, 'automated logistics container hauler')
ST = (30000, 70000)
SP['station_transit'] = struct('station_transit', 'Transit Station', D.transit, P.NEUTRAL, ST, 500, 'transit hub: spine, ring, 8 docking arms')
SP['station_bastion'] = struct('station_bastion', 'Bastion Station', D.bastion_station, P.CONCORD, ST, 420, 'armoured military station')
SP['station_refinery'] = struct('station_refinery', 'Refinery Station', D.refinery, P.FREEHOLDER, ST, 600, 'refinery: tanks, furnace, stacks')
SP['station_research'] = struct('station_research', 'Research Station', D.research, P.CONCORD, ST, 380, 'research lab sphere, dishes, ring')
SP['station_habitat'] = struct('station_habitat', 'Habitat Station', D.habitat, P.NEUTRAL, ST, 450, 'rotating habitat ring')
SP['station_shipyard'] = struct('station_shipyard', 'Shipyard Station', D.shipyard, P.NEUTRAL, ST, 700, 'gantry shipyard with hull in cradle')
SP['outpost'] = struct('outpost', 'Outpost', D.outpost, P.FREEHOLDER, (15000, 25000), 90, 'small frontier outpost', cat='structures', kind='outpost', note='tri budget not in brief; chosen by art partner')
SP['mining_platform'] = struct('mining_platform', 'Mining Platform', D.mining_platform, P.FREEHOLDER, (20000, 32000), 220, 'drilling platform with silos', cat='structures', kind='mining_platform', note='tri budget not in brief; chosen by art partner')
SP['jump_gate'] = struct('jump_gate', 'Jump Gate', D.jump_gate, P.NEUTRAL, (25000, 40000), 300, 'twin-ring jump gate, fly-through', cat='structures', kind='jump_gate', note='tri budget not in brief; chosen by art partner; ring collision is 8 sector hulls per ring')
PR = (400, 1900)
SP['cargo_pod_s'] = struct('cargo_pod_s', 'Cargo Pod (S)', D.cargo_pod_s, P.NEUTRAL, PR, 4.4, 'standard small pod', cat='props', kind='cargo_pod', tex=1024, nlod=1, scale='x')
SP['cargo_pod_l'] = struct('cargo_pod_l', 'Cargo Pod (L)', D.cargo_pod_l, P.NEUTRAL, PR, 7.0, 'large pod', cat='props', kind='cargo_pod', tex=1024, nlod=1, scale='x')
SP['cargo_pod_sealed'] = struct('cargo_pod_sealed', 'Cargo Pod (sealed)', D.cargo_pod_sealed, P.NEUTRAL, PR, 6.0, 'hazard-sealed pod', cat='props', kind='cargo_pod', tex=1024, nlod=1, scale='x')
SP['claim_beacon'] = struct('claim_beacon', 'Claim Beacon', D.claim_beacon, P.NEUTRAL, PR, 8.0, 'deployable claim marker', cat='props', kind='claim_beacon', tex=1024, nlod=1)
DB = (300, 1900)
for i, (fn, pal, v) in dict(debris_plate=(D.debris_plate, P.CONCORD, 4.0), debris_strut=(D.debris_strut, P.NEUTRAL, 7.0), debris_tank=(D.debris_tank, P.FREEHOLDER, 3.6),
                            debris_chunk=(D.debris_chunk, P.PIRATE, 4.4), debris_panel=(D.debris_panel, P.SYNDICATE, 5.2)).items():
    SP[i] = struct(i, i.replace('_', ' ').title(), fn, pal, DB, v, 'small debris', cat='debris', kind='debris', tex=512, nlod=1)
AN = (6000, 16000)
SP['anomaly_derelict_wreck'] = struct('anomaly_derelict_wreck', 'Derelict Wreck', D.derelict_wreck, P.NEUTRAL, (8000, 20000), 160, 'anomaly: broken hull drifting', cat='anomalies', kind='anomaly', tex=2048, nlod=3)
SP['anomaly_gravity_well'] = struct('anomaly_gravity_well', 'Gravity Well', D.gravity_well, P.NEUTRAL, AN, 600, 'anomaly: core with accretion rings', cat='anomalies', kind='anomaly', tex=1024, nlod=3)
SP['anomaly_ion_storm'] = struct('anomaly_ion_storm', 'Ion Storm', D.ion_storm, P.CONCORD, AN, 500, 'anomaly: core with arcing bolts', cat='anomalies', kind='anomaly', tex=1024, nlod=3)
SP['anomaly_signal_source'] = struct('anomaly_signal_source', 'Signal Source', D.signal_source, P.CONCORD, AN, 80, 'anomaly: emitting pylon', cat='anomalies', kind='anomaly', tex=1024, nlod=3)
SP['anomaly_crystal_bloom'] = struct('anomaly_crystal_bloom', 'Crystal Bloom', D.crystal_bloom, P.EXOTIC, AN, 150, 'anomaly: emissive crystal growth', cat='anomalies', kind='anomaly', tex=1024, nlod=3)
SP['anomaly_spatial_rift'] = struct('anomaly_spatial_rift', 'Spatial Rift', D.spatial_rift, P.EXOTIC, AN, 300, 'anomaly: torn space with shards', cat='anomalies', kind='anomaly', tex=1024, nlod=3)

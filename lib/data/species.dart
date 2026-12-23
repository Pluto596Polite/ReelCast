// Species guide — South African shore, estuary and freshwater fish.
// Sizes are what anglers typically land vs the realistic upper end (not records).
// Regulations: MLRA Annexure 7 (shore/estuary, east of Cape Agulhas), checked Dec 2026 — always verify before keeping fish.
import 'package:flutter/painting.dart' show Color;

const habitats = <String, String>{'rock': 'Rocky shore', 'surf': 'Sandy beach / surf', 'estuary': 'Estuary / river mouth', 'pier': 'Pier / jetty', 'harbour': 'Harbour / breakwater', 'freshwater': 'Dam / lake / river', 'mixed': 'Mixed coast'};

class FishArt {
  final double depth;
  final Color back, belly, fin, accent;
  final String tail, dorsal, mouth, pattern;
  const FishArt({required this.depth, required this.back, required this.belly, required this.fin, required this.accent, required this.tail, required this.dorsal, required this.mouth, required this.pattern});
}

class Species {
  final String id, name, alt, typical, max, tip, reg, bestTime;
  final Map<String, double> habitats;
  final List<int> months, closed;
  final List<String> bait;
  final String? closedText;
  final double? sstMin;
  final FishArt art;
  const Species({required this.id, required this.name, required this.alt, required this.habitats, required this.typical, required this.max, required this.months, required this.bait, required this.tip, required this.reg, this.closed = const [], this.closedText, required this.bestTime, this.sstMin, required this.art});
}

const species = <Species>[
  Species(
    id: 'kob', name: 'Dusky kob', alt: 'Kabeljou · Argyrosomus japonicus',
    habitats: {'surf': 1.0, 'estuary': 1.0, 'pier': 0.8, 'harbour': 0.7, 'mixed': 0.7},
    typical: '60–100 cm · 2–10 kg', max: '~1.8 m · 70 kg+', months: [9, 10, 11, 12, 1, 2, 3, 4],
    bait: ['Chokka (squid) heads & strips', 'Live mullet / karanteen', 'Sardine (pilchard) fillet', 'Paddle-tail soft plastics at night'],
    tip: 'Night, dirty water after rain and the push of the tide. Use 4/0–8/0 hooks and a strong trace.',
    reg: 'Min 60 cm · bag 1', bestTime: 'night', sstMin: 14,
    art: FishArt(depth: 0.27, back: Color(0xFF7B8F8C), belly: Color(0xFFE9ECE4), fin: Color(0xFF8D7F6A), accent: Color(0xFFB8A17A), tail: 'rhomboid', dorsal: 'split', mouth: 'big', pattern: 'sheen'),
  ),
  Species(
    id: 'elf', name: 'Elf / Shad', alt: 'Pomatomus saltatrix',
    habitats: {'surf': 1.0, 'rock': 0.9, 'pier': 1.0, 'harbour': 0.8, 'mixed': 0.8},
    typical: '30–50 cm · 0.5–1.5 kg', max: '~90 cm · 8 kg', months: [3, 4, 5, 6, 7, 8, 9, 12, 1, 2],
    bait: ['Sardine (pilchard) on a 1/0–2/0 with wire trace', 'Spoons & spinners', 'Shallow plugs at first light'],
    tip: 'Sharp teeth — use a short wire trace. Fast retrieve through the white water at dawn.',
    reg: 'Min 30 cm · bag 4', closed: [10, 11], closedText: 'Closed season 1 Oct – 30 Nov', bestTime: 'dawn', sstMin: 15,
    art: FishArt(depth: 0.25, back: Color(0xFF3F7F8F), belly: Color(0xFFE6EEF0), fin: Color(0xFFC9B45A), accent: Color(0xFF1F2C33), tail: 'forked', dorsal: 'split', mouth: 'big', pattern: 'pecspot'),
  ),
  Species(
    id: 'galjoen', name: 'Galjoen', alt: 'National fish · Dichistius capensis',
    habitats: {'rock': 1.0, 'surf': 0.7, 'mixed': 0.6},
    typical: '30–45 cm · 0.5–2 kg', max: '~65 cm · 6 kg', months: [3, 4, 5, 6, 7, 8, 9],
    bait: ['Red bait', 'Mussel tied with bait elastic', 'Sea lice / bloodworm', 'Prawn'],
    tip: 'Fish the foamy white-water gullies close in. Small strong hooks (1/0), light sinker.',
    reg: 'Min 35 cm · bag 2', closed: [10, 11, 12, 1, 2], closedText: 'Closed season 15 Oct – end Feb', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.46, back: Color(0xFF3A3F3C), belly: Color(0xFF8E8C77), fin: Color(0xFF2D302E), accent: Color(0xFF6B6A58), tail: 'truncate', dorsal: 'long', mouth: 'small', pattern: 'faintbars'),
  ),
  Species(
    id: 'blacktail', name: 'Blacktail', alt: 'Dassie · Diplodus capensis',
    habitats: {'rock': 1.0, 'pier': 1.0, 'harbour': 1.0, 'surf': 0.5, 'mixed': 0.8},
    typical: '20–30 cm · 0.2–0.5 kg', max: '~45 cm · 1.5 kg', months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    bait: ['Prawn on a #2–#4 hook', 'Mussel', 'Small sardine pieces', 'Bread / oats chum'],
    tip: 'Great beginner fish. Light line (6–8 kg), small hook, fish right against the rocks or pier pylons.',
    reg: 'Min 20 cm · bag 5', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.44, back: Color(0xFF8D9AA0), belly: Color(0xFFEEF1F2), fin: Color(0xFF9AA3A6), accent: Color(0xFF111111), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'tailspot'),
  ),
  Species(
    id: 'zebra', name: 'Zebra', alt: 'Wildeperd · Diplodus hottentotus',
    habitats: {'rock': 1.0, 'pier': 0.6, 'harbour': 0.6, 'mixed': 0.6},
    typical: '25–35 cm · 0.3–0.8 kg', max: '~50 cm · 2.5 kg', months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    bait: ['Red bait', 'Mussel', 'Prawn', 'Worm'],
    tip: 'Over shallow reef and in rocky gullies. Strong fighter for its size — keep it away from the rocks.',
    reg: 'Min 30 cm · bag 5', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.45, back: Color(0xFFD7C98F), belly: Color(0xFFF5F1DF), fin: Color(0xFFC8B77C), accent: Color(0xFF141414), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'zebra'),
  ),
  Species(
    id: 'steenbras', name: 'White steenbras', alt: 'Pignose grunter · Lithognathus lithognathus',
    habitats: {'surf': 1.0, 'estuary': 0.9, 'mixed': 0.6},
    typical: '40–60 cm · 1–4 kg', max: '~1.2 m · 25 kg', months: [10, 11, 12, 1, 2, 3, 4],
    bait: ['Sand / mud prawn', 'Bloodworm', 'Pencil bait (razor clam)', 'Cracker shrimp'],
    tip: 'Shallow sandy surf on the push tide. Light sinker, let the bait roll — they feed by blowing sand.',
    reg: 'Min 60 cm · bag 1', bestTime: 'dawn', sstMin: 15,
    art: FishArt(depth: 0.33, back: Color(0xFFA9B2B0), belly: Color(0xFFF2F3EE), fin: Color(0xFFC0C4BD), accent: Color(0xFF4A5356), tail: 'forked', dorsal: 'long', mouth: 'pointed', pattern: 'faintbars'),
  ),
  Species(
    id: 'grunter', name: 'Spotted grunter', alt: 'Pomadasys commersonnii',
    habitats: {'estuary': 1.0, 'surf': 0.4, 'mixed': 0.4},
    typical: '40–60 cm · 1–3 kg', max: '~90 cm · 9 kg', months: [10, 11, 12, 1, 2, 3, 4],
    bait: ['Mud / sand prawn', 'Worm', 'Small crab', 'Shrimp flies'],
    tip: 'Shallow sand and mud banks on the incoming tide — look for "tailing" fish digging for prawn.',
    reg: 'Min 40 cm · bag 5', bestTime: 'any', sstMin: 16,
    art: FishArt(depth: 0.31, back: Color(0xFF8F9C9F), belly: Color(0xFFEEF1F0), fin: Color(0xFFA7AFAA), accent: Color(0xFF3C4448), tail: 'truncate', dorsal: 'long', mouth: 'pointed', pattern: 'spots'),
  ),
  Species(
    id: 'leervis', name: 'Leervis', alt: 'Garrick · Lichia amia',
    habitats: {'estuary': 1.0, 'surf': 0.8, 'harbour': 0.7, 'mixed': 0.6},
    typical: '60–100 cm · 3–10 kg', max: '~1.5 m · 30 kg', months: [10, 11, 12, 1, 2, 3, 4, 5],
    bait: ['Live mullet / karanteen', 'Surface poppers & stickbaits', 'Spoons'],
    tip: 'Hunts mullet in river mouths. Live-bait on a float or work a popper fast across the channel.',
    reg: 'Min 70 cm · bag 2', bestTime: 'dawn', sstMin: 17,
    art: FishArt(depth: 0.32, back: Color(0xFF4C5A5E), belly: Color(0xFFEEF0EC), fin: Color(0xFF3D4A4E), accent: Color(0xFF2A3538), tail: 'deepfork', dorsal: 'low', mouth: 'pointed', pattern: 'wavyline'),
  ),
  Species(
    id: 'stumpnose', name: 'Cape stumpnose', alt: 'Rhabdosargus holubi',
    habitats: {'estuary': 1.0, 'harbour': 0.6, 'mixed': 0.4},
    typical: '20–30 cm · 0.2–0.5 kg', max: '~40 cm · 1 kg', months: [9, 10, 11, 12, 1, 2, 3, 4],
    bait: ['Prawn', 'Worm', 'Bread', 'Small mussel'],
    tip: 'Weed beds and channels in estuaries. Light tackle and small hooks — great fun for beginners.',
    reg: 'Bag 5', bestTime: 'any', sstMin: 15,
    art: FishArt(depth: 0.42, back: Color(0xFFAEB7B2), belly: Color(0xFFF4F0D4), fin: Color(0xFFE8C24A), accent: Color(0xFFC8A33A), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'yellowbelly'),
  ),
  Species(
    id: 'strepie', name: 'Strepie', alt: 'Karanteen · Sarpa salpa',
    habitats: {'rock': 1.0, 'pier': 1.0, 'harbour': 1.0, 'surf': 0.6, 'mixed': 0.9},
    typical: '15–25 cm · 0.1–0.3 kg', max: '~40 cm · 1 kg', months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    bait: ['Bread flake', 'Green weed', 'Tiny prawn bits', 'Small #6–#8 hooks'],
    tip: 'Shoals around piers and harbour walls. Catch a few and use them as live bait for kob and leervis.',
    reg: 'Min 15 cm · bag 10', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.34, back: Color(0xFF8F9B95), belly: Color(0xFFEEF0E6), fin: Color(0xFFB8B49A), accent: Color(0xFFE2B93B), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'goldstripes'),
  ),
  Species(
    id: 'bronze', name: 'Bronze bream', alt: 'Pachymetopon grande',
    habitats: {'rock': 1.0, 'mixed': 0.5},
    typical: '30–45 cm · 0.8–2 kg', max: '~65 cm · 4 kg', months: [4, 5, 6, 7, 8, 9],
    bait: ['Red bait', 'Green weed', 'Prawn', 'Mussel'],
    tip: 'Turbulent white water over rocky reef, especially in winter. Use a strong short trace.',
    reg: 'Min 30 cm · bag 2', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.44, back: Color(0xFF5B4630), belly: Color(0xFFA98A5D), fin: Color(0xFF4A3A29), accent: Color(0xFFC59B5C), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'sheen'),
  ),
  Species(
    id: 'pinky', name: 'Pinky', alt: 'Piggy · Pomadasys olivaceus',
    habitats: {'pier': 1.0, 'harbour': 1.0, 'surf': 0.8, 'mixed': 0.8},
    typical: '12–20 cm · 0.1 kg', max: '~30 cm', months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    bait: ['Chokka strips', 'Prawn', 'Sardine pieces', 'Small #4–#6 hooks'],
    tip: 'Easy catches off piers. Prime live or fresh bait for bigger predators.',
    reg: 'Min 7.5 cm · bag 10', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.33, back: Color(0xFFA3A49A), belly: Color(0xFFF1ECE4), fin: Color(0xFFD1B8AE), accent: Color(0xFF8B7F6F), tail: 'forked', dorsal: 'long', mouth: 'small', pattern: 'pecspot'),
  ),
  Species(
    id: 'harder', name: 'Harder', alt: 'Mullet · Chelon richardsonii',
    habitats: {'estuary': 1.0, 'harbour': 0.9, 'pier': 0.6, 'mixed': 0.5},
    typical: '25–35 cm · 0.3 kg', max: '~45 cm', months: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    bait: ['Bread dough / flour paste', 'Tiny #10 hooks under a float', 'Bread chum'],
    tip: 'Shy biters — float fishing with dough in calm harbour water. Classic live bait.',
    reg: 'Bag 50', bestTime: 'any', sstMin: 12,
    art: FishArt(depth: 0.22, back: Color(0xFF5F6F73), belly: Color(0xFFEEF0F0), fin: Color(0xFF8B979A), accent: Color(0xFF40494C), tail: 'forked', dorsal: 'split', mouth: 'small', pattern: 'greystripes'),
  ),
  Species(
    id: 'bass', name: 'Largemouth bass', alt: 'Micropterus salmoides',
    habitats: {'freshwater': 0.4},
    typical: '25–40 cm · 0.5–1.5 kg', max: '~60 cm · 4.5 kg', months: [9, 10, 11, 12, 1, 2, 3, 4],
    bait: ['Soft-plastic worms (Texas rig)', 'Spinnerbaits', 'Crankbaits', 'Topwater poppers at dusk'],
    tip: 'Fish structure — weed edges, fallen trees, rocky points. Early morning and evening.',
    reg: 'Provincial freshwater licence', bestTime: 'dawn',
    art: FishArt(depth: 0.31, back: Color(0xFF4D6B3A), belly: Color(0xFFE9E7C9), fin: Color(0xFF6F7F4C), accent: Color(0xFF24331C), tail: 'truncate', dorsal: 'split', mouth: 'big', pattern: 'bassband'),
  ),
  Species(
    id: 'carp', name: 'Common carp', alt: 'Cyprinus carpio',
    habitats: {'freshwater': 1.0},
    typical: '45–70 cm · 2–8 kg', max: '~1 m · 25 kg+', months: [9, 10, 11, 12, 1, 2, 3, 4],
    bait: ['Sweetcorn / mealies', 'Mielie-meal dough', 'Boilies on a hair rig', 'Bread'],
    tip: 'Groundbait a spot and wait. Warm afternoons; loosen your drag — they run hard.',
    reg: 'Provincial freshwater licence', bestTime: 'any',
    art: FishArt(depth: 0.34, back: Color(0xFF7A5D2C), belly: Color(0xFFE7CF8D), fin: Color(0xFF8A5A33), accent: Color(0xFFB8873C), tail: 'forked', dorsal: 'long', mouth: 'barbel', pattern: 'scales'),
  ),
  Species(
    id: 'kurper', name: 'Mozambique tilapia', alt: 'Kurper · Oreochromis mossambicus',
    habitats: {'freshwater': 1.0, 'estuary': 0.3},
    typical: '20–30 cm · 0.3 kg', max: '~40 cm · 1.5 kg', months: [10, 11, 12, 1, 2, 3],
    bait: ['Earthworms', 'Bread', 'Small spinners'],
    tip: 'Warm, shallow water near reeds. Small hooks and a light float.',
    reg: 'Provincial freshwater licence', bestTime: 'any',
    art: FishArt(depth: 0.42, back: Color(0xFF55625A), belly: Color(0xFFD6D3B8), fin: Color(0xFF5F4646), accent: Color(0xFF2F3A33), tail: 'truncate', dorsal: 'long', mouth: 'small', pattern: 'faintbars'),
  ),
  Species(
    id: 'barbel', name: 'Sharptooth catfish', alt: 'Barbel · Clarias gariepinus',
    habitats: {'freshwater': 1.0},
    typical: '50–80 cm · 2–6 kg', max: '~1.4 m · 30 kg+', months: [10, 11, 12, 1, 2, 3, 4],
    bait: ['Chicken liver', 'Earthworms', 'Ox heart', 'Fish pieces'],
    tip: 'Night fishing in muddy water. Strong line; watch the spines when unhooking.',
    reg: 'Provincial freshwater licence', bestTime: 'night',
    art: FishArt(depth: 0.17, back: Color(0xFF4A4C45), belly: Color(0xFFC9C4B2), fin: Color(0xFF45463F), accent: Color(0xFF2A2B26), tail: 'rounded', dorsal: 'eel', mouth: 'barbel', pattern: 'mottle'),
  ),
];

class SpeciesMatch {
  final Species sp;
  final double p;
  final bool inSeason, closed;
  SpeciesMatch(this.sp, this.p, this.inSeason, this.closed);
  String get likelihood => p >= .75 ? 'Common' : p >= .45 ? 'Possible' : 'Occasional';
}

/// Species for a spot with a likelihood 0–1, best first.
List<SpeciesMatch> speciesFor(String habitat, {int? month, double? sst, String? country = 'za'}) {
  if (country != null && country != 'za') return [];
  final m = month ?? DateTime.now().month;
  final key = habitat == 'mixed' ? 'mixed' : habitat;
  final out = <SpeciesMatch>[];
  for (final sp in species) {
    final base = sp.habitats[key] ?? 0;
    if (base == 0) continue;
    final inSeason = sp.months.contains(m);
    var p = base * (inSeason ? 1 : .55);
    if (sst != null && sp.sstMin != null && sst < sp.sstMin!) p *= .7;
    out.add(SpeciesMatch(sp, p, inSeason, sp.closed.contains(m)));
  }
  out.sort((a, b) => b.p.compareTo(a.p));
  return out;
}

/// The most useful baits for a spot, from its likely (open-season) species.
List<String> bestBaits(List<SpeciesMatch> list) {
  final score = <String, double>{};
  for (final m in list.where((m) => !m.closed).take(6)) {
    for (var i = 0; i < m.sp.bait.length; i++) {
      final k = m.sp.bait[i].split(RegExp(r'\s(?:on|with|under|at|tied)\s|[(,]')).first.trim();
      score[k] = (score[k] ?? 0) + m.p * (1 - i * .15);
    }
  }
  final e = score.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return e.take(5).map((e) => e.key).toList();
}

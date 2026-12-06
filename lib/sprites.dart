// The Rotapet cast and UI icons — all original designs (never Bandai's).
//
// Character sprites are 16x16. Palette keys:
//   o outline · a body · b shade · c accent · k eyes · w eye shine · s sparkle
// Run `python3 tools/check_sprites.py` after editing: every row must be 16 chars.

import 'dart:ui';

import 'pixel.dart';

class CharacterArt {
  const CharacterArt(this.name, this.rows, this.a, this.b, this.c);

  final String name;
  final List<String> rows;
  final Color a, b, c;

  Map<String, Color> palette({bool eyesClosed = false}) => {
        'o': P.ink,
        'a': a,
        'b': b,
        'c': c,
        'k': eyesClosed ? b : P.ink,
        'w': eyesClosed ? b : P.white,
        's': P.yellow,
      };
}

const _egg = [
  '................',
  '......oooo......',
  '....ooaaaaoo....',
  '...oaaaaaaaao...',
  '...oaaccaaaao...',
  '..oaaccccaaaao..',
  '..oaaaccaaacao..',
  '..oaaaaaaaccao..',
  '..oaacaaaaaaao..',
  '..oaccccaaaaao..',
  '..obaccaaaaabo..',
  '...obbaaaaabo...',
  '....oobbbboo....',
  '......oooo......',
  '................',
  '................',
];

const _pixi = [
  '................',
  '................',
  '................',
  '................',
  '......oooo......',
  '.....oaaaao.....',
  '....oaaaaaao....',
  '....oakaakao....',
  '....oaaaaaao....',
  '....obacaabo....',
  '.....obbbbo.....',
  '......oooo......',
  '................',
  '................',
  '................',
  '................',
];

const _bloop = [
  '.......c........',
  '.......o........',
  '.......o........',
  '.....oooooo.....',
  '....oaaaaaao....',
  '...oaaaaaaaao...',
  '..oaaaaaaaaaao..',
  '..oaakwaakwaao..',
  '..oaakkaakkaao..',
  '..oaaaaccaaaao..',
  '..obaaaaaaaabo..',
  '...obbbbbbbbo...',
  '....oooooooo....',
  '....oo....oo....',
  '................',
  '................',
];

const _nova = [
  '.......oo.......',
  '......oaao......',
  '......oaao......',
  '..ooooaaaaoooo..',
  '..oaaaaaaaaaao..',
  '..oaakwaakwaao..',
  '..oaakkaakkaao..',
  '...oaaaccaaao...',
  '....oaaaaaao....',
  '...oaabbbbaao...',
  '..oaabo..obaao..',
  '..oabo....obao..',
  '..ooo......ooo..',
  '................',
  '................',
  '................',
];

const _smog = [
  '................',
  '................',
  '.....oo..oo.....',
  '....oaaooaao....',
  '..oaaaaaaaaaao..',
  '.oaaaaaaaaaaaao.',
  '.oaakkaaaakkaao.',
  '.oaaaaaaaaaaaao.',
  '.oaaaacccaaaaao.',
  '..oaaaaaaaaaao..',
  '..obbaaaaaabbo..',
  '...obbobbobbo...',
  '....oo.oo.oo....',
  '................',
  '................',
  '................',
];

const _cometa = [
  '................',
  '.........oooo...',
  '........oaaaao..',
  '.......oaaaaaao.',
  'cc....oaaaaaaao.',
  '.ccc.oaakwaakwao',
  '..cccoaakkaakkao',
  'cccccoaaaaaaaaao',
  '..cccoaaaccaaaao',
  '.ccc.oaaaaaaaaao',
  'cc....oabbbbbbo.',
  '.......obbbbbo..',
  '........ooooo...',
  '........o...o...',
  '.......oo...oo..',
  '................',
];

const _orbi = [
  '................',
  '.....oooooo.....',
  '....oaaaaaao....',
  '...oaaaaaaaao...',
  '..oaaaaaaaaaao..',
  '..oaakwaakwaao..',
  'cccaakkaakkaaccc',
  'c.oaaaaccaaaao.c',
  '.ccaaaaaaaaaacc.',
  '..oaaaaaaaaaao..',
  '...obaaaaaabo...',
  '....obbbbbbo....',
  '.....oooooo.....',
  '......o..o......',
  '.....oo..oo.....',
  '................',
];

const _glitch = [
  '................',
  '..oooooooooooo..',
  '..oaaaaaaaaaao..',
  '..oaaaaaaaaaao..',
  '...oaaaaaaaaaao.',
  '..oakkaaaakkao..',
  '..oakwaaaakwao..',
  'c.oaaaaaaaaaao.c',
  '..oaaacccccaao..',
  '.oaaaaaaaaaao...',
  '..obbbbbbbbbbo..',
  '..oooooooooooo..',
  '...oo......oo...',
  '...oo......oo...',
  '..ooo......ooo..',
  '................',
];

const _mochi = [
  '................',
  '................',
  '................',
  '......oooo......',
  '....ooaaaaoo....',
  '...oaaaaaaaao...',
  '..oaaaaaaaaaao..',
  '..oaakaaaakaao..',
  '..oakakaakakao..',
  '.oaaaaaccaaaaao.',
  '.oaaaaaaaaaaaao.',
  '.obaaaaaaaaaabo.',
  '..obbbbbbbbbbo..',
  '...oooooooooo...',
  '................',
  '................',
];

const _slimo = [
  '................',
  '......oooo......',
  '.....oaaaao.....',
  '....oaaaaaao....',
  '...oaaaaaaaao...',
  '...oakwaakwao...',
  '..oaakkaakkaao..',
  '..oaaaaaaaaaao..',
  '.oaaaaccccaaaao.',
  '.oaaaaaaaaaaaao.',
  'oaaaaaaaaaaaaaao',
  'obaaaaaaaaaaaabo',
  '.obbo.obbo.obbo.',
  '..oo...oo...oo..',
  '................',
  '................',
];

const _roca = [
  '................',
  '................',
  '.....oooooo.....',
  '...ooaaaaaaoo...',
  '..oaaaaaaaaaao..',
  '..oakkaaaakkao..',
  '..oaakaaaakaao..',
  '.oaaaaaaaaaaaao.',
  '.oaaaacccccaaao.',
  '.oabaaaaaaabaao.',
  '.obbaaaaaaaabbo.',
  '..obbbbbbbbbbo..',
  '...oooooooooo...',
  '................',
  '................',
  '................',
];

const _nebula = [
  '..s..........s..',
  '......oooo......',
  '....ooaccaoo....',
  '...oaaccaaaao...',
  '..oaaaaaaccaao..',
  '.oaakwaaaakwaao.',
  '.oaakkaaaakkaao.',
  '.oaccaaaaaaacao.',
  's.oaaaaccaaaao.s',
  '..oaaaaaaaaaao..',
  '...obaaaaaabo...',
  '....obbbbbbo....',
  '.....oooooo.....',
  '................',
  '.s............s.',
  '................',
];

/// Keyed by the Kotlin `Species.wire` names.
const Map<String, CharacterArt> kCharacters = {
  'egg': CharacterArt('HUEVO', _egg, P.white, P.silver, P.pink),
  'pixi': CharacterArt('PIXI', _pixi, P.yellow, P.orange, P.pink),
  'bloop': CharacterArt('BLOOP', _bloop, P.lime, P.green, P.pink),
  'nova': CharacterArt('NOVA', _nova, P.cyan, P.sky, P.pink),
  'smog': CharacterArt('SMOG', _smog, P.silver, P.gray, P.purple),
  'cometa': CharacterArt('COMETA', _cometa, P.yellow, P.orange, P.magenta),
  'orbi': CharacterArt('ORBI', _orbi, P.sky, P.blue, P.pink),
  'glitch': CharacterArt('GLITCH', _glitch, P.magenta, P.purple, P.cyan),
  'mochi': CharacterArt('MOCHI', _mochi, P.pink, P.magenta, P.red),
  'slimo': CharacterArt('SLIMO', _slimo, P.lime, P.teal, P.teal),
  'roca': CharacterArt('ROCA', _roca, P.silver, P.gray, P.ink),
  'nebula': CharacterArt('NEBULA', _nebula, P.purple, P.navy, P.pink),
};

// ── 9x9 menu icons ('x' = ink colour chosen at draw time) ───────────────────

const _iconFood = [
  '....x....',
  '...x.....',
  '.xxx.xxx.',
  'xxxxxxxxx',
  'xxxxxxxxx',
  'xxxxxxxxx',
  '.xxxxxxx.',
  '..xx.xx..',
  '.........',
];

const _iconLight = [
  '..xxxxx..',
  '.x.....x.',
  'x.......x',
  'x.......x',
  '.x.....x.',
  '..x...x..',
  '..xxxxx..',
  '..xxxxx..',
  '...xxx...',
];

const _iconGame = [
  '..xxxxx..',
  '.xx...xx.',
  'x..x.x..x',
  'x...x...x',
  'x..x.x..x',
  'x.x...x.x',
  '.xx...xx.',
  '..xxxxx..',
  '.........',
];

const _iconMedicine = [
  '...xxx...',
  '...xxx...',
  '...xxx...',
  'xxxxxxxxx',
  'xxxxxxxxx',
  'xxxxxxxxx',
  '...xxx...',
  '...xxx...',
  '...xxx...',
];

const _iconBath = [
  '....x....',
  '....x....',
  '...xxx...',
  '..xxxxx..',
  '.xxxxxxx.',
  '.xxxxxxx.',
  '.xxxxxxx.',
  '..xxxxx..',
  '...xxx...',
];

const _iconStatus = [
  '........x',
  '......x.x',
  '......x.x',
  '....x.x.x',
  '....x.x.x',
  '..x.x.x.x',
  '..x.x.x.x',
  'x.x.x.x.x',
  'xxxxxxxxx',
];

const _iconDiscipline = [
  '..xxxxx..',
  '..xxxxx..',
  '..xxxxx..',
  '...xxx...',
  '...xxx...',
  '...xxx...',
  '.........',
  '...xxx...',
  '...xxx...',
];

const _iconAttention = [
  '....x....',
  '...xxx...',
  '..xxxxx..',
  '..xxxxx..',
  '..xxxxx..',
  '.xxxxxxx.',
  'xxxxxxxxx',
  '.........',
  '...xxx...',
];

/// Menu order, like the original: 4 icons on top, 3 + attention at the bottom.
const kIcons = [
  _iconFood, _iconLight, _iconGame, _iconMedicine,
  _iconBath, _iconStatus, _iconDiscipline, _iconAttention,
];
const kIconLabels = [
  'COMIDA', 'LUZ', 'JUEGO', 'MEDICINA',
  'BANO', 'ESTADO', 'DISCIPLINA', 'ATENCION',
];
const kIconColors = [
  P.orange, P.yellow, P.lime, P.red,
  P.cyan, P.sky, P.pink, P.yellow,
];

// ── small props ────────────────────────────────────────────────────────────

/// o = ink outline (keeps it visible on the brown home floor), x = body, h = highlight.
const kPoop = [
  '....o....',
  '...oxo...',
  '..oxhxo..',
  '..oxxxo..',
  '.oxhxxxo.',
  'oxxxxhxxo',
  'ooooooooo',
];

const kSkull = [
  '.xxxxx.',
  'xxxxxxx',
  'x..x..x',
  'xxxxxxx',
  '.xx.xx.',
  '.x.x.x.',
  '.......',
];

const kHeart = [
  'xx.xx',
  'xxxxx',
  '.xxx.',
  '..x..',
];

// ── run art (all original) ──────────────────────────────────────────────────
//
// Shared palette for every run sprite below (enemies 12x12, items 10x10, star 9x9).

const Map<String, Color> kRunPal = {
  'k': P.ink, 'w': P.white, 'r': P.red, 'o': P.orange, 'y': P.yellow,
  'l': P.lime, 'g': P.green, 't': P.teal, 'b': P.blue, 's': P.sky, 'c': P.cyan,
  'v': P.silver, 'z': P.slate, 'p': P.pink, 'm': P.magenta, 'u': P.purple,
  'h': P.brown, 'd': P.darkBrown,
};

/// Gotita, a water drop that patrols platforms (walk / squish).
const _gotita0 = [
  '.....kk.....',
  '....kcsk....',
  '...kcsssk...',
  '...kcsssk...',
  '..kcsssssk..',
  '.kcsssssssk.',
  '.kcskssksbk.',
  '.kcskssksbk.',
  '.kssssssbbk.',
  '.kssskksbbk.',
  '..kbbbbbbk..',
  '...kkkkkk...',
];
const _gotita1 = [
  '............',
  '.....kk.....',
  '....kcsk....',
  '...kcsssk...',
  '..kcsssssk..',
  '.kcsssssssk.',
  'kcsksssskssk',
  'kcsksssskbbk',
  'ksssskksssbk',
  'kssssssssbbk',
  '.kbbbbbbbbk.',
  '..kkkkkkkk..',
];

/// Saltin, a springy bean that hops toward the pet (crouch / airborne).
const _saltin0 = [
  '............',
  '............',
  '....kkkk....',
  '..kkyyyykk..',
  '.kyyoooooyk.',
  '.kowkowkook.',
  '.kookookook.',
  '.kopookoopk.',
  '..kooooook..',
  '...kkkkkk...',
  '..krk..krk..',
  '.krrk..krrk.',
];
const _saltin1 = [
  '....kkkk....',
  '..kkyyyykk..',
  '.kyyoooooyk.',
  '.kowkowkook.',
  '.kookookook.',
  '.kopookoopk.',
  '..kooooook..',
  '...kkkkkk...',
  '...kr..rk...',
  '...kr..rk...',
  '..krk..krk..',
  '..kk....kk..',
];

/// Zumbi, a buzzing striped flyer (wings up / wings out). Faces left.
const _zumbi0 = [
  '.kkk....kkk.',
  'kwwck..kcwwk',
  'kwcck..kccwk',
  '.kcckkkkcck.',
  '..kkmmmmkk..',
  '.kmmmmmmmmk.',
  'kmwkmmmwkmmk',
  'kmkkmmmkkmmk',
  'kyyyyyyyyyyk',
  '.kmmmmmmmmk.',
  '..kyyyyyyk..',
  '...kkkkkk...',
];
const _zumbi1 = [
  '............',
  '............',
  'kkk......kkk',
  'kwcckkkkccwk',
  '..kkmmmmkk..',
  '.kmmmmmmmmk.',
  'kmwkmmmwkmmk',
  'kmkkmmmkkmmk',
  'kyyyyyyyyyyk',
  '.kmmmmmmmmk.',
  '..kyyyyyyk..',
  '...kkkkkk...',
];

/// Two animation frames per enemy, in [EnemyKind] order (gotita, saltin, zumbi).
const kEnemyArt = [
  [_gotita0, _gotita1],
  [_saltin0, _saltin1],
  [_zumbi0, _zumbi1],
];

/// Run pickups: a rice ball (meal, +1 hunger) and a cupcake (snack, +1 happy).
const kMealIcon = [
  '....kk....',
  '...kwwk...',
  '..kwwwwk..',
  '..kwwwvk..',
  '.kwwwwwvk.',
  '.kwwwwwvk.',
  'kwwwwwwwvk',
  'kwwzzzzwvk',
  'kwwzzzzvvk',
  '.kkkkkkkk.',
];
const kSnackIcon = [
  '....kk....',
  '...krrk...',
  '..kpkkpk..',
  '.kppppwpk.',
  'kpppppppwk',
  'kkkkkkkkkk',
  '.koyoyoyk.',
  '.koyoyoyk.',
  '..koyoyk..',
  '..kkkkkk..',
];

const _gorro = [
  '....kk....',
  '...kwwk...',
  '...kkkk...',
  '..krrrrk..',
  '.krrrrrrk.',
  '.krwrrrrk.',
  'krrrrrrrrk',
  'kwwwwwwwwk',
  'kvvvvvvvvk',
  'kkkkkkkkkk',
];
const _gafas = [
  '..........',
  '..........',
  'kkkk..kkkk',
  'kswkkkkswk',
  'kssk..kssk',
  'kssk..kssk',
  'kkkk..kkkk',
  '..........',
  '..........',
  '..........',
];
const _bufanda = [
  '..........',
  'kkkkkkkkkk',
  'kggllggllk',
  'kkkkkggllk',
  '....kllggk',
  '....kggllk',
  '....kllggk',
  '....kkkkkk',
  '....k.k.k.',
  '..........',
];
const _lazo = [
  '..........',
  '..........',
  'kk......kk',
  'kpkk..kkpk',
  'kpppkkpppk',
  'kpppmmpppk',
  'kpppkkpppk',
  'kpkk..kkpk',
  'kk......kk',
  '..........',
];
const _corona = [
  '..........',
  '..........',
  'k...kk...k',
  'kk.kyyk.kk',
  'kykkyykkyk',
  'kyyyyyyyyk',
  'kyrybbyryk',
  'kyyyyyyyyk',
  'kkkkkkkkkk',
  '..........',
];
const _capa = [
  '..........',
  '...kkkk...',
  '..kryyrk..',
  '..krrrrk..',
  '.krrrrrrk.',
  '.krrrrrrk.',
  'krrrrrrrrk',
  'krurrrrurk',
  'krrrrrrrrk',
  'kkkkkkkkkk',
];
const _pajarita = [
  '..........',
  '..........',
  '..........',
  'kk......kk',
  'kbkk..kkbk',
  'kbbbkkbbbk',
  'kbbksskbbk',
  'kbbbkkbbbk',
  'kbkk..kkbk',
  'kk......kk',
];
const _diadema = [
  '....kk....',
  '...kyyk...',
  '.kkmkkmkk.',
  'kmmk..kmmk',
  'kmk....kmk',
  'kmk....kmk',
  'kmk....kmk',
  'kk......kk',
  '..........',
  '..........',
];
const _botas = [
  '..........',
  'kkk..kkk..',
  'khk..khk..',
  'khk..khk..',
  'khk..khk..',
  'khhk.khhk.',
  'khhhkkhhhk',
  'kdddkkdddk',
  'kkkkkkkkkk',
  '..........',
];
const _casco = [
  '..........',
  '...kkkk...',
  '..kvvvvk..',
  '.kvwvvvvk.',
  '.kvvrrvvk.',
  'kvvvrrvvvk',
  'kvkkkkkkvk',
  'kvkcccckvk',
  'kkkkkkkkkk',
  '..........',
];
const _flor = [
  '...kkkk...',
  '.kkppppkk.',
  'kppkyykppk',
  'kppyyyyppk',
  'kppkyykppk',
  '.kkppppkk.',
  '...kkkk...',
  '....kgk...',
  '.kggkgk...',
  '....kgk...',
];
const _antenas = [
  '.kk....kk.',
  'kyyk..kyyk',
  '.kk....kk.',
  '..k....k..',
  '...k..k...',
  '..k....k..',
  '.kkkkkkkk.',
  'kllllllllk',
  'kk......kk',
  '..........',
];

/// Clothing icons by id (same ids as `kClothesIds` / Kotlin `Clothes.ALL`).
const Map<String, List<String>> kClothesIcons = {
  'gorro': _gorro, 'gafas': _gafas, 'bufanda': _bufanda, 'lazo': _lazo,
  'corona': _corona, 'capa': _capa, 'pajarita': _pajarita, 'diadema': _diadema,
  'botas': _botas, 'casco': _casco, 'flor': _flor, 'antenas': _antenas,
};

/// Spanish label for each clothing item (3x5 font, no accents).
const Map<String, String> kClothesNames = {
  'gorro': 'GORRO', 'gafas': 'GAFAS', 'bufanda': 'BUFANDA', 'lazo': 'LAZO',
  'corona': 'CORONA', 'capa': 'CAPA', 'pajarita': 'PAJARITA', 'diadema': 'DIADEMA',
  'botas': 'BOTAS', 'casco': 'CASCO', 'flor': 'FLOR', 'antenas': 'ANTENAS',
};

/// The star on top of the rainbow goal gate.
const kStar = [
  '....k....',
  '...kyk...',
  'kkkyyykkk',
  '.kyyyyyk.',
  '..kywyk..',
  '..kyyyk..',
  '.kyykyyk.',
  '.kyk.kyk.',
  '.kk...kk.',
];

// Pixel-art toolkit: palette, 3x5 font and drawing primitives on a 240x240 grid.
//
// The RG Rotate screen is 720x720, so one art pixel = exactly 3x3 screen pixels (720 / 240).

import 'dart:math' as math;
import 'dart:ui';

const int kGrid = 240;

/// Palette: Sweetie 16 by GrafxKid + a few extras for scenes.
class P {
  static const ink = Color(0xFF1A1C2C);
  static const purple = Color(0xFF5D275D);
  static const red = Color(0xFFB13E53);
  static const orange = Color(0xFFEF7D57);
  static const yellow = Color(0xFFFFCD75);
  static const lime = Color(0xFFA7F070);
  static const green = Color(0xFF38B764);
  static const teal = Color(0xFF257179);
  static const navy = Color(0xFF29366F);
  static const blue = Color(0xFF3B5DC9);
  static const sky = Color(0xFF41A6F6);
  static const cyan = Color(0xFF73EFF7);
  static const white = Color(0xFFF4F4F4);
  static const silver = Color(0xFF94B0C2);
  static const gray = Color(0xFF566C86);
  static const slate = Color(0xFF333C57);
  // extras
  static const pink = Color(0xFFFF77A8);
  static const magenta = Color(0xFFC13FB8);
  static const brown = Color(0xFF8F563B);
  static const darkBrown = Color(0xFF5A3A2A);
  static const wood = Color(0xFFB57A4E);
  static const paleCyan = Color(0xFFB8F4F8);
  static const paleYellow = Color(0xFFFFE9A8);
  static const moon = Color(0xFFEDEAD5);
  // sunrise / sunset sky bands (top, middle, horizon) and scene tints
  static const dawn1 = Color(0xFFE58FB0);
  static const dawn2 = Color(0xFFFFA97A);
  static const dawn3 = Color(0xFFFFD29A);
  static const dusk1 = Color(0xFF5D3A7A);
  static const dusk2 = Color(0xFFB5517A);
  static const dusk3 = Color(0xFFEF7D57);
  static const dawnTint = Color(0x26FFB070);
  static const duskTint = Color(0x30FF7A40);
  static const wall = Color(0xFFF6E3C8);
  static const wallStripe = Color(0xFFF0D3AE);
  static const brick = Color(0xFF9C4A3A);
  static const mortar = Color(0xFF6E3328);
  static const sand = Color(0xFFE8C98F);
  static const shadow = Color(0x44000000);
  static const panelFill = Color(0xEE1A1C2C); // run result panel
  static const dim = Color(0xDD0A0A1A); // dark overlay behind menus
  static const tickerBand = Color(0xCC000000); // now-playing strip
  static const shade60 = Color(0x99000000); // translucent black, 60 %
  static const shade67 = Color(0xAA000000); // translucent black, 67 %
}

const kRainbow = [
  P.red, P.orange, P.yellow, P.lime, P.green,
  P.cyan, P.sky, P.blue, P.magenta, P.pink,
];

/// 3x5 uppercase pixel font (no accents: write DIAS, not DÍAS).
const Map<String, List<String>> kFont = {
  '0': ['111', '101', '101', '101', '111'],
  '1': ['010', '110', '010', '010', '111'],
  '2': ['111', '001', '111', '100', '111'],
  '3': ['111', '001', '111', '001', '111'],
  '4': ['101', '101', '111', '001', '001'],
  '5': ['111', '100', '111', '001', '111'],
  '6': ['111', '100', '111', '101', '111'],
  '7': ['111', '001', '010', '010', '010'],
  '8': ['111', '101', '111', '101', '111'],
  '9': ['111', '101', '111', '001', '111'],
  'A': ['010', '101', '111', '101', '101'],
  'B': ['110', '101', '110', '101', '110'],
  'C': ['011', '100', '100', '100', '011'],
  'D': ['110', '101', '101', '101', '110'],
  'E': ['111', '100', '110', '100', '111'],
  'F': ['111', '100', '110', '100', '100'],
  'G': ['011', '100', '101', '101', '011'],
  'H': ['101', '101', '111', '101', '101'],
  'I': ['111', '010', '010', '010', '111'],
  'J': ['001', '001', '001', '101', '010'],
  'K': ['101', '101', '110', '101', '101'],
  'L': ['100', '100', '100', '100', '111'],
  'M': ['101', '111', '111', '101', '101'],
  'N': ['110', '101', '101', '101', '101'],
  'O': ['010', '101', '101', '101', '010'],
  'P': ['110', '101', '110', '100', '100'],
  'Q': ['010', '101', '101', '110', '011'],
  'R': ['110', '101', '110', '101', '101'],
  'S': ['011', '100', '010', '001', '110'],
  'T': ['111', '010', '010', '010', '010'],
  'U': ['101', '101', '101', '101', '111'],
  'V': ['101', '101', '101', '101', '010'],
  'W': ['101', '101', '111', '111', '101'],
  'X': ['101', '101', '010', '101', '101'],
  'Y': ['101', '101', '010', '010', '010'],
  'Z': ['111', '001', '010', '100', '111'],
  ':': ['0', '1', '0', '1', '0'],
  '.': ['0', '0', '0', '0', '1'],
  '!': ['1', '1', '1', '0', '1'],
  '?': ['111', '001', '010', '000', '010'],
  '-': ['000', '000', '111', '000', '000'],
  '/': ['001', '001', '010', '100', '100'],
  '%': ['101', '001', '010', '100', '101'],
  '<': ['001', '010', '100', '010', '001'],
  '>': ['100', '010', '001', '010', '100'],
  ' ': ['000', '000', '000', '000', '000'],
  ',': ['0', '0', '0', '1', '1'],
  "'": ['1', '1', '0', '0', '0'],
  '(': ['01', '10', '10', '10', '01'],
  ')': ['10', '01', '01', '01', '10'],
  '&': ['010', '101', '010', '101', '011'],
  '+': ['000', '010', '111', '010', '000'],
  '=': ['000', '111', '000', '111', '000'],
  '#': ['101', '111', '101', '111', '101'],
  '♪': ['011', '010', '010', '110', '110'],
};

const _accents = {
  'Á': 'A', 'À': 'A', 'Â': 'A', 'Ä': 'A', 'Ã': 'A', 'Å': 'A',
  'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
  'Í': 'I', 'Ì': 'I', 'Î': 'I', 'Ï': 'I',
  'Ó': 'O', 'Ò': 'O', 'Ô': 'O', 'Ö': 'O', 'Õ': 'O', 'Ø': 'O',
  'Ú': 'U', 'Ù': 'U', 'Û': 'U', 'Ü': 'U',
  'Ñ': 'N', 'Ç': 'C', 'ß': 'SS', '’': "'", '‘': "'", '"': "'", '“': "'", '”': "'",
  '–': '-', '—': '-', '_': '-', '[': '(', ']': ')', '¡': '!', '¿': '?',
};

/// Makes any text drawable with [kFont]: uppercase, no accents, unknown characters dropped.
String pixelSafe(String s) {
  final out = StringBuffer();
  for (final ch in s.toUpperCase().split('')) {
    final c = _accents[ch] ?? ch;
    if (c.split('').every(kFont.containsKey)) out.write(c);
  }
  return out.toString().replaceAll(RegExp(' +'), ' ').trim();
}

/// Drawing helpers in art-pixel coordinates. Anti-aliasing is off: crisp pixels.
class Px {
  Px(this.c);

  final Canvas c;
  static final Paint _paint = Paint()..isAntiAlias = false;

  void rect(num x, num y, num w, num h, Color color) {
    _paint.color = color;
    c.drawRect(
      Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
      _paint,
    );
  }

  void px(num x, num y, Color color) => rect(x, y, 1, 1, color);

  void circle(int cx, int cy, int r, Color color) {
    for (var dy = -r; dy <= r; dy++) {
      final half = math.sqrt(r * r - dy * dy).round();
      rect(cx - half, cy + dy, half * 2 + 1, 1, color);
    }
  }

  void ellipse(int cx, int cy, int rx, int ry, Color color) {
    for (var dy = -ry; dy <= ry; dy++) {
      final half = (rx * math.sqrt(1 - (dy / ry) * (dy / ry))).round();
      rect(cx - half, cy + dy, half * 2 + 1, 1, color);
    }
  }

  /// Draws a sprite made of strings; each char is looked up in [pal] ('.' = transparent).
  void sprite(List<String> rows, num ox, num oy, Map<String, Color> pal,
      {int scale = 1, bool flipX = false}) {
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final col = pal[row[flipX ? row.length - 1 - x : x]];
        if (col != null) rect(ox + x * scale, oy + y * scale, scale, scale, col);
      }
    }
  }

  int advance(String text, int scale) => text.split('').fold(
      0, (sum, ch) => sum + ((kFont[ch] ?? kFont[' ']!).first.length + 1) * scale);

  /// Draws text; [colors] cycle per character. Returns the horizontal advance.
  int text(String t, num x, num y, List<Color> colors, {int scale = 1, Color? shadow}) {
    void pass(bool isShadow) {
      var cx = x.toDouble();
      final off = isShadow ? math.max(1, scale ~/ 2) : 0;
      for (var i = 0; i < t.length; i++) {
        final glyph = kFont[t[i]] ?? kFont[' ']!;
        final w = glyph.first.length;
        final col = isShadow ? shadow! : colors[i % colors.length];
        for (var gy = 0; gy < glyph.length; gy++) {
          for (var gx = 0; gx < w; gx++) {
            if (glyph[gy][gx] == '1') {
              rect(cx + gx * scale + off, y + gy * scale + off, scale, scale, col);
            }
          }
        }
        cx += (w + 1) * scale;
      }
    }

    if (shadow != null) pass(true);
    pass(false);
    return advance(t, scale);
  }

  void textCentered(String t, num y, List<Color> colors,
      {int scale = 1, Color? shadow, num center = kGrid / 2}) {
    final w = advance(t, scale) - scale;
    text(t, (center - w / 2).round(), y, colors, scale: scale, shadow: shadow);
  }

  /// 1-pixel animated rainbow frame around a rectangle.
  void rainbowBorder(int x, int y, int w, int h, int frame) {
    Color col(int i) => kRainbow[((i + frame) ~/ 4) % kRainbow.length];
    for (var i = 0; i < w; i++) {
      px(x + i, y, col(i));
      px(x + w - 1 - i, y + h - 1, col(i));
    }
    for (var i = 0; i < h; i++) {
      px(x, y + h - 1 - i, col(i));
      px(x + w - 1, y + i, col(i));
    }
  }
}

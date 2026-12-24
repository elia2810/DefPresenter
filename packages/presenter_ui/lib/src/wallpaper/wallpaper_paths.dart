// Forme degli sfondi prese dal mockup, su una tela 1600×764.
enum WallpaperTone { far, middle, near, moon }

typedef WallpaperShape = (WallpaperTone, String);

abstract final class WallpaperPaths {
  static const List<WallpaperShape> hills = [
    (WallpaperTone.moon, 'M1336 180a34 34 0 1 0 68 0a34 34 0 1 0 -68 0Z'),
    (
      WallpaperTone.far,
      'M0 420C220 300 420 330 640 420S1120 500 1600 300V764H0Z',
    ),
    (
      WallpaperTone.middle,
      'M0 520C260 600 480 430 800 500S1320 640 1600 480V764H0Z',
    ),
    (
      WallpaperTone.near,
      'M0 680C300 560 620 700 900 640S1400 580 1600 660V764H0Z',
    ),
  ];
  static const List<WallpaperShape> arches = [
    (
      WallpaperTone.far,
      'M0 764V310a200 200 0 0 1 400 0V764ZM400 764V310a200 200 0 0 1 400 0V764ZM800 764V310a200 200 0 0 1 400 0V764ZM1200 764V310a200 200 0 0 1 400 0V764Z',
    ),
    (
      WallpaperTone.middle,
      'M50 764V310a150 150 0 0 1 300 0V764ZM450 764V310a150 150 0 0 1 300 0V764ZM850 764V310a150 150 0 0 1 300 0V764ZM1250 764V310a150 150 0 0 1 300 0V764Z',
    ),
    (
      WallpaperTone.near,
      'M100 764V310a100 100 0 0 1 200 0V764ZM500 764V310a100 100 0 0 1 200 0V764ZM900 764V310a100 100 0 0 1 200 0V764ZM1300 764V310a100 100 0 0 1 200 0V764Z',
    ),
  ];
  static const List<WallpaperShape> rays = [
    (
      WallpaperTone.far,
      'M800 860L-900 900V560ZM800 860L-900 260V-140ZM800 860L-420 -300H20ZM800 860L330 -300H600ZM800 860L1000 -300H1270ZM800 860L1580 -300H2020ZM800 860L2500 -140V260ZM800 860L2500 560V900Z',
    ),
    (
      WallpaperTone.middle,
      'M370 860a430 430 0 1 0 860 0a430 430 0 1 0 -860 0Z',
    ),
    (WallpaperTone.near, 'M550 860a250 250 0 1 0 500 0a250 250 0 1 0 -500 0Z'),
  ];
  static const List<WallpaperShape> stars = [
    (WallpaperTone.far, 'M0 0H1600V764H0Z'),
    (
      WallpaperTone.near,
      'M0 650C300 560 560 690 860 630S1360 570 1600 650V764H0Z',
    ),
  ];
  static const smallStars = [
    (1295, 281),
    (1539, 387),
    (1434, 49),
    (973, 275),
    (341, 135),
    (781, 500),
    (524, 409),
    (1133, 124),
    (1195, 275),
    (46, 241),
    (855, 306),
    (392, 418),
    (304, 475),
    (23, 25),
    (448, 240),
    (612, 341),
    (64, 389),
    (869, 189),
    (318, 290),
    (637, 23),
    (1240, 366),
    (155, 337),
    (747, 333),
    (847, 38),
    (1144, 448),
    (1204, 29),
    (947, 67),
    (1469, 205),
    (966, 372),
    (1069, 383),
    (1094, 276),
    (584, 114),
  ];
  static const bigStars = [
    (647, 201),
    (180, 172),
    (1010, 185),
    (185, 435),
    (1353, 451),
    (1327, 53),
    (616, 501),
    (759, 84),
    (1434, 320),
    (371, 548),
    (1136, 544),
    (878, 439),
    (483, 525),
    (68, 144),
  ];
}

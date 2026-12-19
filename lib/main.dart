import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() { WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(
    [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Game())); }

class Plat { double x, y, w; Plat(this.x, this.y, this.w); }
class Coin { double x, y; bool got = false, gem; Coin(this.x, this.y, this.gem); }
class Enemy { double x, y, minX, maxX, dir = 1, speed, size; bool dead = false;
  Enemy(this.x, this.y, this.minX, this.maxX, this.speed, this.size); }

class Game extends StatefulWidget { const Game({super.key});
  @override State<Game> createState() => _GameState(); }

class _GameState extends State<Game> with SingleTickerProviderStateMixin {
  late AnimationController tick;
  int unlocked = 1, totalCoins = 0, totalGems = 0;
  Map<int, int> stars = {};
  int? level;
  double px = 60, py = 300, vy = 0, cam = 0, worldW = 2000;
  bool left = false, right = false, ground = false, hurt = false, won = false;
  int lives = 3, coins = 0, gems = 0, coinTotal = 0, invuln = 0;
  List<Plat> plats = []; List<Coin> coinList = []; List<Enemy> enemies = [];
  final names1 = ['Baboso','Pinchudo','Ojon','Cornudo','Saltarin','Babilla','Grunon','Peludo','Colmillos','Sombrio'];
  final names2 = ['del Bosque','de Lava','de Hielo','del Pantano','de Cristal','de Arena','de Noche','de Fuego','de Piedra','Final'];
  String monsterName(int l) => l == 100 ? 'REY MONSTRUO FINAL' :
    '${names1[(l - 1) % 10]} ${names2[((l - 1) ~/ 10) % 10]}';
  Color monsterColor(int l) => HSLColor.fromAHSL(1, ((l * 47) % 360).toDouble(), .75, .45).toColor();

  @override void initState() { super.initState();
    tick = AnimationController(vsync: this, duration: const Duration(days: 1))
      ..addListener(step)..forward(); load(); }
  @override void dispose() { tick.dispose(); super.dispose(); }

  Future<void> load() async { final p = await SharedPreferences.getInstance();
    setState(() { unlocked = p.getInt('unlocked') ?? 1;
      totalCoins = p.getInt('coins') ?? 0; totalGems = p.getInt('gems') ?? 0;
      for (final s in (p.getString('stars') ?? '').split(','))
        if (s.contains(':')) stars[int.parse(s.split(':')[0])] = int.parse(s.split(':')[1]); }); }
  Future<void> save() async { final p = await SharedPreferences.getInstance();
    await p.setInt('unlocked', unlocked); await p.setInt('coins', totalCoins);
    await p.setInt('gems', totalGems);
    await p.setString('stars', stars.entries.map((e) => '${e.key}:${e.value}').join(',')); }

  void start(int l) { final r = Random(l * 999);
    level = l; px = 60; py = 280; vy = 0; cam = 0;
    lives = 3; coins = 0; gems = 0; hurt = false; won = false; invuln = 0;
    worldW = min(6500, 1900 + l * 45).toDouble();
    plats = [Plat(0, 430, 420)]; coinList = []; enemies = [];
    double x = 420;
    while (x < worldW - 350) {
      final gap = 55 + r.nextDouble() * (45 + min(70, l.toDouble()));
      final w = 190 + r.nextDouble() * 260;
      final y = 430 - (r.nextInt(3) * 55);
      x += gap; plats.add(Plat(x, y.toDouble(), w));
      final n = 3 + r.nextInt(4);
      for (int i = 0; i < n; i++)
        coinList.add(Coin(x + 35 + i * (w - 70) / max(1, n - 1), y - 55.0 - (i % 2) * 28, r.nextInt(9) == 0));
      if (r.nextDouble() < .45 + l / 220 && w > 230)
        enemies.add(Enemy(x + w / 2, y.toDouble(), x + 25, x + w - 25,
          45 + l * 1.1 + r.nextDouble() * 35, l % 10 == 0 ? 54.0 : 34.0 + (l % 5) * 3));
      if (r.nextDouble() < .55)
        plats.add(Plat(x + 40 + r.nextDouble() * (w - 160), y - 115.0, 105));
      x += w;
    }
    plats.add(Plat(worldW - 330, 430, 330));
    coinTotal = coinList.where((c) => !c.gem).length; setState(() {}); }

  void step() { if (level == null || won || !mounted) return;
    const dt = 1 / 60; if (invuln > 0) invuln--;
    if (left) px -= 275 * dt;
    if (right) px += 275 * dt;
    px = px.clamp(0, worldW - 40).toDouble();
    final oldBottom = py + 46;
    vy += 1850 * dt; py += vy * dt; ground = false;
    for (final p in plats)
      if (px + 30 > p.x && px + 4 < p.x + p.w && vy >= 0 &&
          oldBottom <= p.y + 14 && py + 46 >= p.y) { py = p.y - 46; vy = 0; ground = true; }
    if (py > 620) damage(true);
    for (final c in coinList)
      if (!c.got && (px + 17 - c.x).abs() < 34 && (py + 23 - c.y).abs() < 42) {
        c.got = true; if (c.gem) gems++; else coins++; }
    for (final e in enemies) { if (e.dead) continue;
      e.x += e.dir * e.speed * dt;
      if (e.x < e.minX || e.x > e.maxX) e.dir *= -1;
      final top = e.y - e.size;
      if ((px + 17 - e.x).abs() < e.size / 2 + 15 && py + 46 > top && py < e.y) {
        if (vy > 120 && py + 46 < top + 24) { e.dead = true; vy = -560; coins += 2; }
        else if (invuln == 0) damage(false); } }
    if (px > worldW - 190) win();
    final size = MediaQuery.of(context).size;
    final viewW = size.width / (size.height / 500);
    cam = (px - viewW * .38).clamp(0, max(0.0, worldW - viewW)).toDouble();
    setState(() {}); }

  void damage(bool fell) { hurt = true; lives--; invuln = 90;
    if (lives <= 0) level = null;
    else if (fell) { px = max(60.0, px - 260); py = 180; vy = 0; }
    else { vy = -430; px = max(0.0, px - 70); } }

  void win() { won = true; final l = level!;
    int s = 1 + (!hurt ? 1 : 0) + (coins >= coinTotal * .65 ? 1 : 0);
    if (s > (stars[l] ?? 0)) stars[l] = s;
    totalCoins += coins; totalGems += gems + (l % 10 == 0 ? 5 : 0);
    if (l == unlocked && unlocked < 100) unlocked++; save(); }

  Widget btn(IconData icon, VoidCallback down, [VoidCallback? up]) => Listener(
    onPointerDown: (_) => down(), onPointerUp: (_) => up?.call(),
    onPointerCancel: (_) => up?.call(),
    child: Container(width: 78, height: 78,
      decoration: BoxDecoration(color: Colors.black45, shape: BoxShape.circle,
        border: Border.all(color: Colors.white70, width: 2)),
      child: Icon(icon, color: Colors.white, size: 42)));

  @override Widget build(BuildContext context) {
    if (level == null) return Scaffold(
      backgroundColor: const Color(0xFF87CEEB),
      appBar: AppBar(title: const Text('Aventura 100 Niveles'),
        backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(8),
          child: Text('Monedas: $totalCoins   Gemas: $totalGems   Estrellas: ${stars.values.fold(0, (a, b) => a + b)}/300',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        Expanded(child: GridView.builder(padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 10, mainAxisSpacing: 10, crossAxisSpacing: 10),
          itemCount: 100,
          itemBuilder: (_, i) { final l = i + 1, open = l <= unlocked;
            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: open ? monsterColor(l) : Colors.grey,
                foregroundColor: Colors.white, padding: EdgeInsets.zero),
              onPressed: open ? () => start(l) : null,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(open ? '$l' : '🔒', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                Text('★' * (stars[l] ?? 0), style: const TextStyle(fontSize: 11, color: Colors.yellow)),
              ])); })),
      ]));
    final l = level!;
    return Scaffold(body: Stack(children: [
      Positioned.fill(child: CustomPaint(painter: Painter(this))),
      SafeArea(child: Padding(padding: const EdgeInsets.all(10),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          ElevatedButton(onPressed: () => setState(() => level = null), child: const Text('Niveles')),
          Text('Nivel $l  ❤️$lives  🪙$coins  💎$gems',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold,
              color: Colors.white, shadows: [Shadow(blurRadius: 5)])),
        ]))),
      Positioned(top: 52, left: 0, right: 0,
        child: Text('Monstruo: ${monsterName(l)}', textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white,
            shadows: [Shadow(blurRadius: 5)]))),
      Positioned(left: 18, bottom: 18, child: Row(children: [
        btn(Icons.arrow_left, () => left = true, () => left = false),
        const SizedBox(width: 16),
        btn(Icons.arrow_right, () => right = true, () => right = false),
      ])),
      Positioned(right: 22, bottom: 18,
        child: btn(Icons.arrow_upward, () { if (ground) vy = -780; })),
      if (won) Container(color: Colors.black54, child: Center(child: Card(
        child: Padding(padding: const EdgeInsets.all(24), child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Text('¡Nivel $l completado!', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text('★' * (stars[l] ?? 1), style: const TextStyle(fontSize: 42, color: Colors.amber)),
            Text('Recompensa: $coins monedas, $gems gemas${l % 10 == 0 ? ' + cofre de 5 gemas' : ''}'),
            const SizedBox(height: 16),
            Row(mainAxisSize: MainAxisSize.min, children: [
              ElevatedButton(onPressed: () => setState(() => level = null), child: const Text('Niveles')),
              const SizedBox(width: 12),
              if (l < 100) ElevatedButton(onPressed: () => start(l + 1), child: const Text('Siguiente')),
            ]),
          ]))))),
    ]));
  }
}

class Painter extends CustomPainter { final _GameState g; Painter(this.g);
  @override void paint(Canvas c, Size s) {
    final l = g.level!;
    c.drawRect(Offset.zero & s, Paint()..color =
      HSLColor.fromAHSL(1, ((200 + l * 3) % 360).toDouble(), .65, .72).toColor());
    c.save(); c.scale(s.height / 500); c.translate(-g.cam, 0);
    final hill = Paint()..color = Colors.green.shade300;
    for (int i = 0; i < 30; i++)
      c.drawCircle(Offset(i * 220.0, 470), 130, hill);
    for (final p in g.plats) {
      c.drawRect(Rect.fromLTWH(p.x, p.y, p.w, 90), Paint()..color = Colors.brown.shade600);
      c.drawRect(Rect.fromLTWH(p.x, p.y, p.w, 18), Paint()..color = Colors.green.shade600);
    }
    for (final coin in g.coinList) if (!coin.got) {
      if (coin.gem) c.drawCircle(Offset(coin.x, coin.y), 11, Paint()..color = Colors.cyanAccent);
      else { c.drawCircle(Offset(coin.x, coin.y), 12, Paint()..color = Colors.amber);
        c.drawCircle(Offset(coin.x, coin.y), 8, Paint()..color = Colors.yellow); }
    }
    for (final e in g.enemies) if (!e.dead) {
      c.drawCircle(Offset(e.x, e.y - e.size / 2), e.size / 2, Paint()..color = g.monsterColor(l));
      for (int i = 0; i < 1 + l % 4; i++) {
        final hx = e.x - e.size / 3 + i * e.size / 3;
        c.drawPath(Path()..moveTo(hx - 6, e.y - e.size + 8)
          ..lineTo(hx, e.y - e.size - 16)..lineTo(hx + 6, e.y - e.size + 8)..close(),
          Paint()..color = Colors.white);
      }
      for (int i = 0; i < 1 + l % 3; i++) {
        final ex = e.x + (i - (l % 3) / 2) * 16;
        c.drawCircle(Offset(ex, e.y - e.size / 2 - 5), 7, Paint()..color = Colors.white);
        c.drawCircle(Offset(ex, e.y - e.size / 2 - 5), 3, Paint()..color = Colors.black);
      }
      c.drawRect(Rect.fromLTWH(e.x - 12, e.y - e.size / 2 + 10, 24, 5), Paint()..color = Colors.black);
    }
    if (l % 10 == 0) c.drawRect(Rect.fromLTWH(g.worldW - 290, 382, 58, 48),
      Paint()..color = Colors.deepOrange);
    c.drawRect(Rect.fromLTWH(g.worldW - 170, 300, 7, 130), Paint()..color = Colors.white);
    c.drawPath(Path()..moveTo(g.worldW - 163, 300)..lineTo(g.worldW - 105, 322)
      ..lineTo(g.worldW - 163, 344)..close(), Paint()..color = Colors.red);
    if (g.invuln % 12 < 8) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(g.px, g.py + 16, 34, 30),
        const Radius.circular(8)), Paint()..color = Colors.blue);
      c.drawCircle(Offset(g.px + 17, g.py + 10), 15, Paint()..color = const Color(0xFFFFCC99));
      c.drawArc(Rect.fromLTWH(g.px, g.py - 8, 34, 24), pi, pi, true, Paint()..color = Colors.red);
      c.drawRect(Rect.fromLTWH(g.px + 14, g.py - 8, 28, 7), Paint()..color = Colors.red);
    }
    c.restore();
  }
  @override bool shouldRepaint(covariant CustomPainter old) => true;
}

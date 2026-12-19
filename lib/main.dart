import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Juego()));

class Juego extends StatefulWidget {
  const Juego({super.key});
  @override
  State<Juego> createState() => _JuegoState();
}

class _JuegoState extends State<Juego> {
  static const double mundo = 2400;
  double x = 60, y = 0, vy = 0;
  bool suelo = true, mirandoDerecha = true, atacando = false;
  int dir = 0, nivel = 1, monedas = 0, vidas = 3, invencible = 0;
  List<double> enemigos = [];
  List<double> monedasX = [];
  Timer? timer;

  bool get esJefe => nivel % 10 == 0;

  @override
  void initState() {
    super.initState();
    cargar();
    timer = Timer.periodic(const Duration(milliseconds: 16), (_) => paso());
  }

  Future<void> cargar() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      nivel = p.getInt('nivel') ?? 1;
      monedas = p.getInt('monedas') ?? 0;
    });
    reiniciar();
  }

  Future<void> guardar() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('nivel', nivel);
    await p.setInt('monedas', monedas);
  }

  void reiniciar() {
    x = 60; y = 0; vy = 0; vidas = 3;
    enemigos = esJefe ? [1900] : List.generate(2 + nivel % 5, (i) => 500.0 + i * 380);
    monedasX = List.generate(8, (i) => 300.0 + i * 250);
  }

  void paso() {
    if (!mounted) return;
    setState(() {
      x = (x + dir * 5).clamp(0, mundo - 90);
      if (dir != 0) mirandoDerecha = dir > 0;
      vy -= 0.9; y += vy;
      if (y <= 0) { y = 0; vy = 0; suelo = true; }
      if (invencible > 0) invencible--;

      for (int i = 0; i < enemigos.length; i++) {
        final vel = esJefe ? 1.1 : 1.4 + nivel * 0.02;
        enemigos[i] += (x > enemigos[i] ? vel : -vel);
        final tam = esJefe ? 240.0 : 80.0;
        if (invencible == 0 && (enemigos[i] - x).abs() < tam * 0.55 && y < tam * 0.7) {
          vidas--; invencible = 90;
          x = max(0, x - (mirandoDerecha ? 120 : -120));
          if (vidas <= 0) reiniciar();
        }
      }
      monedasX.removeWhere((m) {
        if ((m - x).abs() < 55 && y < 110) { monedas++; guardar(); return true; }
        return false;
      });
      if (x > mundo - 160 && enemigos.isEmpty) {
        nivel++; guardar(); reiniciar();
      }
    });
  }

  void saltar() { if (suelo) { vy = 15; suelo = false; } }

  void atacar() {
    setState(() => atacando = true);
    final alcance = mirandoDerecha ? 150.0 : -150.0;
    enemigos.removeWhere((e) => ((e - x) - alcance).abs() < 110 && y < 180);
    Future.delayed(const Duration(milliseconds: 320), () {
      if (mounted) setState(() => atacando = false);
    });
  }

  Widget boton(IconData icono, VoidCallback alTocar, {VoidCallback? alSoltar}) {
    return GestureDetector(
      onTapDown: (_) => alTocar(),
      onTapUp: (_) => alSoltar?.call(),
      onTapCancel: () => alSoltar?.call(),
      child: Container(
        width: 72, height: 72,
        decoration: BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
        child: Icon(icono, color: Colors.white, size: 36),
      ),
    );
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.of(context).size.width;
    final camara = (x - ancho / 2).clamp(0.0, max(0.0, mundo - ancho));
    return Scaffold(
      body: Stack(children: [
        Container(decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1040), Color(0xFF4B2A85), Color(0xFF7B4BA8)]),
        )),
        Positioned(left: 0, right: 0, bottom: 0, height: 90,
          child: Container(color: const Color(0xFF2E7D32))),
        for (final m in monedasX)
          Positioned(left: m - camara, bottom: 130,
            child: const Icon(Icons.star, color: Colors.amber, size: 36)),
        if (enemigos.isEmpty)
          Positioned(left: mundo - 130 - camara, bottom: 90,
            child: const Icon(Icons.flag, color: Colors.red, size: 80)),
        for (final e in enemigos)
          Positioned(left: e - camara, bottom: esJefe ? 110 : 90,
            child: Image.asset('assets/monstruo.png',
              width: esJefe ? 240 : 85, height: esJefe ? 240 : 85)),
        Positioned(left: x - camara, bottom: 85 + y,
          child: Opacity(
            opacity: invencible % 10 < 5 && invencible > 0 ? 0.4 : 1,
            child: Transform.flip(flipX: !mirandoDerecha,
              child: Image.asset(atacando ? 'assets/heroe_ataque.png' : 'assets/heroe.png',
                width: atacando ? 150 : 105, height: 120)),
          )),
        Positioned(top: 36, left: 16, right: 16,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Nivel $nivel${esJefe ? '  ¡JEFE!' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
            Text('⭐ $monedas   ${'❤️' * vidas}',
              style: const TextStyle(color: Colors.white, fontSize: 20)),
          ])),
        Positioned(left: 16, bottom: 110, child: Row(children: [
          boton(Icons.arrow_left, () => dir = -1, alSoltar: () => dir = 0),
          const SizedBox(width: 14),
          boton(Icons.arrow_right, () => dir = 1, alSoltar: () => dir = 0),
        ])),
        Positioned(right: 16, bottom: 110, child: Row(children: [
          boton(Icons.sports_martial_arts, atacar),
          const SizedBox(width: 14),
          boton(Icons.arrow_upward, saltar),
        ])),
      ]),
    );
  }
}

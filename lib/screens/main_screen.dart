import 'package:flutter/material.dart';
import 'library_screen.dart';
import '../widgets/mini_player.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Usamos um Stack para que o MiniPlayer fique flutuando sobre a lista
      body: Stack(
        children: [
          const LibraryScreen(),
          
          // Mini Player fixo na parte inferior da tela
          Align(
            alignment: Alignment.bottomCenter,
            child: const MiniPlayer(),
          ),
        ],
      ),
    );
  }
}
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/core/round_controller.dart';
import 'pinta_hud_data.dart';
import 'round_intro_banner.dart';

class PintaHudOverlay extends StatelessWidget {
  const PintaHudOverlay({
    super.key,
    required this.hud,
    required this.onJump,
    required this.onDive,
    this.onRestart,
    this.onSpectatePrevious,
    this.onSpectateNext,
  });

  final ValueListenable<PintaHudData> hud;
  final VoidCallback onJump;
  final VoidCallback onDive;

  /// Si es null, al terminar la ronda no se ofrece "Jugar de nuevo" (el
  /// torneo muestra su propia pantalla de resultados).
  final VoidCallback? onRestart;
  final VoidCallback? onSpectatePrevious;
  final VoidCallback? onSpectateNext;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PintaHudData>(
      valueListenable: hud,
      builder: (context, data, _) {
        final spectating = data.spectatingName;
        return SafeArea(
          child: Stack(
            children: [
              Positioned(top: 12, left: 12, child: _RoleCard(data: data)),
              Positioned(top: 12, right: 12, child: _RoundCard(data: data)),
              if (data.phase == RoundPhase.countdown)
                Center(
                  child: RoundIntroBanner(
                    variant: data.variant,
                    countdownRemaining: data.countdownRemaining,
                  ),
                ),
              if (data.showGoBanner) const Center(child: _BigText('¡YA!')),
              if (data.phase == RoundPhase.finished)
                Center(
                  child: _FinishedPanel(
                    qualified: data.localQualified,
                    onRestart: onRestart,
                  ),
                ),
              if (spectating != null && data.phase != RoundPhase.finished)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(
                    child: _SpectatorBar(
                      name: spectating,
                      onPrevious: onSpectatePrevious,
                      onNext: onSpectateNext,
                    ),
                  ),
                ),
              if (data.phase != RoundPhase.finished &&
                  data.role != HudRole.eliminado &&
                  data.role != HudRole.congelado)
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: Row(
                    children: [
                      _ActionButton(label: 'DIVE', onPressed: onDive),
                      const SizedBox(width: 16),
                      _ActionButton(label: 'SALTO', onPressed: onJump),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SpectatorBar extends StatelessWidget {
  const _SpectatorBar({required this.name, this.onPrevious, this.onNext});

  final String name;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      color: const Color(0xCC263238),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onPrevious != null)
            IconButton(
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left, color: Color(0xFFFFFFFF)),
            ),
          Text('Mirando a $name', style: _textStyle(16)),
          if (onNext != null)
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right, color: Color(0xFFFFFFFF)),
            ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.data});

  final PintaHudData data;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (data.role) {
      HudRole.laLlevas => ('TÚ LA LLEVAS', const Color(0xFFE53935)),
      HudRole.enBoli => ('EN BOLI', const Color(0xFF039BE5)),
      HudRole.escapa => ('ESCAPA', const Color(0xFF43A047)),
      HudRole.congelado => ('¡CONGELADO!', const Color(0xFF00ACC1)),
      HudRole.eliminado => ('ELIMINADO', const Color(0xFF616161)),
    };
    return _Panel(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: _textStyle(18)),
          const SizedBox(height: 6),
          SizedBox(
            width: 150,
            child: LinearProgressIndicator(
              value: (data.health / 100).clamp(0.0, 1.0),
              minHeight: 8,
              color: const Color(0xFFFFFFFF),
              backgroundColor: const Color(0x55000000),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundCard extends StatelessWidget {
  const _RoundCard({required this.data});

  final PintaHudData data;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      color: const Color(0xCC263238),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${data.timeRemaining.ceil()} s', style: _textStyle(22)),
          Text(
            'Vivos ${data.alive} / ${data.qualifyTarget}',
            style: _textStyle(14),
          ),
        ],
      ),
    );
  }
}

class _FinishedPanel extends StatelessWidget {
  const _FinishedPanel({required this.qualified, this.onRestart});

  final bool qualified;
  final VoidCallback? onRestart;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BigText(qualified ? '¡CLASIFICASTE!' : 'QUEDASTE FUERA'),
        if (onRestart != null) ...[
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRestart,
            child: const Text('Jugar de nuevo'),
          ),
        ],
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onPressed(),
      child: Container(
        width: 84,
        height: 84,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0x99FFFFFF),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF263238),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class _BigText extends StatelessWidget {
  const _BigText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 64,
        fontWeight: FontWeight.w900,
        shadows: [Shadow(blurRadius: 12, color: Color(0xAA000000))],
      ),
    );
  }
}

TextStyle _textStyle(double size) => TextStyle(
  color: const Color(0xFFFFFFFF),
  fontSize: size,
  fontWeight: FontWeight.bold,
);

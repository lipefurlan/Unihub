import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_models/shared_models.dart';

import '../../domain/access_rules.dart';

/// Logo oficial do UniHub (nome com o símbolo das meias-luas).
class UniHubWordmark extends StatelessWidget {
  const UniHubWordmark({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) => UniHubLogo(height: size);
}

/// Título de seção: tipografia forte no lugar de caixas.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          text,
          style: UniHubFonts.display(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: UniHubColors.textPrimary,
          ),
        ),
        ?action,
      ],
    );
  }
}

/// Badge de acesso da academia conforme o plano do estudante.
class AccessBadge extends StatelessWidget {
  const AccessBadge({super.key, required this.covered, required this.minTier});

  final bool covered;
  final int minTier;

  @override
  Widget build(BuildContext context) {
    return Text(
      covered ? 'Incluído no seu plano' : 'Plano $minTier ou superior',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: covered ? UniHubColors.accent : UniHubColors.textSecondary,
      ),
    );
  }
}

/// Avatar com fallback de iniciais (sem depender da foto carregar).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.photoUrl, this.radius = 24});

  final String name;
  final String? photoUrl;
  final double radius;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: UniHubColors.surface,
      foregroundImage: photoUrl != null ? NetworkImage(photoUrl!) : null,
      // Se a imagem falhar, o CircleAvatar cai no child silenciosamente
      onForegroundImageError: photoUrl != null ? (_, _) {} : null,
      child: Text(
        _initials,
        style: TextStyle(
          fontSize: radius * 0.66,
          fontWeight: FontWeight.w700,
          color: UniHubColors.textSecondary,
        ),
      ),
    );
  }
}

/// Bloco de estatística: número grande + rótulo (hierarquia tipográfica).
class StatBlock extends StatelessWidget {
  const StatBlock({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: UniHubStyles.money(size: 28, weight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: UniHubColors.textSecondary),
        ),
      ],
    );
  }
}

/// Linha de academia usada nas listas (Explorar, Check-in, Home).
class GymTile extends StatelessWidget {
  const GymTile({
    super.key,
    required this.gym,
    required this.covered,
    this.onTap,
    this.trailing,
  });

  final Gym gym;
  final bool covered;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: UniHubSpacing.x3),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gym.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (gym.ratingAvg != null) ...[
                        RatingLabel(gym: gym),
                        const Text(' · ',
                            style: TextStyle(fontSize: 12.5, color: UniHubColors.textSecondary)),
                      ],
                      Expanded(
                        child: Text(
                          '${gym.modalities.join(' · ')} · ${formatDistance(gymDistanceKm(gym))}',
                          style: const TextStyle(fontSize: 12.5, color: UniHubColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  AccessBadge(covered: covered, minTier: gym.minPlanTier),
                ],
              ),
            ),
            trailing ??
                const Icon(LucideIcons.chevronRight, size: 18, color: UniHubColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "850 m" perto, "3.4 km" longe.
String formatDistance(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

/// "★ 4,6" com a nota média dos alunos.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.gym, this.size = 12.5});

  final Gym gym;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: size + 2, color: UniHubColors.accent),
        const SizedBox(width: 2),
        Text(
          gym.ratingAvg!.toStringAsFixed(1).replaceAll('.', ','),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: UniHubColors.textPrimary),
        ),
      ],
    );
  }
}

/// Card de academia para carrosséis (foto, nome, nota e distância).
class GymCard extends StatelessWidget {
  const GymCard({super.key, required this.gym, required this.onTap, this.caption});

  final Gym gym;
  final VoidCallback onTap;

  /// Linha extra (ex.: "12 check-ins na semana")
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      child: InkWell(
        onTap: onTap,
        borderRadius: UniHubRadius.brMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: UniHubRadius.brMd,
              child: SizedBox(
                height: 104,
                width: 156,
                child: GymPhoto(gym: gym),
              ),
            ),
            const SizedBox(height: UniHubSpacing.x2),
            Text(
              gym.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (gym.ratingAvg != null) ...[
                  RatingLabel(gym: gym, size: 12),
                  const SizedBox(width: UniHubSpacing.x2),
                ],
                const Icon(LucideIcons.mapPin, size: 12, color: UniHubColors.textSecondary),
                const SizedBox(width: 2),
                Text(
                  formatDistance(gymDistanceKm(gym)),
                  style: const TextStyle(fontSize: 12, color: UniHubColors.textSecondary),
                ),
              ],
            ),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(
                caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: UniHubColors.accent),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Foto da academia. Sem foto própria (ou com a imagem aleatória antiga da
/// demo), usa uma foto de academia embutida no app, escolhida pela modalidade.
class GymPhoto extends StatelessWidget {
  const GymPhoto({super.key, required this.gym, this.height});

  final Gym gym;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final url = gym.photoUrl;
    final fallback = Image.asset(
      fallbackGymPhoto(gym),
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
    );
    if (url == null || url.contains('picsum.photos')) return fallback;
    return Image.network(
      url,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// Fotos reais do Unsplash em assets/gyms; créditos em assets/gyms/CREDITOS.md.
const _gymPhotosBySpecialty = {
  'pilates': ['assets/gyms/pilates-1.jpg', 'assets/gyms/pilates-2.jpg'],
  'natação': ['assets/gyms/natacao-1.jpg'],
  'spinning': ['assets/gyms/spinning-1.jpg'],
  'crossfit': ['assets/gyms/crossfit-1.jpg', 'assets/gyms/crossfit-2.jpg'],
};
const _gymPhotosRunning = ['assets/gyms/corrida-1.jpg'];
const _gymPhotosDefault = [
  'assets/gyms/musculacao-1.jpg',
  'assets/gyms/musculacao-2.jpg',
  'assets/gyms/musculacao-3.jpg',
];

/// Modalidade de nicho (pilates, natação, spinning, crossfit) ganha a foto dela;
/// se a principal for corrida, a pista; o resto fica com salão de musculação.
/// O índice varia pelo id para academias vizinhas não repetirem a mesma foto.
String fallbackGymPhoto(Gym gym) {
  final modalities = gym.modalities.map((m) => m.toLowerCase()).toList();
  var photos = _gymPhotosDefault;
  for (final entry in _gymPhotosBySpecialty.entries) {
    if (modalities.contains(entry.key)) {
      photos = entry.value;
      break;
    }
  }
  if (identical(photos, _gymPhotosDefault) && modalities.isNotEmpty && modalities.first == 'corrida') {
    photos = _gymPhotosRunning;
  }
  return photos[(gym.id + gym.id ~/ 4) % photos.length];
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
        color: UniHubColors.surface,
        child: const Center(
          child: Icon(LucideIcons.dumbbell, size: 28, color: UniHubColors.textSecondary),
        ),
      );
}

/// Carrossel horizontal com título e "Ver tudo" opcional.
class GymCarousel extends StatelessWidget {
  const GymCarousel({super.key, required this.title, required this.children, this.action});

  final String title;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: UniHubSpacing.x6),
          child: SectionTitle(title, action: action),
        ),
        const SizedBox(height: UniHubSpacing.x3),
        SizedBox(
          height: 172,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: UniHubSpacing.x6),
            scrollDirection: Axis.horizontal,
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: UniHubSpacing.x3),
            itemBuilder: (_, i) => children[i],
          ),
        ),
      ],
    );
  }
}

/// Estado vazio padronizado.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(UniHubSpacing.x8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: UniHubColors.textSecondary),
            const SizedBox(height: UniHubSpacing.x3),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: UniHubColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mostra o erro de API em um SnackBar padronizado.
void showApiError(BuildContext context, Object error) {
  final message = error is ApiException ? error.message : 'Erro inesperado. Tente novamente.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

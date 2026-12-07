import 'dart:math';

enum ReminderOffset { twoDaysBefore, oneDayBefore }

class ReminderMessage {
  const ReminderMessage({required this.title, required this.body});

  final String title;
  final String body;
}

const _j2Templates = [
  (
    'Les crampons s’impatientent !',
    'J-2 avant le match de {team} à {time}{place}. Confirme vite ta présence !',
  ),
  (
    'Qui est chaud dans 2 jours ?',
    '{team} joue dans 2 jours à {time}{place}. Réponds au sondage pour bloquer ta place !',
  ),
  (
    'Échauffement des pouces !',
    'Match {team} dans 48h ({time}{place}). Dis au groupe si tu viens fouler le terrain.',
  ),
  (
    'Feuille de match ouverte',
    'Plus que 2 jours avant {team} ({time}{place}). Présent, peut-être ou absent ?',
  ),
];

const _j1Templates = [
  (
    'C’est demain le grand jour !',
    'Prépare ton sac pour {team} demain à {time}{place}. Dernier appel pour confirmer !',
  ),
  (
    'Demain on joue !',
    'Rendez-vous demain à {time}{place} avec {team}. N’oublie pas de valider ta présence.',
  ),
  (
    'J-1 avant le coup d’envoi',
    '{team} t’attend demain à {time}{place}. Les équipes se préparent !',
  ),
  (
    'Dernier rappel avant le terrain',
    'Plus qu’une nuit avant {team} ({time}{place}). Confirme ta place sur Statoo !',
  ),
];

ReminderMessage pickReminderMessage({
  required ReminderOffset offset,
  required String teamName,
  required String timeLabel,
  String? location,
  Random? random,
}) {
  final pool = offset == ReminderOffset.twoDaysBefore
      ? _j2Templates
      : _j1Templates;
  final rng = random ?? Random();
  final (title, rawBody) = pool[rng.nextInt(pool.length)];
  final trimmedLoc = location?.trim();
  final place = trimmedLoc != null && trimmedLoc.isNotEmpty
      ? ' · $trimmedLoc'
      : '';
  final body = rawBody
      .replaceAll('{team}', teamName)
      .replaceAll('{time}', timeLabel)
      .replaceAll('{place}', place);
  return ReminderMessage(title: title, body: body);
}

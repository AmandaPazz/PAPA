import 'lab_challenge.dart';
import 'lab_challenge_fireworks.dart';
import 'lab_challenge_lifeguards.dart';
import 'lab_challenge_words.dart';

/// Desafios preparados do Laboratório, pelo id do problema, nesta ordem.
const labChallenges = <int, LabChallenge>{
  15: WordsChallenge(),
  17: LifeguardsChallenge(),
  18: FireworksChallenge(),
};

/// Problemas com desafio preparado, na ordem da lista.
final labChallengeIds = labChallenges.keys.toList(growable: false);

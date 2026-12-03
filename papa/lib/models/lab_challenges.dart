import 'lab_challenge.dart';
import 'lab_challenge_fireworks.dart';
import 'lab_challenge_lifeguards.dart';
import 'lab_challenge_words.dart';

/// Prepared Logic Lab challenges keyed by problem ID, in display order.
const labChallenges = <int, LabChallenge>{
  15: WordsChallenge(),
  17: LifeguardsChallenge(),
  18: FireworksChallenge(),
};

/// Problem IDs that have a prepared Logic Lab challenge, in display order.
final labChallengeIds = labChallenges.keys.toList(growable: false);

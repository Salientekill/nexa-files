import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/audio_filter.dart';

void main() {
  test('ReplayGain: dB da faixa vira fator de volume', () {
    expect(replayGainFactor({}), 1);
    expect(replayGainFactor({'replaygain_track_gain': '-6.02 dB'}), closeTo(0.5, 0.001));
    expect(replayGainFactor({'replaygain_track_gain': '+6,02 dB'}), closeTo(2, 0.01));
    expect(replayGainFactor({'r128_track_gain': '-1541'}), closeTo(0.5, 0.001)); // -6.02 dB em 1/256
    expect(replayGainFactor({'replaygain_track_gain': '-99 dB'}), closeTo(0.178, 0.001)); // limitado a -15
    expect(replayGainFactor({'replaygain_track_gain': 'lixo'}), 1);
  });
}

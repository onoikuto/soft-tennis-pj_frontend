import 'package:flutter_test/flutter_test.dart';

import 'package:soft_tennis_scoring/services/review_prompt_service.dart';

void main() {
  group('ReviewPromptService.milestoneToAsk', () {
    test('節目に届くまでは頼まない', () {
      expect(ReviewPromptService.milestoneToAsk(0, {}), isNull);
      expect(ReviewPromptService.milestoneToAsk(2, {}), isNull);
    });

    test('3試合目で初めて頼む', () {
      expect(ReviewPromptService.milestoneToAsk(3, {}), 3);
    });

    test('頼み済みの節目では二度と頼まない', () {
      expect(ReviewPromptService.milestoneToAsk(3, {3}), isNull);
      expect(ReviewPromptService.milestoneToAsk(9, {3}), isNull);
    });

    test('次の節目（10試合・30試合）でもう一度だけ頼む', () {
      expect(ReviewPromptService.milestoneToAsk(10, {3}), 10);
      expect(ReviewPromptService.milestoneToAsk(30, {3, 10}), 30);
      expect(ReviewPromptService.milestoneToAsk(31, {3, 10, 30}), isNull);
    });

    test('節目を飛び越えたら、届いた一番大きい節目を1回だけ使う', () {
      // 前の版から更新した人は、最初から15試合あることがある
      expect(ReviewPromptService.milestoneToAsk(15, {}), 10);
      expect(ReviewPromptService.milestoneToAsk(15, {10}), isNull);
    });
  });
}

import 'package:castros_contracts/castros_contracts.dart';

/// "Por conta de": whose part it is, and how much, as the owner says it (RF-FIN-15). A percentage
/// follows the amount of the transaction; a part in euros stays as it was typed.
final class ThirdPartyPart {
  const ThirdPartyPart.percent(this.thirdPartyId, int this.percent) : euros = null;
  const ThirdPartyPart.euros(this.thirdPartyId, Money this.euros) : percent = null;

  factory ThirdPartyPart.of(FinanceThirdPartyShare stored) => stored.fixed ?? false
      ? ThirdPartyPart.euros(stored.thirdPartyId, stored.shareCents)
      : ThirdPartyPart.percent(stored.thirdPartyId, stored.sharePct);

  final String thirdPartyId;
  final int? percent;
  final Money? euros;

  /// The part of [amount], with half-even rounding (finance-third-party-share.json). Null when it is
  /// not possible: a percentage out of 1…100, or euros that are zero or more than [amount].
  FinanceThirdPartyShare? shareOf(Money amount) {
    if (euros case final euros?) {
      if (!euros.isPositive || euros > amount) return null;
      // Only a reference, so it never reads as "nothing".
      final nearest = Money(euros.cents * 100).ratio(1, amount.cents).cents.clamp(1, 100);
      return FinanceThirdPartyShare(thirdPartyId: thirdPartyId, sharePct: nearest, shareCents: euros, fixed: true);
    }
    final percent = this.percent!;
    if (percent < 1 || percent > 100) return null;
    return FinanceThirdPartyShare(
      thirdPartyId: thirdPartyId,
      sharePct: percent,
      shareCents: amount.ratio(percent, 100),
    );
  }
}

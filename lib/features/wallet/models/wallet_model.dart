class WalletModel {
  final String settlement;
  final String unit;
  final int balanceMjdq;
  final double balanceJdq;
  final int demoPoints;
  final int governanceBalance;
  final int scoutReputation;

  WalletModel({
    required this.settlement,
    required this.unit,
    required this.balanceMjdq,
    required this.balanceJdq,
    this.demoPoints = 0,
    this.governanceBalance = 0,
    this.scoutReputation = 0,
  });

  factory WalletModel.fromJson(Map<String, dynamic> json) {
    return WalletModel(
      settlement: json['settlement'] as String? ?? 'off-chain prototype',
      unit: json['unit'] as String? ?? 'mJDQ',
      balanceMjdq:
          (json['balance_mjdq'] as num? ?? json['mjdq_balance'] as num?)
                  ?.toInt() ??
              0,
      balanceJdq: (json['balance_jdq'] as num?)?.toDouble() ?? 0.0,
      demoPoints: (json['demo_points'] as num?)?.toInt() ?? 0,
      governanceBalance:
          (json['jdq_governance_balance'] as num?)?.toInt() ?? 0,
      scoutReputation: (json['scout_reputation'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedJdq => '${balanceJdq.toStringAsFixed(2)} JDQ';
  String get formattedMjdq => '$balanceMjdq mJDQ';
}

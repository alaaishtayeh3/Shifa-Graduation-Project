import 'json_helpers.dart';

/// When one medicine is expected to run out at the pharmacy.
class StockForecastItem {
  const StockForecastItem({
    required this.medicineId,
    required this.name,
    required this.strength,
    required this.quantity,
    required this.sold7,
    required this.sold30,
    required this.dailyRate,
    required this.daysLeft,
    required this.runOutDate,
    required this.rising,
    required this.suggestedReorder,
    required this.level,
  });

  factory StockForecastItem.fromJson(Map<String, dynamic> json) => StockForecastItem(
    medicineId: '${json['medicineId']}',
    name: asString(json['name']),
    strength: json['strength'] is String ? json['strength'] as String : null,
    quantity: json['quantity'] is num ? asInt(json['quantity']) : null,
    sold7: asInt(json['sold7']),
    sold30: asInt(json['sold30']),
    dailyRate: asDouble(json['dailyRate']),
    daysLeft: json['daysLeft'] is num ? asInt(json['daysLeft']) : null,
    runOutDate: json['runOutDate'] is String ? json['runOutDate'] as String : null,
    rising: json['trend'] == 'rising',
    suggestedReorder: json['suggestedReorder'] is num ? asInt(json['suggestedReorder']) : null,
    level: asString(json['level'], 'ok'),
  );

  final String medicineId;
  final String name;
  final String? strength;

  /// What the pharmacist recorded; null when no quantity is kept.
  final int? quantity;
  final int sold7;
  final int sold30;
  final double dailyRate;
  final int? daysLeft;
  final String? runOutDate;
  final bool rising;

  /// How many to order for about 30 days of stock.
  final int? suggestedReorder;

  /// out, critical, soon, unknown, ok or no_demand.
  final String level;

  bool get urgent => level == 'out' || level == 'critical' || level == 'soon';
}

class StockForecast {
  const StockForecast({required this.items, required this.windowDays});

  factory StockForecast.fromJson(Map<String, dynamic> json) => StockForecast(
    windowDays: asInt(json['windowDays'], 30),
    items: [
      for (final item in (json['items'] as List? ?? const []))
        if (item is Map<String, dynamic>) StockForecastItem.fromJson(item),
    ],
  );

  final List<StockForecastItem> items;
  final int windowDays;
}

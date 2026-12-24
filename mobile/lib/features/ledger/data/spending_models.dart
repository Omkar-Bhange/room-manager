class WeekSnapshot {
  const WeekSnapshot({
    required this.weekLabel,
    required this.weekStart,
    required this.weekEnd,
    required this.cookingTotalPaise,
    required this.rentAndBillsTotalPaise,
    required this.parcelTotalPaise,
    required this.totalSpentPaise,
    required this.activeExpenseCount,
  });

  final String weekLabel;
  final DateTime weekStart;
  final DateTime weekEnd;
  final int cookingTotalPaise;
  final int rentAndBillsTotalPaise;
  final int parcelTotalPaise;
  final int totalSpentPaise;
  final int activeExpenseCount;

  factory WeekSnapshot.fromJson(Map<String, dynamic> json) => WeekSnapshot(
        weekLabel: json['weekLabel'] as String,
        weekStart: DateTime.parse(json['weekStart'] as String),
        weekEnd: DateTime.parse(json['weekEnd'] as String),
        cookingTotalPaise: (json['cookingTotalPaise'] as num).toInt(),
        rentAndBillsTotalPaise: (json['rentAndBillsTotalPaise'] as num).toInt(),
        parcelTotalPaise: (json['parcelTotalPaise'] as num).toInt(),
        totalSpentPaise: (json['totalSpentPaise'] as num).toInt(),
        activeExpenseCount: (json['activeExpenseCount'] as num).toInt(),
      );
}

class MonthBreakdown {
  const MonthBreakdown({
    required this.month,
    required this.rentTotalPaise,
    required this.electricityTotalPaise,
    required this.otherTotalPaise,
    required this.rentAndBillsSubtotalPaise,
    required this.cookingTotalPaise,
    required this.parcelTotalPaise,
    required this.totalSpentPaise,
    required this.activeExpenseCount,
  });

  final String month;
  final int rentTotalPaise;
  final int electricityTotalPaise;
  final int otherTotalPaise;
  final int rentAndBillsSubtotalPaise;
  final int cookingTotalPaise;
  final int parcelTotalPaise;
  final int totalSpentPaise;
  final int activeExpenseCount;

  factory MonthBreakdown.fromJson(Map<String, dynamic> json) => MonthBreakdown(
        month: json['month'] as String,
        rentTotalPaise: (json['rentTotalPaise'] as num).toInt(),
        electricityTotalPaise: (json['electricityTotalPaise'] as num).toInt(),
        otherTotalPaise: (json['otherTotalPaise'] as num).toInt(),
        rentAndBillsSubtotalPaise: (json['rentAndBillsSubtotalPaise'] as num).toInt(),
        cookingTotalPaise: (json['cookingTotalPaise'] as num).toInt(),
        parcelTotalPaise: (json['parcelTotalPaise'] as num).toInt(),
        totalSpentPaise: (json['totalSpentPaise'] as num).toInt(),
        activeExpenseCount: (json['activeExpenseCount'] as num).toInt(),
      );
}

class CookingExpenseItem {
  const CookingExpenseItem({
    required this.id,
    required this.title,
    required this.expenseDate,
    required this.totalAmountPaise,
    required this.splitCount,
    required this.perHeadPaise,
    this.note,
    required this.status,
    this.proofUrl,
  });

  final String id;
  final String title;
  final DateTime expenseDate;
  final int totalAmountPaise;
  final int splitCount;
  final int perHeadPaise;
  final String? note;
  final String status;
  final String? proofUrl;

  factory CookingExpenseItem.fromJson(Map<String, dynamic> json) => CookingExpenseItem(
        id: json['id'] as String,
        title: json['title'] as String,
        expenseDate: DateTime.parse(json['expenseDate'] as String),
        totalAmountPaise: (json['totalAmountPaise'] as num).toInt(),
        splitCount: (json['splitCount'] as num).toInt(),
        perHeadPaise: (json['perHeadPaise'] as num).toInt(),
        note: json['note'] as String?,
        status: json['status'] as String,
        proofUrl: json['proofUrl'] as String?,
      );
}

class WeeklyCookingBreakdown {
  const WeeklyCookingBreakdown({
    required this.weekLabel,
    required this.weekStart,
    required this.weekEnd,
    required this.totalPaise,
    required this.itemCount,
    required this.items,
  });

  final String weekLabel;
  final DateTime weekStart;
  final DateTime weekEnd;
  final int totalPaise;
  final int itemCount;
  final List<CookingExpenseItem> items;

  factory WeeklyCookingBreakdown.fromJson(Map<String, dynamic> json) => WeeklyCookingBreakdown(
        weekLabel: json['weekLabel'] as String,
        weekStart: DateTime.parse(json['weekStart'] as String),
        weekEnd: DateTime.parse(json['weekEnd'] as String),
        totalPaise: (json['totalPaise'] as num).toInt(),
        itemCount: (json['itemCount'] as num).toInt(),
        items: (json['items'] as List<dynamic>? ?? const [])
            .map((e) => CookingExpenseItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class SpendingSummary {
  const SpendingSummary({
    required this.selectedMonth,
    required this.thisWeek,
    required this.monthBreakdown,
    required this.weeklyCooking,
  });

  final String selectedMonth;
  final WeekSnapshot thisWeek;
  final MonthBreakdown monthBreakdown;
  final List<WeeklyCookingBreakdown> weeklyCooking;

  factory SpendingSummary.fromJson(Map<String, dynamic> json) => SpendingSummary(
        selectedMonth: json['selectedMonth'] as String,
        thisWeek: WeekSnapshot.fromJson(json['thisWeek'] as Map<String, dynamic>),
        monthBreakdown: MonthBreakdown.fromJson(json['monthBreakdown'] as Map<String, dynamic>),
        weeklyCooking: (json['weeklyCooking'] as List<dynamic>? ?? const [])
            .map((e) => WeeklyCookingBreakdown.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

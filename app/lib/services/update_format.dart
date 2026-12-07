/// 更新清单的日期展示：本地时区的 `YYYY-MM-DD`。
String formatUpdateDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

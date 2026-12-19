enum ChartPeriod {
  day1('1日', '1d', '5m'),
  day5('5日', '5d', '15m'),
  day30('30日', '1mo', '1d');

  const ChartPeriod(this.label, this.range, this.interval);

  final String label;
  final String range;
  final String interval;

  ChartPeriod get next => switch (this) {
    ChartPeriod.day1 => ChartPeriod.day5,
    ChartPeriod.day5 => ChartPeriod.day30,
    ChartPeriod.day30 => ChartPeriod.day1,
  };
}

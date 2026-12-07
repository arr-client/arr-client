enum MonitorNewItems {
  all('all'),
  none('none'),
  newOnes('new'),
  unknown('');

  const MonitorNewItems(this.wire);

  final String wire;

  static MonitorNewItems fromWire(Object? value) => values.firstWhere(
    (item) => item != unknown && item.wire == value,
    orElse: () => unknown,
  );
}

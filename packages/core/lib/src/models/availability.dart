enum Availability {
  unknown,

  pending,

  processing,

  partial,

  available,

  blocklisted,

  deleted;

  bool get blocksRequest => this == Availability.blocklisted;
}

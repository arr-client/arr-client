enum ReleaseFlag {
  freeleech(1),
  halfleech(2),
  doubleUpload(4),
  internal(8),
  scene(16),
  freeleech75(32),
  freeleech25(64),
  nuked(128);

  const ReleaseFlag(this.bit);

  final int bit;

  static Set<ReleaseFlag> fromBits(int bits) => {
    for (final flag in values)
      if (bits & flag.bit != 0) flag,
  };
}

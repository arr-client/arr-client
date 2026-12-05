final class Profile {
  const Profile({required this.id, required this.name, this.sortOrder = 0});

  final String id;

  final String name;

  final int sortOrder;
}

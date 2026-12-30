import '../models/media_image.dart';
import '../models/media_image_type.dart';

const followedPeopleLimit = 50;

const followedPeopleRailLimit = 12;

final class FollowedPerson {
  const FollowedPerson({required this.id, required this.name, this.photo});

  final int id;

  final String name;

  final String? photo;

  MediaImage? get image {
    final path = photo;
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('https://')) {
      return MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.tryParse(path),
      );
    }
    return MediaImage(type: MediaImageType.poster, instancePath: path);
  }

  static String? photoOf(MediaImage? image) =>
      image?.instancePath ?? image?.remoteUrl?.toString();

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'photo': ?photo};

  static FollowedPerson? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! int || id <= 0 || name is! String || name.trim().isEmpty) {
      return null;
    }
    final photo = json['photo'];
    return FollowedPerson(
      id: id,
      name: name,
      photo: photo is String && photo.isNotEmpty ? photo : null,
    );
  }
}

List<FollowedPerson> followedWith(
  List<FollowedPerson> people,
  FollowedPerson person,
) => [
  person,
  for (final other in people)
    if (other.id != person.id) other,
].take(followedPeopleLimit).toList();

List<FollowedPerson> followedWithout(List<FollowedPerson> people, int id) => [
  for (final other in people)
    if (other.id != id) other,
];

bool isFollowed(List<FollowedPerson> people, int id) =>
    people.any((other) => other.id == id);

abstract interface class FollowedPeopleScope {
  Future<List<FollowedPerson>> read();

  Future<List<FollowedPerson>> add(FollowedPerson person);

  Future<List<FollowedPerson>> remove(int id);

  Stream<List<FollowedPerson>> changes();
}

import '../module_route.dart';
import 'library_provider.dart';

abstract interface class UnmappedFilesEntry implements LibraryProvider {
  ModuleRoute get unmappedFilesRoute;
}

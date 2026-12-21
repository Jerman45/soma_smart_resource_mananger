import '../models/resource.dart';

abstract class ResourceRepository {
  Future<List<Resource>> getResources();
}

class StaffPermissionModel {
  final String id;
  final String name;
  final bool granted;

  StaffPermissionModel({
    required this.id,
    required this.name,
    required this.granted,
  });
}

class UserProfileModel {
  final String? id;
  final String name;
  final String phone;
  final String role;
  final String avatar;
  final List<String> assignedLocations;
  final List<StaffPermissionModel> permissions;

  UserProfileModel({
    this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.avatar,
    required this.assignedLocations,
    required this.permissions,
  });
}

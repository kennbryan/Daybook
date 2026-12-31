/// Route paths.
class Routes {
  Routes._();

  static const today = '/today';
  static const habits = '/habits';
  static const habitNew = '/habits/new';
  static String habitDetail(String id) => '/habits/$id';
  static String habitEdit(String id) => '/habits/$id/edit';
  static const insights = '/insights';
  static const profile = '/profile';
  static const profileEdit = '/profile/edit';
  static const login = '/login';
  static const resetPassword = '/reset-password';
  static const privacy = '/privacy';

  /// The check-in sheet for today.
  /// [mood] (1..5) is picked already when it opens.
  static String checkIn({int? mood}) => '/check-in/today${mood == null ? '' : '?mood=$mood'}';
}

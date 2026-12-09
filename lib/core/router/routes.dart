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

  /// The check-in sheet. `date` is "YYYY-MM-DD" or "today".
  static String checkIn([String date = 'today']) => '/check-in/$date';
}

import 'package:o2_clinic/core/errors/error_localizer.dart';
import 'package:o2_clinic/core/errors/exception_mapper.dart';

class AuthErrorHandler {
  static String handleException(dynamic e) {
    final mapped = ExceptionMapper.map(
      e is Object ? e : Exception(e.toString()),
      feature: 'auth',
      operation: 'authenticate',
    );
    return ErrorLocalizer.message(mapped);
  }
}

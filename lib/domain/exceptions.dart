abstract class DomainException implements Exception {}

class QuizDomainExhaustedException implements DomainException {
  @override
  String toString() => 'QuizDomainExhaustedException: 해당 서브주제 출제 가능 개념 고갈';
}

class DiagnosisProfileEmptyException implements DomainException {
  @override
  String toString() => 'DiagnosisProfileEmptyException: 진단 프로필 기록 없어서 문제 출제 불가';
}

class SignInCancelledException implements DomainException {
  @override
  String toString() => 'SignInCancelledException: 사용자가 소셜 로그인을 취소함';
}

class QuizImageUnavailableException implements DomainException {
  @override
  String toString() => 'QuizImageUnavailableException: 그림이 필요한 문제의 이미지를 만들지 못함';
}

class AiUsageLimitExceededException implements DomainException {
  @override
  String toString() =>
      'AiUsageLimitExceededException: 오늘 사용할 수 있는 AI 요청을 모두 사용함';
}

class NotSignedInException implements DomainException {
  @override
  String toString() => 'NotSignedInException: 다시 로그인해 주세요';
}

class MailAppUnavailableException implements DomainException {
  @override
  String toString() => 'MailAppUnavailableException: 메일 앱을 쓸 수 없음';
}

class WebPopupBlockedException implements DomainException {
  @override
  String toString() => 'WebPopupBlockedException: 팝업 차단되었음';
}

class NetworkException implements Exception {
  final Object cause;

  NetworkException(this.cause);

  @override
  String toString() => 'NetworkException: $cause';
}

class ServerException implements Exception {
  final Object cause;

  ServerException(this.cause);

  @override
  String toString() => 'ServerException: $cause';
}

class AiResponseFormatException implements Exception {
  final Object cause;

  AiResponseFormatException(this.cause);

  @override
  String toString() => 'AiResponseFormatException: $cause';
}

class UnknownException implements Exception {
  final Object cause;

  UnknownException(this.cause);

  @override
  String toString() => 'UnknownException: $cause';
}

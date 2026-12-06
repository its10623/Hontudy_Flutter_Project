import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hontudy/data/result_guard.dart';
import 'package:hontudy/domain/exceptions.dart';

void main() {
  Future<Exception?> classify(Object error) async {
    final result = await guardAsync<String>(
      () async => Error.throwWithStackTrace(error, StackTrace.current),
    );
    return result.exceptionOrNull();
  }

  FirebaseException firebaseError(String code) {
    return FirebaseException(plugin: 'functions', code: code);
  }

  test('성공하면 값을 그대로 돌려준다', () async {
    final result = await guardAsync(() async => '완료');

    expect(result.getOrNull(), '완료');
  });

  group('FirebaseException 코드', () {
    for (final code in ['unavailable', 'deadline-exceeded']) {
      test('$code는 NetworkException', () async {
        final error = firebaseError(code);

        final classified = await classify(error);

        expect(classified, isA<NetworkException>());
        expect((classified as NetworkException).cause, same(error));
      });
    }

    test('internal은 ServerException', () async {
      expect(await classify(firebaseError('internal')), isA<ServerException>());
    });

    test('resource-exhausted는 AiUsageLimitExceededException', () async {
      expect(
        await classify(firebaseError('resource-exhausted')),
        isA<AiUsageLimitExceededException>(),
      );
    });

    test('network-request-failed는 NetworkException', () async {
      expect(
        await classify(firebaseError('network-request-failed')),
        isA<NetworkException>(),
      );
    });

    test('no-current-user는 NotSignedInException', () async {
      expect(
        await classify(firebaseError('no-current-user')),
        isA<NotSignedInException>(),
      );
    });

    test('popup-blocked는 WebPopupBlockedException', () async {
      expect(
        await classify(firebaseError('popup-blocked')),
        isA<WebPopupBlockedException>(),
      );
    });

    for (final code in ['unauthenticated', 'permission-denied']) {
      test('$code는 UnknownException', () async {
        expect(await classify(firebaseError(code)), isA<UnknownException>());
      });
    }
  });

  test('DomainException은 그대로 통과한다', () async {
    final error = QuizDomainExhaustedException();

    expect(await classify(error), same(error));
  });

  test('메일 앱이 없으면 MailAppUnavailableException', () async {
    expect(
      await classify(const FlutterEmailSenderNotAvailableException()),
      isA<MailAppUnavailableException>(),
    );
  });

  test('FormatException은 AiResponseFormatException', () async {
    expect(
      await classify(const FormatException('형식 오류')),
      isA<AiResponseFormatException>(),
    );
  });

  group('그 외 오류', () {
    for (final (label, error) in [
      ('일반 Exception', Exception('알 수 없음')),
      ('TypeError', TypeError()),
      ('StateError', StateError('잘못된 상태')),
    ]) {
      test('$label는 UnknownException', () async {
        expect(await classify(error), isA<UnknownException>());
      });
    }
  });
}

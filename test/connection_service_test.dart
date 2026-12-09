import 'package:flutter_test/flutter_test.dart';
import 'package:elect_guard/services/connection_service.dart';

void main() {
  test('ConnectionService starts online and reflects markOnline/markOffline', () {
    final connection = ConnectionService();
    expect(connection.isOnline, isTrue);
    expect(connection.lastChecked, isNotNull);

    connection.markOffline(null);
    expect(connection.isOnline, isFalse);

    connection.markOnline();
    expect(connection.isOnline, isTrue);

    connection.dispose();
  });

  test('ensureConnected returns the current online state without crashing', () async {
    final connection = ConnectionService();
    // No backend is running in the test environment, so this should resolve
    // to offline without throwing.
    final ok = await connection.ensureConnected();
    expect(ok, isFalse);
    expect(connection.isOnline, isFalse);
    connection.dispose();
  });
}

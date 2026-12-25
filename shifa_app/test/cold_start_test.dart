import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/services/api_client.dart';

void main() {
  test('requests wait for a sleeping server until it has answered once', () {
    const normal = Duration(seconds: 10);
    expect(ApiClient.timeoutFor(normal), ApiClient.coldStartTimeout);
    expect(ApiClient.timeoutFor(const Duration(seconds: 120)), const Duration(seconds: 120));

    ApiClient.markServerAnswered();
    expect(ApiClient.timeoutFor(normal), normal);
  });
}

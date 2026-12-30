import 'package:latinterritory/features/auth/data/models/auth_models.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';

/// Resolves the session to [user] without touching storage or the network.
class FakeAuthNotifier extends AuthNotifier {
  FakeAuthNotifier([this.user]);

  final User? user;

  @override
  Future<AuthState> build() async => AuthState(user: user);
}

const testUser = User(id: 'u1', email: 'test@example.com', nickname: 'Test');

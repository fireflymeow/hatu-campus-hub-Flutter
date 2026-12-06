sealed class FeatureError {
  const FeatureError();
}

final class AuthFailed extends FeatureError {
  const AuthFailed();
}

final class Network extends FeatureError {
  const Network();
}

final class Parse extends FeatureError {
  const Parse();
}

final class Unknown extends FeatureError {
  const Unknown({this.message, this.userText, this.textKey});

  final String? message;
  final String? userText;
  final String? textKey;
}

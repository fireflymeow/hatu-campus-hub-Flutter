class ResponseMeta {
  const ResponseMeta({
    this.cachedAt = 0,
    this.authenticationFailed = false,
    this.refreshFailed = false,
  });

  final int cachedAt;
  final bool authenticationFailed;
  final bool refreshFailed;
}

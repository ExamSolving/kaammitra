/// What happened to a change that the phone writes directly.
enum SaveStatus {
  /// The server has it.
  saved,

  /// Kept on the phone and sent as soon as there is internet.
  waiting,
}

public enum ParameterError: Error, Equatable {
  /// Array parameters can only contain dictionaries (for example `items`).
  /// Firebase Analytics has no wire format for arrays of strings or numbers.
  case unsupportedArrayElement(Parameter.Value)
}

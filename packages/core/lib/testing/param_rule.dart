final class ParamRule {
  const ParamRule.any({this.required = false})
    : values = null,
      nonEmpty = false;

  const ParamRule.only(Set<String> this.values, {this.required = true})
    : nonEmpty = false;

  const ParamRule.nonEmpty() : values = null, required = true, nonEmpty = true;

  final Set<String>? values;

  final bool required;

  final bool nonEmpty;

  bool permits(List<String> given) {
    if (given.isEmpty) return !required;
    if (nonEmpty && given.any((value) => value.trim().isEmpty)) return false;
    final allowed = values;
    return allowed == null ||
        (given.length == 1 && allowed.contains(given.single));
  }

  static bool permitsAll(
    Map<String, ParamRule> rules,
    Map<String, List<String>> given,
  ) =>
      given.keys.every(rules.containsKey) &&
      rules.entries.every(
        (rule) => rule.value.permits(given[rule.key] ?? const []),
      );
}
